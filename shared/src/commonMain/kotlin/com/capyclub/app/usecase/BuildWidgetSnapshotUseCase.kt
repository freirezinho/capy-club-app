package com.capyclub.app.usecase

import com.capyclub.app.DefaultEconomyAndPauseEngine
import com.capyclub.app.EconomyAndPauseEngine
import com.capyclub.app.MoodState
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.model.CosmeticAssetRef
import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WidgetSnapshot
import kotlin.native.ObjCName

/**
 * Input parameters for building a deterministic [WidgetSnapshot].
 *
 * @property tier Active subscription tier governing widget copy and entitlement behavior.
 * @property nowEpochMs Current wall-clock timestamp in Unix epoch milliseconds.
 * @property tzOffsetMinutes Local timezone offset from UTC in minutes.
 */
@ObjCName(name = "CPYBuildWidgetSnapshotRequest", swiftName = "CPYBuildWidgetSnapshotRequest", exact = true)
data class BuildWidgetSnapshotRequest(
	val tier: SubscriptionTier = SubscriptionTier.FREE,
	val nowEpochMs: Long,
	val tzOffsetMinutes: Int = 0,
)

/**
 * Computes a deterministic [WidgetSnapshot] from SQLite state, subscription tier, and local calendar boundaries.
 *
 * @property executor Serial database boundary used for consistent reads.
 * @property economyEngine Pure domain engine evaluating companion mood state.
 * @property cosmeticCatalog Catalog used to resolve equipped cosmetic IDs into [CosmeticAssetRef] values.
 * @property defaultMascotName Fallback mascot name when no preference is stored.
 * @property defaultWeeklyGoal Fallback weekly goal (`1..7`) when no preference is stored.
 */
@ObjCName(name = "CPYBuildWidgetSnapshotUseCase", swiftName = "CPYBuildWidgetSnapshotUseCase", exact = true)
class BuildWidgetSnapshotUseCase(
	private val executor: SerialDatabaseExecutor,
	private val economyEngine: EconomyAndPauseEngine = DefaultEconomyAndPauseEngine(),
	private val cosmeticCatalog: CosmeticCatalog = InMemoryCosmeticCatalog(emptyList()),
	private val defaultMascotName: String = DEFAULT_MASCOT_NAME,
	private val defaultWeeklyGoal: Int = DEFAULT_WEEKLY_GOAL,
) {
	/** Reads current database state and builds a fresh [WidgetSnapshot] for [request]. */
	fun execute(request: BuildWidgetSnapshotRequest): WidgetSnapshot = executor.read { db ->
		buildFromDatabase(db, request)
	}

	internal fun buildFromDatabase(db: CapyClubDatabase, request: BuildWidgetSnapshotRequest): WidgetSnapshot {
		val profile = db.userProfileQueries.selectProfile().executeAsOneOrNull()
		val todayEpochDay = CalendarDateMath.epochMsToLocalEpochDay(request.nowEpochMs, request.tzOffsetMinutes)
		val nextMidnightEpochMs = CalendarDateMath.localEpochDayStartEpochMs(todayEpochDay + 1L, request.tzOffsetMinutes)

		if (profile == null) {
			val defaultWeek = CalendarDateMath.weekWindow(todayEpochDay, MIN_WEEK_START_DAY)
			val nextWeekStartEpochMs =
				CalendarDateMath.localEpochDayStartEpochMs(defaultWeek.nextWeekStartEpochDay, request.tzOffsetMinutes)
			return WidgetSnapshot(
				isOnboarded = false,
				mascotName = defaultMascotName,
				stageId = PRE_ONBOARDING_STAGE_ID,
				moodState = MoodState.NORMAL,
				weeklyCompleted = 0,
				weeklyGoal = defaultWeeklyGoal.coerceIn(MIN_WEEKLY_GOAL, MAX_WEEKLY_GOAL),
				restedBonusReady = false,
				restedBonusReadyAtEpochMs = null,
				tier = request.tier,
				equippedHeadAsset = cosmeticCatalog.defaultItemFor(CosmeticCategory.HEAD)?.assetRef,
				equippedSceneAsset = cosmeticCatalog.defaultItemFor(CosmeticCategory.SCENE)?.assetRef,
				equippedWidgetFrameAsset = cosmeticCatalog.defaultItemFor(CosmeticCategory.WIDGET_FRAME)?.assetRef,
				glowExpiresAtEpochMs = null,
				day4TransitionEpochMs = 0L,
				day14TransitionEpochMs = 0L,
				nextMidnightEpochMs = nextMidnightEpochMs,
				nextWeekStartEpochMs = nextWeekStartEpochMs,
			)
		}

		val prefs =
			db.userPreferenceKvQueries
				.selectAllPreferences()
				.executeAsList()
				.associate { it.key to it.value_ }

		val mascotName = prefs[UserPreferenceKeys.MASCOT_NAME]?.takeIf { it.isNotBlank() } ?: defaultMascotName
		val weeklyGoal =
			prefs[UserPreferenceKeys.WEEKLY_GOAL]?.toIntOrNull()?.coerceIn(MIN_WEEKLY_GOAL, MAX_WEEKLY_GOAL)
				?: defaultWeeklyGoal.coerceIn(MIN_WEEKLY_GOAL, MAX_WEEKLY_GOAL)
		val weekStartDay = profile.week_start_day.toInt().coerceIn(MIN_WEEK_START_DAY, MAX_WEEK_START_DAY)
		val weekWindow = CalendarDateMath.weekWindow(todayEpochDay, weekStartDay)
		val nextWeekStartEpochMs =
			CalendarDateMath.localEpochDayStartEpochMs(weekWindow.nextWeekStartEpochDay, request.tzOffsetMinutes)

		val weekSessions =
			db.sessionsQueries
				.selectSessionsInDateRange(
					startDateIso = weekWindow.startDateIso,
					endDateIso = weekWindow.endDateIso,
				)
				.executeAsList()
		val activeEpochDays =
			weekSessions
				.mapTo(mutableSetOf()) { CalendarDateMath.parseIsoDateToEpochDay(it.calendar_date_iso) }
		val weeklyCompleted = activeEpochDays.size
		val onboardedEpochDay = CalendarDateMath.parseIsoDateToEpochDay(profile.onboarded_date_iso)
		val hasConfirmedRestDay =
			CalendarDateMath.hasConfirmedRestDay(
				window = weekWindow,
				todayEpochDay = todayEpochDay,
				onboardedEpochDay = onboardedEpochDay,
				activeEpochDays = activeEpochDays,
			)
		val hasActiveRecoveryDay = weekSessions.any { it.is_minimum_day != 0L }
		val restedLedgerId = EconomyAndPauseEngine.restedBonusLedgerId(weekWindow.weekKeyIso)
		val bonusAlreadyAwarded = db.stampLedgerQueries.selectEntryById(restedLedgerId).executeAsOneOrNull() != null
		val restConditionMet = if (weeklyGoal >= MAX_WEEKLY_GOAL) hasActiveRecoveryDay else hasConfirmedRestDay
		val restedBonusReady = bonusAlreadyAwarded || (weeklyCompleted >= weeklyGoal && restConditionMet)
		val restedBonusReadyAtEpochMs =
			if (!restedBonusReady && weeklyGoal < MAX_WEEKLY_GOAL && weeklyCompleted >= weeklyGoal) {
				CalendarDateMath.nextRestDayConfirmationEpochMs(
					window = weekWindow,
					todayEpochDay = todayEpochDay,
					onboardedEpochDay = onboardedEpochDay,
					activeEpochDays = activeEpochDays,
					tzOffsetMinutes = request.tzOffsetMinutes,
				)
			} else {
				null
			}

		val lastWorkoutEpochMs = db.sessionsQueries.lastWorkoutEpochMs().executeAsOne().MAX
		val moodState = economyEngine.evaluateMoodState(request.nowEpochMs, lastWorkoutEpochMs)
		val glowExpiresAtEpochMs =
			lastWorkoutEpochMs
				?.let { it + EconomyAndPauseEngine.TWO_HOURS_MS }
				?.takeIf { request.nowEpochMs < it }
		val day4TransitionEpochMs =
			lastWorkoutEpochMs?.let { it + EconomyAndPauseEngine.CHILLING_THRESHOLD_DAYS * TimeConstants.DAY_MS } ?: 0L
		val day14TransitionEpochMs =
			lastWorkoutEpochMs?.let { it + EconomyAndPauseEngine.COZY_THRESHOLD_DAYS * TimeConstants.DAY_MS } ?: 0L

		return WidgetSnapshot(
			isOnboarded = true,
			mascotName = mascotName,
			stageId = profile.unlocked_node_id,
			moodState = moodState,
			weeklyCompleted = weeklyCompleted,
			weeklyGoal = weeklyGoal,
			restedBonusReady = restedBonusReady,
			restedBonusReadyAtEpochMs = restedBonusReadyAtEpochMs,
			tier = request.tier,
			equippedHeadAsset = resolveEquippedAsset(prefs, CosmeticCategory.HEAD),
			equippedSceneAsset = resolveEquippedAsset(prefs, CosmeticCategory.SCENE),
			equippedWidgetFrameAsset = resolveEquippedAsset(prefs, CosmeticCategory.WIDGET_FRAME),
			glowExpiresAtEpochMs = glowExpiresAtEpochMs,
			day4TransitionEpochMs = day4TransitionEpochMs,
			day14TransitionEpochMs = day14TransitionEpochMs,
			nextMidnightEpochMs = nextMidnightEpochMs,
			nextWeekStartEpochMs = nextWeekStartEpochMs,
		)
	}

	private fun resolveEquippedAsset(prefs: Map<String, String>, category: CosmeticCategory): CosmeticAssetRef? {
		val equippedId = prefs[UserPreferenceKeys.equippedSlotKey(category)]
		val resolved = equippedId?.let { cosmeticCatalog.findById(it) } ?: cosmeticCatalog.defaultItemFor(category)
		return resolved?.assetRef
	}

	private companion object {
		const val PRE_ONBOARDING_STAGE_ID: String = "1"
	}
}
