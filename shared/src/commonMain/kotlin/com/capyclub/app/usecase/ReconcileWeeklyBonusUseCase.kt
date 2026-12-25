package com.capyclub.app.usecase

import com.capyclub.app.DefaultEconomyAndPauseEngine
import com.capyclub.app.EconomyAndPauseEngine
import com.capyclub.app.EconomyConfig
import com.capyclub.app.RestedBonusOutcome
import com.capyclub.app.StampLedgerReason
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.WidgetSnapshot
import kotlin.native.ObjCName

/**
 * Input parameters for reconciling pending weekly rested rhythm bonuses and week-start rollovers.
 *
 * @property nowEpochMs Current wall-clock timestamp in Unix epoch milliseconds.
 * @property tier Active subscription tier used when rebuilding the widget snapshot.
 * @property tzOffsetMinutes Local timezone offset from UTC in minutes.
 */
@ObjCName(name = "CPYReconcileWeeklyBonusRequest", swiftName = "CPYReconcileWeeklyBonusRequest", exact = true)
data class ReconcileWeeklyBonusRequest(
	val nowEpochMs: Long,
	val tier: SubscriptionTier = SubscriptionTier.FREE,
	val tzOffsetMinutes: Int = 0,
)

/**
 * Outcome of running [ReconcileWeeklyBonusUseCase].
 *
 * @property awardedOutcomes Weekly bonuses newly inserted into `stamp_ledger` in chronological order.
 * @property weekStartDayRolledOver Whether a queued `pending_week_start_day` took effect at a week boundary.
 * @property widgetSnapshot Refreshed widget snapshot computed after reconciliation.
 */
@ObjCName(name = "CPYReconcileWeeklyBonusResult", swiftName = "CPYReconcileWeeklyBonusResult", exact = true)
data class ReconcileWeeklyBonusResult(
	val awardedOutcomes: List<RestedBonusOutcome>,
	val weekStartDayRolledOver: Boolean,
	val widgetSnapshot: WidgetSnapshot,
)

/**
 * Evaluates un-reconciled prior and current weeks for the weekly rested rhythm bonus and applies
 * queued `pending_week_start_day` rollovers across week boundaries.
 */
@ObjCName(name = "CPYReconcileWeeklyBonusUseCase", swiftName = "CPYReconcileWeeklyBonusUseCase", exact = true)
class ReconcileWeeklyBonusUseCase(
	private val executor: SerialDatabaseExecutor,
	private val widgetSnapshotBuilder: BuildWidgetSnapshotUseCase,
	private val economyEngine: EconomyAndPauseEngine = DefaultEconomyAndPauseEngine(),
	private val economyConfig: EconomyConfig = EconomyConfig(),
	private val changeBus: DomainChangeBus = DomainChangeBus(),
	private val widgetSnapshotHook: WidgetSnapshotHook = WidgetSnapshotHook {},
) {
	/** Runs weekly bonus reconciliation inside a single atomic transaction and notifies observers on change. */
	fun execute(request: ReconcileWeeklyBonusRequest): ReconcileWeeklyBonusResult {
		val result =
			executor.transaction { db ->
				reconcileInTransaction(db, request)
			}

		result.awardedOutcomes.forEach { outcome ->
			changeBus.publish(
				DomainChangeEvent.WeeklyBonusReconciled(
					weekKeyIso = outcome.weekKeyIso,
					stampsAwarded = outcome.bonusStamps,
				),
			)
		}
		if (result.weekStartDayRolledOver) {
			changeBus.publish(DomainChangeEvent.ProfileUpdated)
		}
		if (result.awardedOutcomes.isNotEmpty() || result.weekStartDayRolledOver) {
			changeBus.publish(DomainChangeEvent.WidgetSnapshotUpdated(result.widgetSnapshot))
			widgetSnapshotHook.onSnapshotUpdated(result.widgetSnapshot)
		}
		return result
	}

	private fun reconcileInTransaction(
		db: CapyClubDatabase,
		request: ReconcileWeeklyBonusRequest,
	): ReconcileWeeklyBonusResult {
		val snapshotRequest =
			BuildWidgetSnapshotRequest(
				tier = request.tier,
				nowEpochMs = request.nowEpochMs,
				tzOffsetMinutes = request.tzOffsetMinutes,
			)
		val profile = db.userProfileQueries.selectProfile().executeAsOneOrNull()
		if (profile == null) {
			return ReconcileWeeklyBonusResult(
				awardedOutcomes = emptyList(),
				weekStartDayRolledOver = false,
				widgetSnapshot = widgetSnapshotBuilder.buildFromDatabase(db, snapshotRequest),
			)
		}

		val todayEpochDay = CalendarDateMath.epochMsToLocalEpochDay(request.nowEpochMs, request.tzOffsetMinutes)
		val onboardedEpochDay = CalendarDateMath.parseIsoDateToEpochDay(profile.onboarded_date_iso)
		val weeklyGoal =
			db.userPreferenceKvQueries
				.selectPreference(UserPreferenceKeys.WEEKLY_GOAL)
				.executeAsOneOrNull()
				?.value_
				?.toIntOrNull()
				?.coerceIn(MIN_WEEKLY_GOAL, MAX_WEEKLY_GOAL)
				?: DEFAULT_WEEKLY_GOAL

		val currentWeekStartDay = profile.week_start_day.toInt().coerceIn(MIN_WEEK_START_DAY, MAX_WEEK_START_DAY)
		val pendingWeekStartDay =
			profile.pending_week_start_day?.toInt()?.coerceIn(MIN_WEEK_START_DAY, MAX_WEEK_START_DAY)
		val profileUpdatedEpochDay = CalendarDateMath.epochMsToLocalEpochDay(profile.updated_at, request.tzOffsetMinutes)
		val windowAtLastUpdate = CalendarDateMath.weekWindow(profileUpdatedEpochDay, currentWeekStartDay)
		val shouldRollOver = pendingWeekStartDay != null && todayEpochDay >= windowAtLastUpdate.nextWeekStartEpochDay

		val awarded = mutableListOf<RestedBonusOutcome>()
		val effectiveWeekStartDay: Int
		if (shouldRollOver) {
			val priorWindow = CalendarDateMath.weekWindow(windowAtLastUpdate.startEpochDay, currentWeekStartDay)
			if (priorWindow.endEpochDay >= onboardedEpochDay) {
				reconcileWindow(
					db = db,
					window = priorWindow,
					todayEpochDay = todayEpochDay,
					onboardedEpochDay = onboardedEpochDay,
					weeklyGoal = weeklyGoal,
					nowEpochMs = request.nowEpochMs,
				)?.let(awarded::add)
			}
			effectiveWeekStartDay = pendingWeekStartDay
			db.userProfileQueries.upsertProfile(
				id = profile.id,
				onboarded_at_epoch_ms = profile.onboarded_at_epoch_ms,
				onboarded_date_iso = profile.onboarded_date_iso,
				week_start_day = effectiveWeekStartDay.toLong(),
				pending_week_start_day = null,
				unlocked_stage_number = profile.unlocked_stage_number,
				unlocked_node_id = profile.unlocked_node_id,
				active_path = profile.active_path,
				stage3_banner_deferred = profile.stage3_banner_deferred,
				guard_36_plus_shown = profile.guard_36_plus_shown,
				return_bonus_remaining = profile.return_bonus_remaining,
				pro_card_dismissed_at_epoch_ms = profile.pro_card_dismissed_at_epoch_ms,
				pro_expired_banner_pending = profile.pro_expired_banner_pending,
				last_path_switch_epoch_ms = profile.last_path_switch_epoch_ms,
				courtesy_switch_expires_epoch_ms = profile.courtesy_switch_expires_epoch_ms,
				updated_at = request.nowEpochMs,
			)
		} else {
			effectiveWeekStartDay = currentWeekStartDay
			val currentWindow = CalendarDateMath.weekWindow(todayEpochDay, effectiveWeekStartDay)
			val priorWindow = CalendarDateMath.weekWindow(currentWindow.startEpochDay - 1L, effectiveWeekStartDay)
			if (priorWindow.endEpochDay >= onboardedEpochDay) {
				reconcileWindow(
					db = db,
					window = priorWindow,
					todayEpochDay = todayEpochDay,
					onboardedEpochDay = onboardedEpochDay,
					weeklyGoal = weeklyGoal,
					nowEpochMs = request.nowEpochMs,
				)?.let(awarded::add)
			}
		}

		val currentWindow = CalendarDateMath.weekWindow(todayEpochDay, effectiveWeekStartDay)
		reconcileWindow(
			db = db,
			window = currentWindow,
			todayEpochDay = todayEpochDay,
			onboardedEpochDay = onboardedEpochDay,
			weeklyGoal = weeklyGoal,
			nowEpochMs = request.nowEpochMs,
		)?.let(awarded::add)

		val snapshot = widgetSnapshotBuilder.buildFromDatabase(db, snapshotRequest)
		return ReconcileWeeklyBonusResult(
			awardedOutcomes = awarded,
			weekStartDayRolledOver = shouldRollOver,
			widgetSnapshot = snapshot,
		)
	}

	private fun reconcileWindow(
		db: CapyClubDatabase,
		window: CalendarWeekWindow,
		todayEpochDay: Long,
		onboardedEpochDay: Long,
		weeklyGoal: Int,
		nowEpochMs: Long,
	): RestedBonusOutcome? {
		val ledgerId = EconomyAndPauseEngine.restedBonusLedgerId(window.weekKeyIso)
		if (db.stampLedgerQueries.selectEntryById(ledgerId).executeAsOneOrNull() != null) {
			return null
		}

		val sessions =
			db.sessionsQueries
				.selectSessionsInDateRange(
					startDateIso = window.startDateIso,
					endDateIso = window.endDateIso,
				)
				.executeAsList()
		val activeEpochDays =
			sessions.mapTo(mutableSetOf()) { CalendarDateMath.parseIsoDateToEpochDay(it.calendar_date_iso) }
		val hasConfirmedRestDay =
			CalendarDateMath.hasConfirmedRestDay(
				window = window,
				todayEpochDay = todayEpochDay,
				onboardedEpochDay = onboardedEpochDay,
				activeEpochDays = activeEpochDays,
			)
		val hasActiveRecoveryDay = sessions.any { it.is_minimum_day != 0L }
		val weekEntries =
			db.stampLedgerQueries
				.selectLedgerForWeek(window.weekKeyIso)
				.executeAsList()
				.mapNotNull { it.toDomainEntry() }
		val weeklyBaseEarned = economyEngine.calculateWeeklyBaseStampsEarned(weekEntries)

		val outcome =
			economyEngine.reconcileWeeklyBonus(
				weekKeyIso = window.weekKeyIso,
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = activeEpochDays.size,
				hasConfirmedRestDay = hasConfirmedRestDay,
				hasActiveRecoveryDay = hasActiveRecoveryDay,
				weeklyBaseStampsAlreadyEarned = weeklyBaseEarned,
				restedBonusAlreadyAwarded = false,
				config = economyConfig,
			) ?: return null

		db.stampLedgerQueries.appendLedgerEntry(
			id = outcome.ledgerId,
			delta = outcome.bonusStamps.toLong(),
			reason = StampLedgerReason.RESTED_RHYTHM_BONUS.name,
			reference_session_id = null,
			week_key_iso = outcome.weekKeyIso,
			created_at_epoch_ms = nowEpochMs,
		)
		return outcome
	}
}
