package com.capyclub.app.usecase

import com.capyclub.app.DefaultEconomyAndPauseEngine
import com.capyclub.app.DefaultWorkoutIngestionEngine
import com.capyclub.app.EconomyAndPauseEngine
import com.capyclub.app.EconomyConfig
import com.capyclub.app.ExistingSessionRecord
import com.capyclub.app.IngestionResult
import com.capyclub.app.MuscleMemoryPayout
import com.capyclub.app.RejectionReason
import com.capyclub.app.StampLedgerReason
import com.capyclub.app.StampPayoutBreakdown
import com.capyclub.app.SyncTrainingSessionInput
import com.capyclub.app.ValidatedSession
import com.capyclub.app.WorkoutIngestionEngine
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.db.User_profile
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.evolution.DefaultEvolutionEngine
import com.capyclub.app.evolution.EvolutionConfig
import com.capyclub.app.evolution.EvolutionEngine
import com.capyclub.app.evolution.EvolutionOutcome
import com.capyclub.app.evolution.EvolutionPresets
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WidgetSnapshot
import com.capyclub.app.model.WorkoutModality
import kotlin.native.ObjCName

/**
 * Interval phase block recorded during a live training session.
 *
 * @property id Unique block identifier.
 * @property sortOrder Zero-based ordering index within the parent session.
 * @property phaseType Phase category such as `ACTIVE` or `REST`.
 * @property durationSeconds Elapsed duration of this phase in seconds.
 * @property blockLabel Optional display label for structured sessions.
 * @property setsRepsJson Optional serialized sets/reps payload reserved for future releases.
 */
@ObjCName(name = "CPYSessionBlockInput", swiftName = "CPYSessionBlockInput", exact = true)
data class SessionBlockInput(
	val id: String,
	val sortOrder: Int,
	val phaseType: String,
	val durationSeconds: Long,
	val blockLabel: String? = null,
	val setsRepsJson: String? = null,
)

/** Source-specific workout payload passed into [CompleteWorkoutUseCase]. */
@ObjCName(name = "CPYCompleteWorkoutInput", swiftName = "CPYCompleteWorkoutInput", exact = true)
sealed interface CompleteWorkoutInput {
	/**
	 * In-app live timer workout submission with optional phase blocks.
	 *
	 * @property input Raw live session timing and modality payload.
	 * @property blocks Ordered phase intervals recorded during the live session.
	 * @property checkpointSessionId Optional checkpoint ID to clear; clears all checkpoints when `null`.
	 */
	data class LiveWorkout(
		val input: SyncTrainingSessionInput,
		val blocks: List<SessionBlockInput> = emptyList(),
		val checkpointSessionId: String? = null,
	) : CompleteWorkoutInput

	/**
	 * Two-tap retroactive workout log scoped to [todayIso].
	 *
	 * @property modality Selected workout modality.
	 * @property dateIso Requested calendar date (`YYYY-MM-DD`).
	 * @property todayIso Current local calendar date (`YYYY-MM-DD`).
	 * @property loggedAtEpochMs Log timestamp in Unix epoch milliseconds.
	 */
	data class RetroactiveLog(
		val modality: WorkoutModality,
		val dateIso: String,
		val todayIso: String,
		val loggedAtEpochMs: Long,
	) : CompleteWorkoutInput

	/**
	 * Minimum-day check-in produced from daily phone step count.
	 *
	 * @property todayIso Current local calendar date (`YYYY-MM-DD`).
	 * @property loggedAtEpochMs Check-in timestamp in Unix epoch milliseconds.
	 */
	data class StepsMinimumDay(val todayIso: String, val loggedAtEpochMs: Long) : CompleteWorkoutInput

	/**
	 * Pre-validated external health workout claimed by the user.
	 *
	 * @property session Validated external workout ready for atomic persistence.
	 */
	data class ExternalHealthSync(val session: ValidatedSession) : CompleteWorkoutInput
}

/**
 * Request for validating and atomically committing a completed workout session.
 *
 * @property sessionId Unique identifier to assign to the newly persisted session.
 * @property workoutInput Source-specific workout payload.
 * @property nowEpochMs Current wall-clock timestamp in Unix epoch milliseconds.
 * @property tier Active subscription tier used when rebuilding the widget snapshot.
 * @property tzOffsetMinutes Local timezone offset from UTC in minutes.
 * @property deferStage3Banner When `true`, reaching a Stage 3 branch sets `stage3_banner_deferred = 1` without unlocking Stage 3.
 */
@ObjCName(name = "CPYCompleteWorkoutRequest", swiftName = "CPYCompleteWorkoutRequest", exact = true)
data class CompleteWorkoutRequest(
	val sessionId: String,
	val workoutInput: CompleteWorkoutInput,
	val nowEpochMs: Long,
	val tier: SubscriptionTier = SubscriptionTier.FREE,
	val tzOffsetMinutes: Int = 0,
	val deferStage3Banner: Boolean = false,
)

/**
 * Receipt returned to presentation layers after a workout is committed.
 *
 * @property sessionId Identifier of the newly persisted session.
 * @property session Normalized session record stored in SQLite.
 * @property payoutBreakdown Stamp breakdown across base, Muscle Memory, and rested rhythm bonuses.
 * @property newBalance Resulting Club Stamp balance after committing all ledger entries.
 * @property totalWorkouts Cumulative active workout count including this session.
 * @property stageUnlocked Newly unlocked evolution stage or milestone identifier, or `null` when unchanged.
 */
@ObjCName(name = "CPYClubReceipt", swiftName = "CPYClubReceipt", exact = true)
data class ClubReceipt(
	val sessionId: String,
	val session: ValidatedSession,
	val payoutBreakdown: StampPayoutBreakdown,
	val newBalance: Int,
	val totalWorkouts: Int,
	val stageUnlocked: String?,
)

/** Outcome produced by [CompleteWorkoutUseCase]. */
@ObjCName(name = "CPYCompleteWorkoutResult", swiftName = "CPYCompleteWorkoutResult", exact = true)
sealed interface CompleteWorkoutResult {
	/**
	 * Validation passed and all session, progression, and ledger updates committed atomically.
	 *
	 * @property receipt Summary of the logged session, earned stamps, and progression milestone.
	 * @property evolutionOutcome Progression result returned by the evolution engine.
	 * @property widgetSnapshot Refreshed widget snapshot reflecting the committed state.
	 * @property endLiveSession Whether the caller should end an active Live Activity / timer session.
	 */
	data class Accepted(
		val receipt: ClubReceipt,
		val evolutionOutcome: EvolutionOutcome,
		val widgetSnapshot: WidgetSnapshot,
		val endLiveSession: Boolean,
	) : CompleteWorkoutResult

	/**
	 * Validation failed and no database rows or events were emitted.
	 *
	 * @property reason Domain reason the workout was rejected.
	 */
	data class Rejected(val reason: RejectionReason) : CompleteWorkoutResult
}

/**
 * Bundled domain engines and configurations injected into [CompleteWorkoutUseCase].
 *
 * @property ingestionEngine Validation and adaptive-cap engine.
 * @property evolutionEngine Progression and path-inference engine.
 * @property economyEngine Stamp payout and mood engine.
 * @property evolutionConfig Active evolution tree configuration.
 * @property economyConfig Active stamp payout configuration.
 */
@ObjCName(name = "CPYCompleteWorkoutEngines", swiftName = "CPYCompleteWorkoutEngines", exact = true)
data class CompleteWorkoutEngines(
	val ingestionEngine: WorkoutIngestionEngine = DefaultWorkoutIngestionEngine(),
	val evolutionEngine: EvolutionEngine = DefaultEvolutionEngine(),
	val economyEngine: EconomyAndPauseEngine = DefaultEconomyAndPauseEngine(),
	val evolutionConfig: EvolutionConfig = EvolutionPresets.v09DefaultConfig(),
	val economyConfig: EconomyConfig = EconomyConfig(),
)

/**
 * Validates and atomically persists a workout session, evaluates evolution progression, appends stamp ledger
 * entries, clears any active checkpoint for live workouts, emits domain change events, and refreshes widget state.
 */
@ObjCName(name = "CPYCompleteWorkoutUseCase", swiftName = "CPYCompleteWorkoutUseCase", exact = true)
class CompleteWorkoutUseCase(
	private val executor: SerialDatabaseExecutor,
	private val widgetSnapshotBuilder: BuildWidgetSnapshotUseCase,
	private val engines: CompleteWorkoutEngines = CompleteWorkoutEngines(),
	private val changeBus: DomainChangeBus = DomainChangeBus(),
	private val widgetSnapshotHook: WidgetSnapshotHook = WidgetSnapshotHook {},
) {
	/** Executes the workout completion workflow synchronously on [executor]. */
	fun execute(request: CompleteWorkoutRequest): CompleteWorkoutResult {
		val result =
			executor.transaction { db ->
				completeInTransaction(db, request)
			}

		if (result is CompleteWorkoutResult.Accepted) {
			changeBus.publish(
				DomainChangeEvent.WorkoutCompleted(
					sessionId = request.sessionId,
					stageUnlocked = result.receipt.stageUnlocked,
					balance = result.receipt.newBalance,
				),
			)
			result.receipt.payoutBreakdown.restedBonusOutcome?.let { bonus ->
				changeBus.publish(
					DomainChangeEvent.WeeklyBonusReconciled(
						weekKeyIso = bonus.weekKeyIso,
						stampsAwarded = bonus.bonusStamps,
					),
				)
			}
			changeBus.publish(DomainChangeEvent.WidgetSnapshotUpdated(result.widgetSnapshot))
			widgetSnapshotHook.onSnapshotUpdated(result.widgetSnapshot)
		}
		return result
	}

	private fun completeInTransaction(db: CapyClubDatabase, request: CompleteWorkoutRequest): CompleteWorkoutResult {
		val historicalSessions =
			db.sessionsQueries
				.selectAllActiveSessions()
				.executeAsList()
				.map { it.toExistingSessionRecord() }

		val validatedSession =
			when (val resolved = resolveValidatedSession(request.workoutInput, historicalSessions)) {
				is IngestionResult.Accepted -> resolved.session
				is IngestionResult.Rejected -> return CompleteWorkoutResult.Rejected(resolved.reason)
			}

		val profile =
			checkNotNull(db.userProfileQueries.selectProfile().executeAsOneOrNull()) {
				"User profile must exist before completing a workout."
			}

		val previousWorkoutEpochMs = db.sessionsQueries.lastWorkoutEpochMs().executeAsOne().MAX
		val daysSincePreviousWorkout =
			previousWorkoutEpochMs?.let { prev ->
				((validatedSession.endedAtEpochMs - prev).coerceAtLeast(0L) / TimeConstants.DAY_MS).toInt()
			}

		val netActiveBasePayoutsOnDate = countNetBasePayoutsOnDate(db, validatedSession.calendarDateIso)
		persistSessionAndLiveBlocks(db, request, validatedSession)

		val allActiveSessions = db.sessionsQueries.selectAllActiveSessions().executeAsList()
		val totalWorkouts = allActiveSessions.size
		val evolutionOutcome =
			engines.evolutionEngine.evaluateAfterLog(
				currentState = profile.toEvolutionProfileState(totalWorkouts),
				recentSessions = allActiveSessions.map { it.toSessionSummary() },
				config = engines.evolutionConfig,
			)

		val payout =
			calculatePayout(
				db = db,
				profile = profile,
				session = validatedSession,
				netActiveBasePayoutsOnDate = netActiveBasePayoutsOnDate,
				daysSincePreviousWorkout = daysSincePreviousWorkout,
				nowEpochMs = request.nowEpochMs,
				tzOffsetMinutes = request.tzOffsetMinutes,
			)

		appendPayoutLedgerEntries(
			db = db,
			sessionId = request.sessionId,
			payout = payout.breakdown,
			weekKeyIso = payout.weekKeyIso,
			nowEpochMs = request.nowEpochMs,
		)

		val stageUnlocked =
			persistProfileUpdate(
				db = db,
				profile = profile,
				outcome = evolutionOutcome,
				deferStage3Banner = request.deferStage3Banner,
				updatedReturnBonusRemaining = payout.breakdown.updatedReturnBonusRemaining,
				nowEpochMs = request.nowEpochMs,
			)

		val newBalance = db.currentStampBalance()
		val snapshot =
			widgetSnapshotBuilder.buildFromDatabase(
				db,
				BuildWidgetSnapshotRequest(
					tier = request.tier,
					nowEpochMs = request.nowEpochMs,
					tzOffsetMinutes = request.tzOffsetMinutes,
				),
			)

		return CompleteWorkoutResult.Accepted(
			receipt =
			ClubReceipt(
				sessionId = request.sessionId,
				session = validatedSession,
				payoutBreakdown = payout.breakdown,
				newBalance = newBalance,
				totalWorkouts = totalWorkouts,
				stageUnlocked = stageUnlocked,
			),
			evolutionOutcome = evolutionOutcome,
			widgetSnapshot = snapshot,
			endLiveSession = request.workoutInput is CompleteWorkoutInput.LiveWorkout,
		)
	}

	private fun resolveValidatedSession(
		workoutInput: CompleteWorkoutInput,
		historicalSessions: List<ExistingSessionRecord>,
	): IngestionResult = when (workoutInput) {
		is CompleteWorkoutInput.LiveWorkout ->
			engines.ingestionEngine.ingestSyncTrainingSession(workoutInput.input, historicalSessions)
		is CompleteWorkoutInput.RetroactiveLog ->
			engines.ingestionEngine.ingestRetroactiveTrainingSession(
				modality = workoutInput.modality,
				dateIso = workoutInput.dateIso,
				todayIso = workoutInput.todayIso,
				loggedAtEpochMs = workoutInput.loggedAtEpochMs,
			)
		is CompleteWorkoutInput.StepsMinimumDay ->
			IngestionResult.Accepted(
				engines.ingestionEngine.createStepsMinimumDaySession(
					todayIso = workoutInput.todayIso,
					loggedAtEpochMs = workoutInput.loggedAtEpochMs,
				),
			)
		is CompleteWorkoutInput.ExternalHealthSync -> {
			val externalUuid = workoutInput.session.externalHealthUuid
			if (externalUuid != null && historicalSessions.any { it.externalHealthUuid == externalUuid }) {
				IngestionResult.Rejected(RejectionReason.DUPLICATE_WITHIN_WINDOW)
			} else {
				IngestionResult.Accepted(workoutInput.session)
			}
		}
	}

	private fun persistSessionAndLiveBlocks(
		db: CapyClubDatabase,
		request: CompleteWorkoutRequest,
		validatedSession: ValidatedSession,
	) {
		db.sessionsQueries.insertSession(
			id = request.sessionId,
			source = validatedSession.source.name,
			modality = validatedSession.modality?.name,
			is_minimum_day = if (validatedSession.isMinimumDay) 1L else 0L,
			started_at_epoch_ms = validatedSession.startedAtEpochMs,
			ended_at_epoch_ms = validatedSession.endedAtEpochMs,
			duration_seconds = validatedSession.durationSeconds,
			active_seconds = validatedSession.activeSeconds,
			rest_seconds = validatedSession.restSeconds,
			external_health_uuid = validatedSession.externalHealthUuid,
			calendar_date_iso = validatedSession.calendarDateIso,
			updated_at = request.nowEpochMs,
		)
		val liveInput = request.workoutInput as? CompleteWorkoutInput.LiveWorkout ?: return
		liveInput.blocks.forEach { block ->
			db.sessionBlocksQueries.insertBlock(
				id = block.id,
				session_id = request.sessionId,
				sort_order = block.sortOrder.toLong(),
				phase_type = block.phaseType,
				duration_seconds = block.durationSeconds,
				block_label = block.blockLabel,
				sets_reps_json = block.setsRepsJson,
				updated_at = request.nowEpochMs,
			)
		}
		val checkpointId = liveInput.checkpointSessionId
		if (checkpointId != null) {
			db.activeSessionCheckpointQueries.deleteCheckpoint(checkpointId)
		} else {
			db.activeSessionCheckpointQueries.deleteAllCheckpoints()
		}
	}

	private fun countNetBasePayoutsOnDate(db: CapyClubDatabase, calendarDateIso: String): Int = db.stampLedgerQueries
		.selectBaseLedgerEntriesForDate(calendarDateIso)
		.executeAsList()
		.groupBy { it.reference_session_id }
		.count { (sessionId, rows) -> sessionId != null && rows.sumOf { it.delta } > 0L }

	private fun calculatePayout(
		db: CapyClubDatabase,
		profile: User_profile,
		session: ValidatedSession,
		netActiveBasePayoutsOnDate: Int,
		daysSincePreviousWorkout: Int?,
		nowEpochMs: Long,
		tzOffsetMinutes: Int,
	): PayoutCalculation {
		val weekStartDay = profile.week_start_day.toInt().coerceIn(MIN_WEEK_START_DAY, MAX_WEEK_START_DAY)
		val sessionEpochDay = CalendarDateMath.parseIsoDateToEpochDay(session.calendarDateIso)
		val todayEpochDay = CalendarDateMath.epochMsToLocalEpochDay(nowEpochMs, tzOffsetMinutes)
		val onboardedEpochDay = CalendarDateMath.parseIsoDateToEpochDay(profile.onboarded_date_iso)
		val weekWindow = CalendarDateMath.weekWindow(sessionEpochDay, weekStartDay)

		val weeklyGoal =
			db.userPreferenceKvQueries
				.selectPreference(UserPreferenceKeys.WEEKLY_GOAL)
				.executeAsOneOrNull()
				?.value_
				?.toIntOrNull()
				?.coerceIn(MIN_WEEKLY_GOAL, MAX_WEEKLY_GOAL)
				?: DEFAULT_WEEKLY_GOAL

		val weekSessions =
			db.sessionsQueries
				.selectSessionsInDateRange(
					startDateIso = weekWindow.startDateIso,
					endDateIso = weekWindow.endDateIso,
				)
				.executeAsList()
		val activeEpochDays =
			weekSessions.mapTo(mutableSetOf()) { CalendarDateMath.parseIsoDateToEpochDay(it.calendar_date_iso) }
		val hasConfirmedRestDay =
			CalendarDateMath.hasConfirmedRestDay(
				window = weekWindow,
				todayEpochDay = todayEpochDay,
				onboardedEpochDay = onboardedEpochDay,
				activeEpochDays = activeEpochDays,
			)
		val hasActiveRecoveryDay = weekSessions.any { it.is_minimum_day != 0L }

		val weekEntries =
			db.stampLedgerQueries
				.selectLedgerForWeek(weekWindow.weekKeyIso)
				.executeAsList()
				.mapNotNull { it.toDomainEntry() }
		val weeklyBaseEarned = engines.economyEngine.calculateWeeklyBaseStampsEarned(weekEntries)
		val restedLedgerId = EconomyAndPauseEngine.restedBonusLedgerId(weekWindow.weekKeyIso)
		val restedAlreadyAwarded = db.stampLedgerQueries.selectEntryById(restedLedgerId).executeAsOneOrNull() != null

		val breakdown =
			engines.economyEngine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = netActiveBasePayoutsOnDate,
				weeklyGoal = weeklyGoal,
				distinctActiveDaysThisWeek = activeEpochDays.size,
				hasConfirmedRestDay = hasConfirmedRestDay,
				hasActiveRecoveryDay = hasActiveRecoveryDay,
				weeklyBaseStampsAlreadyEarned = weeklyBaseEarned,
				restedBonusAlreadyAwardedThisWeek = restedAlreadyAwarded,
				daysSincePreviousWorkout = daysSincePreviousWorkout,
				returnBonusRemaining = profile.return_bonus_remaining.toInt(),
				weekKeyIso = weekWindow.weekKeyIso,
				config = engines.economyConfig,
			)
		return PayoutCalculation(weekKeyIso = weekWindow.weekKeyIso, breakdown = breakdown)
	}

	private fun appendPayoutLedgerEntries(
		db: CapyClubDatabase,
		sessionId: String,
		payout: StampPayoutBreakdown,
		weekKeyIso: String,
		nowEpochMs: Long,
	) {
		if (payout.baseStamps > 0) {
			db.stampLedgerQueries.appendLedgerEntry(
				id = "$sessionId:BASE",
				delta = payout.baseStamps.toLong(),
				reason = StampLedgerReason.BASE_WORKOUT.name,
				reference_session_id = sessionId,
				week_key_iso = weekKeyIso,
				created_at_epoch_ms = nowEpochMs,
			)
		}
		when (val mm = payout.muscleMemoryPayout) {
			is MuscleMemoryPayout.Triggered ->
				db.stampLedgerQueries.appendLedgerEntry(
					id = "$sessionId:MM_TRIGGER",
					delta = mm.stamps.toLong(),
					reason = StampLedgerReason.MUSCLE_MEMORY_TRIGGER.name,
					reference_session_id = sessionId,
					week_key_iso = weekKeyIso,
					created_at_epoch_ms = nowEpochMs,
				)
			is MuscleMemoryPayout.Bonus ->
				db.stampLedgerQueries.appendLedgerEntry(
					id = "$sessionId:MM_BONUS",
					delta = mm.stamps.toLong(),
					reason = StampLedgerReason.MUSCLE_MEMORY_BONUS.name,
					reference_session_id = sessionId,
					week_key_iso = weekKeyIso,
					created_at_epoch_ms = nowEpochMs,
				)
			MuscleMemoryPayout.None -> Unit
		}
		payout.restedBonusOutcome?.let { bonus ->
			db.stampLedgerQueries.appendLedgerEntry(
				id = bonus.ledgerId,
				delta = bonus.bonusStamps.toLong(),
				reason = StampLedgerReason.RESTED_RHYTHM_BONUS.name,
				reference_session_id = null,
				week_key_iso = bonus.weekKeyIso,
				created_at_epoch_ms = nowEpochMs,
			)
		}
	}

	private fun persistProfileUpdate(
		db: CapyClubDatabase,
		profile: User_profile,
		outcome: EvolutionOutcome,
		deferStage3Banner: Boolean,
		updatedReturnBonusRemaining: Int,
		nowEpochMs: Long,
	): String? {
		var unlockedStage = profile.unlocked_stage_number
		var unlockedNodeId = profile.unlocked_node_id
		var activePath = profile.active_path
		var stage3Deferred = profile.stage3_banner_deferred
		var guard36Shown = profile.guard_36_plus_shown
		var courtesyExpires = profile.courtesy_switch_expires_epoch_ms
		var stageUnlocked: String? = null

		when (outcome) {
			is EvolutionOutcome.LinearEvolution -> {
				if (outcome.newStageNumber.toLong() > unlockedStage) {
					unlockedStage = outcome.newStageNumber.toLong()
					unlockedNodeId = outcome.newNodeId
					stageUnlocked = outcome.milestoneStage
				}
			}
			is EvolutionOutcome.BranchEvolution -> {
				if (deferStage3Banner) {
					stage3Deferred = 1L
				} else if (outcome.newStageNumber.toLong() > unlockedStage) {
					unlockedStage = outcome.newStageNumber.toLong()
					unlockedNodeId = outcome.inference.selectedNodeId
					activePath = outcome.pathTag?.name
					stage3Deferred = 0L
					courtesyExpires = nowEpochMs + EvolutionConfig.COURTESY_SWITCH_WINDOW_MS
					stageUnlocked = outcome.milestoneStage
				}
			}
			is EvolutionOutcome.ArtGuardTriggered -> {
				guard36Shown = 1L
				stageUnlocked = outcome.milestoneStage
			}
			EvolutionOutcome.DeferredBranchPending, EvolutionOutcome.NoChange -> Unit
		}

		db.userProfileQueries.upsertProfile(
			id = profile.id,
			onboarded_at_epoch_ms = profile.onboarded_at_epoch_ms,
			onboarded_date_iso = profile.onboarded_date_iso,
			week_start_day = profile.week_start_day,
			pending_week_start_day = profile.pending_week_start_day,
			unlocked_stage_number = unlockedStage,
			unlocked_node_id = unlockedNodeId,
			active_path = activePath,
			stage3_banner_deferred = stage3Deferred,
			guard_36_plus_shown = guard36Shown,
			return_bonus_remaining = updatedReturnBonusRemaining.toLong(),
			pro_card_dismissed_at_epoch_ms = profile.pro_card_dismissed_at_epoch_ms,
			pro_expired_banner_pending = profile.pro_expired_banner_pending,
			last_path_switch_epoch_ms = profile.last_path_switch_epoch_ms,
			courtesy_switch_expires_epoch_ms = courtesyExpires,
			updated_at = nowEpochMs,
		)
		return stageUnlocked
	}

	private data class PayoutCalculation(val weekKeyIso: String, val breakdown: StampPayoutBreakdown)
}
