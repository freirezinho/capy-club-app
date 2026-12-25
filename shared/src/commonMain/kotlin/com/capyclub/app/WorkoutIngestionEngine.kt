package com.capyclub.app

import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WorkoutModality
import kotlin.native.ObjCName

/**
 * Domain engine responsible for validating, capping, classifying, and deduplicating workout sessions
 * across in-app live workout, retroactive log, daily steps, and external health-sync sources.
 */
@ObjCName(name = "CPYWorkoutIngestionEngine", swiftName = "CPYWorkoutIngestionEngine", exact = true)
interface WorkoutIngestionEngine {
	/**
	 * Validates a synchronous in-app live workout session and applies the adaptive outlier duration cap.
	 */
	fun ingestSyncTrainingSession(
		input: SyncTrainingSessionInput,
		historicalSessions: List<ExistingSessionRecord>,
	): IngestionResult

	/**
	 * Validates a retroactive session log, accepting entries only for [todayIso].
	 */
	fun ingestRetroactiveTrainingSession(
		modality: WorkoutModality,
		dateIso: String,
		todayIso: String,
		loggedAtEpochMs: Long,
	): IngestionResult

	/**
	 * Evaluates whether [stepsCount] qualifies for a steps minimum-day prompt on [todayIso].
	 */
	fun ingestDailySteps(
		stepsCount: Int,
		todayIso: String,
		hasPendingHealthSync: Boolean,
		hasLoggedSessionToday: Boolean,
		dismissedUuids: Set<String>,
		stepThreshold: Int = DEFAULT_STEP_THRESHOLD,
	): StepsIngestionOutcome

	/**
	 * Constructs a validated zero-duration minimum-day session originating from daily steps.
	 */
	fun createStepsMinimumDaySession(todayIso: String, loggedAtEpochMs: Long): ValidatedSession

	/**
	 * Computes the adaptive outlier duration cap in seconds from uncapped positive-duration history.
	 */
	fun computeAdaptiveCapSeconds(historicalSessions: List<ExistingSessionRecord>): Long

	/**
	 * Filters external workout samples down to those eligible to be shown as pending import candidates.
	 */
	fun filterPendingExternal(
		samples: List<ExternalWorkout>,
		existingSessions: List<ExistingSessionRecord>,
		dismissedUuids: Set<String>,
		onboardedAtEpochMs: Long? = null,
	): List<ExternalWorkout>

	/**
	 * Evaluates and claims a batch of external workouts, tracking intra-batch duplicates and overlaps.
	 */
	fun ingestExternalTrainingSessionBatch(
		items: List<ExternalClaimItem>,
		existingSessions: List<ExistingSessionRecord>,
		dismissedUuids: Set<String>,
		onboardedAtEpochMs: Long? = null,
	): BatchClaimResult

	companion object {
		const val DEFAULT_STEP_THRESHOLD: Int = 3_000

		/** Builds the stable dismissal key for a steps minimum-day prompt on [dateIso]. */
		fun stepsDismissalKey(dateIso: String): String = "STEPS:$dateIso"
	}
}

@ObjCName(name = "CPYDefaultWorkoutIngestionEngine", swiftName = "CPYDefaultWorkoutIngestionEngine", exact = true)
class DefaultWorkoutIngestionEngine(private val config: IngestionConfig = IngestionConfig()) : WorkoutIngestionEngine {

	override fun ingestSyncTrainingSession(
		input: SyncTrainingSessionInput,
		historicalSessions: List<ExistingSessionRecord>,
	): IngestionResult {
		if (input.durationSeconds < config.minLiveWorkoutDurationSeconds) {
			return IngestionResult.Rejected(RejectionReason.DURATION_UNDER_TWO_MINUTES)
		}

		val capSeconds = computeAdaptiveCapSeconds(historicalSessions)
		val wasCapped = input.durationSeconds > capSeconds
		val recordedDuration = if (wasCapped) capSeconds else input.durationSeconds
		val recordedEndEpochMs =
			if (wasCapped) input.startedAtEpochMs + capSeconds * TimeConstants.MILLIS_PER_SECOND else input.endedAtEpochMs
		val recordedActive = input.activeSeconds.coerceIn(0L, recordedDuration)
		val recordedRest = input.restSeconds.coerceIn(0L, (recordedDuration - recordedActive).coerceAtLeast(0L))

		val session =
			ValidatedSession(
				source = SessionSource.LIVE_WORKOUT,
				modality = input.modality,
				isMinimumDay =
				isMinimumDay(
					source = SessionSource.LIVE_WORKOUT,
					modality = input.modality,
					durationSeconds = recordedDuration,
				),
				startedAtEpochMs = input.startedAtEpochMs,
				endedAtEpochMs = recordedEndEpochMs,
				durationSeconds = recordedDuration,
				activeSeconds = recordedActive,
				restSeconds = recordedRest,
				calendarDateIso = input.calendarDateIso,
				outlierCap = if (wasCapped) OutlierCap.Capped(capSeconds) else OutlierCap.Uncapped,
			)

		return IngestionResult.Accepted(session)
	}

	override fun ingestRetroactiveTrainingSession(
		modality: WorkoutModality,
		dateIso: String,
		todayIso: String,
		loggedAtEpochMs: Long,
	): IngestionResult {
		if (dateIso != todayIso) {
			return IngestionResult.Rejected(RejectionReason.RETROACTIVE_OUTSIDE_TODAY)
		}

		return IngestionResult.Accepted(
			ValidatedSession(
				source = SessionSource.RETROACTIVE_LOG,
				modality = modality,
				isMinimumDay =
				isMinimumDay(
					source = SessionSource.RETROACTIVE_LOG,
					modality = modality,
					durationSeconds = 0L,
				),
				startedAtEpochMs = loggedAtEpochMs,
				endedAtEpochMs = loggedAtEpochMs,
				durationSeconds = 0L,
				activeSeconds = 0L,
				restSeconds = 0L,
				calendarDateIso = todayIso,
			),
		)
	}

	override fun ingestDailySteps(
		stepsCount: Int,
		todayIso: String,
		hasPendingHealthSync: Boolean,
		hasLoggedSessionToday: Boolean,
		dismissedUuids: Set<String>,
		stepThreshold: Int,
	): StepsIngestionOutcome {
		val dismissalKey = WorkoutIngestionEngine.stepsDismissalKey(todayIso)
		if (dismissalKey in dismissedUuids) {
			return StepsIngestionOutcome.Dismissed(dismissalKey)
		}
		if (hasPendingHealthSync) {
			return StepsIngestionOutcome.SuppressedByPendingHealthSync
		}
		if (hasLoggedSessionToday) {
			return StepsIngestionOutcome.AlreadyLoggedToday
		}
		if (stepsCount < stepThreshold) {
			return StepsIngestionOutcome.BelowThreshold(stepsCount = stepsCount, threshold = stepThreshold)
		}
		return StepsIngestionOutcome.Eligible(stepsCount = stepsCount, dismissalKey = dismissalKey)
	}

	override fun createStepsMinimumDaySession(todayIso: String, loggedAtEpochMs: Long): ValidatedSession =
		ValidatedSession(
			source = SessionSource.STEPS_MIN_DAY,
			modality = null,
			isMinimumDay = true,
			startedAtEpochMs = loggedAtEpochMs,
			endedAtEpochMs = loggedAtEpochMs,
			durationSeconds = 0L,
			activeSeconds = 0L,
			restSeconds = 0L,
			calendarDateIso = todayIso,
		)

	override fun computeAdaptiveCapSeconds(historicalSessions: List<ExistingSessionRecord>): Long {
		val uncappedDurations =
			historicalSessions
				.asSequence()
				.filter { !it.wasCappedOutlier && it.durationSeconds > 0L }
				.map { it.durationSeconds }
				.sorted()
				.toList()

		if (uncappedDurations.size < config.adaptiveCapMinHistoryCount) {
			return config.adaptiveCapDefaultSeconds
		}

		val mid = uncappedDurations.size / 2
		val median =
			if (uncappedDurations.size % 2 == 1) {
				uncappedDurations[mid].toDouble()
			} else {
				(uncappedDurations[mid - 1] + uncappedDurations[mid]) / 2.0
			}

		return (median * config.adaptiveCapMultiplier)
			.toLong()
			.coerceIn(config.adaptiveCapMinSeconds, config.adaptiveCapMaxSeconds)
	}

	override fun filterPendingExternal(
		samples: List<ExternalWorkout>,
		existingSessions: List<ExistingSessionRecord>,
		dismissedUuids: Set<String>,
		onboardedAtEpochMs: Long?,
	): List<ExternalWorkout> {
		val existingExternalUuids =
			existingSessions
				.mapNotNullTo(mutableSetOf()) { it.externalHealthUuid }
		val timedExisting = existingSessions.filter { it.source.isTimedForOverlap() }

		return samples.filter { sample ->
			externalSkipReason(
				sample = sample,
				dismissedUuids = dismissedUuids,
				knownExternalUuids = existingExternalUuids,
				timedSessions = timedExisting,
				onboardedAtEpochMs = onboardedAtEpochMs,
			) == null
		}
	}

	override fun ingestExternalTrainingSessionBatch(
		items: List<ExternalClaimItem>,
		existingSessions: List<ExistingSessionRecord>,
		dismissedUuids: Set<String>,
		onboardedAtEpochMs: Long?,
	): BatchClaimResult {
		val knownExternalUuids =
			existingSessions
				.mapNotNullTo(mutableSetOf()) { it.externalHealthUuid }
		val timedSessions =
			existingSessions
				.filter { it.source.isTimedForOverlap() }
				.toMutableList()

		val claimed = mutableListOf<ValidatedSession>()
		val skipped = mutableListOf<SkippedExternalItem>()

		for (item in items) {
			val sample = item.sample
			val skipReason =
				externalSkipReason(
					sample = sample,
					dismissedUuids = dismissedUuids,
					knownExternalUuids = knownExternalUuids,
					timedSessions = timedSessions,
					onboardedAtEpochMs = onboardedAtEpochMs,
				)
			if (skipReason != null) {
				skipped.add(SkippedExternalItem(externalUuid = sample.externalUuid, reason = skipReason))
				continue
			}

			val effectiveModality = item.modalityOverride ?: sample.modality
			val session =
				ValidatedSession(
					source = SessionSource.HEALTH_SYNC,
					modality = effectiveModality,
					isMinimumDay =
					isMinimumDay(
						source = SessionSource.HEALTH_SYNC,
						modality = effectiveModality,
						durationSeconds = sample.durationSeconds,
					),
					startedAtEpochMs = sample.startedAtEpochMs,
					endedAtEpochMs = sample.endedAtEpochMs,
					durationSeconds = sample.durationSeconds,
					activeSeconds = sample.durationSeconds,
					restSeconds = 0L,
					calendarDateIso = sample.calendarDateIso,
					externalHealthUuid = sample.externalUuid,
				)
			claimed.add(session)
			knownExternalUuids.add(sample.externalUuid)
			timedSessions.add(
				ExistingSessionRecord(
					id = sample.externalUuid,
					source = SessionSource.HEALTH_SYNC,
					startedAtEpochMs = sample.startedAtEpochMs,
					endedAtEpochMs = sample.endedAtEpochMs,
					durationSeconds = sample.durationSeconds,
					calendarDateIso = sample.calendarDateIso,
					externalHealthUuid = sample.externalUuid,
				),
			)
		}

		val mostRecent = claimed.maxByOrNull { it.endedAtEpochMs }
		return BatchClaimResult(
			claimed = claimed,
			skipped = skipped,
			mostRecentClaimedSession = mostRecent,
		)
	}

	private fun externalSkipReason(
		sample: ExternalWorkout,
		dismissedUuids: Set<String>,
		knownExternalUuids: Set<String>,
		timedSessions: List<ExistingSessionRecord>,
		onboardedAtEpochMs: Long?,
	): ExternalSkipReason? {
		if (sample.externalUuid in dismissedUuids) {
			return ExternalSkipReason.DISMISSED
		}
		if (sample.externalUuid in knownExternalUuids) {
			return ExternalSkipReason.ALREADY_IMPORTED
		}
		if (onboardedAtEpochMs != null && sample.endedAtEpochMs < onboardedAtEpochMs) {
			return ExternalSkipReason.BEFORE_ONBOARDING
		}
		if (
			sample.isAutoDetected &&
			sample.modality == WorkoutModality.WALKING &&
			sample.durationSeconds < config.minAutoWalkDurationSeconds
		) {
			return ExternalSkipReason.AUTO_WALK_UNDER_TEN_MINUTES
		}
		val overlaps =
			timedSessions.any { existing ->
				overlapsWithinWindow(
					startA = sample.startedAtEpochMs,
					endA = sample.endedAtEpochMs,
					startB = existing.startedAtEpochMs,
					endB = existing.endedAtEpochMs,
					windowMs = config.dedupWindowMillis,
				)
			}
		if (overlaps) {
			return ExternalSkipReason.DUPLICATE_WITHIN_WINDOW
		}
		return null
	}

	private fun isMinimumDay(source: SessionSource, modality: WorkoutModality, durationSeconds: Long): Boolean =
		when (source) {
			SessionSource.STEPS_MIN_DAY -> true
			SessionSource.RETROACTIVE_LOG -> modality == WorkoutModality.MOBILITY
			SessionSource.LIVE_WORKOUT, SessionSource.HEALTH_SYNC ->
				modality == WorkoutModality.MOBILITY ||
					(
						modality == WorkoutModality.WALKING &&
							durationSeconds <= config.walkingMinimumDayMaxSeconds
						)
		}

	private fun SessionSource.isTimedForOverlap(): Boolean =
		this == SessionSource.LIVE_WORKOUT || this == SessionSource.HEALTH_SYNC

	private fun overlapsWithinWindow(startA: Long, endA: Long, startB: Long, endB: Long, windowMs: Long): Boolean =
		startA <= endB + windowMs && endA >= startB - windowMs
}
