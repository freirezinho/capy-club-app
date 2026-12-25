package com.capyclub.app

import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WorkoutModality
import kotlin.native.ObjCName

@ObjCName(name = "CPYSessionSource", swiftName = "CPYSessionSource", exact = true)
enum class SessionSource {
	LIVE_WORKOUT,
	RETROACTIVE_LOG,
	HEALTH_SYNC,
	STEPS_MIN_DAY,
}

@ObjCName(name = "CPYRejectionReason", swiftName = "CPYRejectionReason", exact = true)
enum class RejectionReason {
	DURATION_UNDER_TWO_MINUTES,
	DUPLICATE_WITHIN_WINDOW,
	RETROACTIVE_OUTSIDE_TODAY,
}

@ObjCName(name = "CPYExternalSkipReason", swiftName = "CPYExternalSkipReason", exact = true)
enum class ExternalSkipReason {
	DISMISSED,
	ALREADY_IMPORTED,
	AUTO_WALK_UNDER_TEN_MINUTES,
	DUPLICATE_WITHIN_WINDOW,
	BEFORE_ONBOARDING,
}

/**
 * Thresholds and guardrails governing workout session validation, adaptive capping, and deduplication.
 *
 * @property minLiveWorkoutDurationSeconds Minimum duration in seconds required for a live workout session to be accepted.
 * @property adaptiveCapMinSeconds Lower bound in seconds for the adaptive outlier duration cap.
 * @property adaptiveCapMaxSeconds Upper bound in seconds for the adaptive outlier duration cap.
 * @property adaptiveCapDefaultSeconds Fallback cap in seconds used when fewer than [adaptiveCapMinHistoryCount] uncapped sessions exist.
 * @property adaptiveCapMinHistoryCount Minimum count of uncapped positive-duration sessions required before computing a median-based cap.
 * @property adaptiveCapMultiplier Multiplier applied to the historical median duration to derive the adaptive cap.
 * @property defaultDailyStepThreshold Minimum daily step count required to qualify for a steps minimum-day prompt.
 * @property minAutoWalkDurationSeconds Minimum duration in seconds required for auto-detected walking workouts to avoid being skipped.
 * @property walkingMinimumDayMaxSeconds Maximum duration in seconds for a walking session to be classified as a minimum day.
 * @property dedupWindowMillis Tolerance window in milliseconds around timed session boundaries used for overlap deduplication.
 */
@ObjCName(name = "CPYIngestionConfig", swiftName = "CPYIngestionConfig", exact = true)
data class IngestionConfig(
	val minLiveWorkoutDurationSeconds: Long = 120L,
	val adaptiveCapMinSeconds: Long = 60L * 60L,
	val adaptiveCapMaxSeconds: Long = 180L * 60L,
	val adaptiveCapDefaultSeconds: Long = 90L * 60L,
	val adaptiveCapMinHistoryCount: Int = 3,
	val adaptiveCapMultiplier: Double = 2.0,
	val defaultDailyStepThreshold: Int = 3_000,
	val minAutoWalkDurationSeconds: Long = 10L * 60L,
	val walkingMinimumDayMaxSeconds: Long = 15L * 60L,
	val dedupWindowMillis: Long = 30L * TimeConstants.MILLIS_PER_MINUTE,
)

/**
 * Persisted session summary used as historical context for adaptive capping and duplicate detection.
 *
 * @property id Unique internal session identifier.
 * @property source Origin channel through which the session was recorded.
 * @property startedAtEpochMs Session start timestamp in epoch milliseconds.
 * @property endedAtEpochMs Session end timestamp in epoch milliseconds.
 * @property durationSeconds Recorded session duration in seconds.
 * @property calendarDateIso Local calendar date in ISO-8601 format (`YYYY-MM-DD`).
 * @property externalHealthUuid External health-provider workout UUID, or `null` for non-imported sessions.
 * @property wasCappedOutlier Whether this session's duration was clamped by the adaptive outlier cap; capped sessions are excluded from future median calculations.
 */
@ObjCName(name = "CPYExistingSessionRecord", swiftName = "CPYExistingSessionRecord", exact = true)
data class ExistingSessionRecord(
	val id: String,
	val source: SessionSource,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val calendarDateIso: String,
	val externalHealthUuid: String? = null,
	val wasCappedOutlier: Boolean = false,
)

/**
 * Raw payload produced by an in-app live workout before validation and adaptive capping.
 *
 * @property modality Workout modality selected for the session.
 * @property startedAtEpochMs Workout start timestamp in epoch milliseconds.
 * @property endedAtEpochMs Workout end timestamp in epoch milliseconds.
 * @property durationSeconds Total elapsed workout duration in seconds.
 * @property activeSeconds Active movement duration in seconds.
 * @property restSeconds Rest duration in seconds.
 * @property calendarDateIso Local calendar date in ISO-8601 format (`YYYY-MM-DD`).
 */
@ObjCName(name = "CPYSyncTrainingSessionInput", swiftName = "CPYSyncTrainingSessionInput", exact = true)
data class SyncTrainingSessionInput(
	val modality: WorkoutModality,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val activeSeconds: Long,
	val restSeconds: Long,
	val calendarDateIso: String,
)

/**
 * External workout sample read from a platform health provider prior to filtering and import.
 *
 * @property externalUuid Provider-assigned unique workout identifier.
 * @property modality Provider-mapped workout modality.
 * @property startedAtEpochMs Workout start timestamp in epoch milliseconds.
 * @property endedAtEpochMs Workout end timestamp in epoch milliseconds.
 * @property durationSeconds Workout duration in seconds.
 * @property calendarDateIso Local calendar date in ISO-8601 format (`YYYY-MM-DD`).
 * @property isAutoDetected Whether the sample was automatically detected by the platform rather than explicitly started by the user.
 */
@ObjCName(name = "CPYExternalWorkout", swiftName = "CPYExternalWorkout", exact = true)
data class ExternalWorkout(
	val externalUuid: String,
	val modality: WorkoutModality,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val calendarDateIso: String,
	val isAutoDetected: Boolean = false,
)

/**
 * External workout paired with an optional user-selected modality override for batch claiming.
 *
 * @property sample External health-provider workout candidate to evaluate and claim.
 * @property modalityOverride Replacement modality to persist instead of [sample]'s modality, or `null` to keep the original.
 */
@ObjCName(name = "CPYExternalClaimItem", swiftName = "CPYExternalClaimItem", exact = true)
data class ExternalClaimItem(val sample: ExternalWorkout, val modalityOverride: WorkoutModality? = null)

/**
 * Indicates whether a validated session's duration was clamped by the adaptive outlier cap.
 */
@ObjCName(name = "CPYOutlierCap", swiftName = "CPYOutlierCap", exact = true)
sealed interface OutlierCap {
	/** The session duration fell within the adaptive cap and was kept unmodified. */
	data object Uncapped : OutlierCap

	/**
	 * The session duration exceeded the adaptive cap and was clamped.
	 *
	 * @property capSeconds Applied duration ceiling in seconds.
	 */
	data class Capped(val capSeconds: Long) : OutlierCap
}

/**
 * Normalized workout session ready for persistence after ingestion validation rules have passed.
 *
 * @property source Origin channel that produced the session.
 * @property modality Workout modality identifier, or `null` for modality-less minimum days (such as steps).
 * @property isMinimumDay Whether the session counts as a minimum-day entry rather than a full workout.
 * @property startedAtEpochMs Effective start timestamp in epoch milliseconds.
 * @property endedAtEpochMs Effective end timestamp in epoch milliseconds; adjusted to `startedAtEpochMs + capSeconds * 1_000L` when capped.
 * @property durationSeconds Recorded duration in seconds, clamped to the adaptive cap when applicable.
 * @property activeSeconds Recorded active duration in seconds, constrained to `0..durationSeconds`.
 * @property restSeconds Recorded rest duration in seconds, constrained to `0..(durationSeconds - activeSeconds)`.
 * @property calendarDateIso Local calendar date in ISO-8601 format (`YYYY-MM-DD`).
 * @property externalHealthUuid External health-provider workout UUID for imported sessions, or `null` otherwise.
 * @property outlierCap Outlier capping status applied to this session.
 */
@ObjCName(name = "CPYValidatedSession", swiftName = "CPYValidatedSession", exact = true)
data class ValidatedSession(
	val source: SessionSource,
	val modality: WorkoutModality?,
	val isMinimumDay: Boolean,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val activeSeconds: Long,
	val restSeconds: Long,
	val calendarDateIso: String,
	val externalHealthUuid: String? = null,
	val outlierCap: OutlierCap = OutlierCap.Uncapped,
)

/**
 * Outcome of validating a single synchronous or retroactive workout submission.
 */
@ObjCName(name = "CPYIngestionResult", swiftName = "CPYIngestionResult", exact = true)
sealed interface IngestionResult {
	/**
	 * Validation succeeded and produced a normalized session ready for persistence.
	 *
	 * @property session Validated session payload.
	 */
	data class Accepted(val session: ValidatedSession) : IngestionResult

	/**
	 * Validation failed and the submission must not be persisted.
	 *
	 * @property reason Domain reason the submission was rejected.
	 */
	data class Rejected(val reason: RejectionReason) : IngestionResult
}

/**
 * Eligibility decision produced when evaluating today's daily step count for a minimum-day prompt.
 */
@ObjCName(name = "CPYStepsIngestionOutcome", swiftName = "CPYStepsIngestionOutcome", exact = true)
sealed interface StepsIngestionOutcome {
	/**
	 * Step count meets the threshold and no suppression rule applies.
	 *
	 * @property stepsCount Observed daily step count.
	 * @property dismissalKey Stable key used to record dismissal for the evaluated date.
	 */
	data class Eligible(val stepsCount: Int, val dismissalKey: String) : StepsIngestionOutcome

	/**
	 * Step count is strictly below the required daily threshold.
	 *
	 * @property stepsCount Observed daily step count.
	 * @property threshold Required minimum step count.
	 */
	data class BelowThreshold(val stepsCount: Int, val threshold: Int) : StepsIngestionOutcome

	/** A workout session has already been logged for today. */
	data object AlreadyLoggedToday : StepsIngestionOutcome

	/** Prompt is deferred because unreviewed external health-sync workouts are pending. */
	data object SuppressedByPendingHealthSync : StepsIngestionOutcome

	/**
	 * The user previously dismissed the steps prompt for this date.
	 *
	 * @property dismissalKey Dismissal key matched in the dismissed set.
	 */
	data class Dismissed(val dismissalKey: String) : StepsIngestionOutcome
}

/**
 * Record of an external workout sample excluded during batch claiming.
 *
 * @property externalUuid Provider-assigned UUID of the skipped workout.
 * @property reason Reason the workout was not claimed.
 */
@ObjCName(name = "CPYSkippedExternalItem", swiftName = "CPYSkippedExternalItem", exact = true)
data class SkippedExternalItem(val externalUuid: String, val reason: ExternalSkipReason)

/**
 * Summary of claiming a batch of external health-provider workouts.
 *
 * @property claimed Sessions accepted for persistence, in evaluation order.
 * @property skipped Samples excluded along with their skip reasons.
 * @property mostRecentClaimedSession Claimed session with the greatest `endedAtEpochMs`, or `null` if none were claimed.
 */
@ObjCName(name = "CPYBatchClaimResult", swiftName = "CPYBatchClaimResult", exact = true)
data class BatchClaimResult(
	val claimed: List<ValidatedSession>,
	val skipped: List<SkippedExternalItem>,
	val mostRecentClaimedSession: ValidatedSession?,
)
