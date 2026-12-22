package com.capyclub.app

enum class SessionSource {
	TIMER,
	TWO_TAP,
	HEALTH_SYNC,
	STEPS_MIN_DAY,
}

enum class RejectionReason {
	DURATION_UNDER_TWO_MINUTES,
	DUPLICATE_WITHIN_WINDOW,
	RETROACTIVE_OUTSIDE_TODAY,
}

enum class ExternalSkipReason {
	DISMISSED,
	ALREADY_IMPORTED,
	AUTO_WALK_UNDER_TEN_MINUTES,
	DUPLICATE_WITHIN_WINDOW,
	BEFORE_ONBOARDING,
}

data class IngestionConfig(
	val minTimerDurationSeconds: Long = 120L,
	val adaptiveCapMinSeconds: Long = 60L * 60L,
	val adaptiveCapMaxSeconds: Long = 180L * 60L,
	val adaptiveCapDefaultSeconds: Long = 90L * 60L,
	val adaptiveCapMinHistoryCount: Int = 3,
	val adaptiveCapMultiplier: Double = 2.0,
	val defaultDailyStepThreshold: Int = 3_000,
	val minAutoWalkDurationSeconds: Long = 10L * 60L,
	val walkingMinimumDayMaxSeconds: Long = 15L * 60L,
	val dedupWindowMillis: Long = 30L * 60L * 1_000L,
)

/** Minimal view of an existing persisted session used for ingestion deduplication. */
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

data class SyncTrainingSessionInput(
	val modality: String,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val activeSeconds: Long,
	val restSeconds: Long,
	val calendarDateIso: String,
)

data class ExternalWorkout(
	val externalUuid: String,
	val modality: String,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val calendarDateIso: String,
	val isAutoDetected: Boolean = false,
)

data class ExternalClaimItem(
	val sample: ExternalWorkout,
	val modalityOverride: String? = null,
)

data class ValidatedSession(
	val source: SessionSource,
	val modality: String?,
	val isMinimumDay: Boolean,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Long,
	val activeSeconds: Long,
	val restSeconds: Long,
	val calendarDateIso: String,
	val externalHealthUuid: String? = null,
	val wasCappedOutlier: Boolean = false,
	val appliedCapSeconds: Long? = null,
)

sealed interface IngestionResult {
	data class Accepted(val session: ValidatedSession) : IngestionResult
	data class Rejected(val reason: RejectionReason) : IngestionResult
}

sealed interface StepsIngestionOutcome {
	data class Eligible(val stepsCount: Int, val dismissalKey: String) : StepsIngestionOutcome
	data class BelowThreshold(val stepsCount: Int, val threshold: Int) : StepsIngestionOutcome
	data object AlreadyLoggedToday : StepsIngestionOutcome
	data object SuppressedByPendingHealthSync : StepsIngestionOutcome
	data class Dismissed(val dismissalKey: String) : StepsIngestionOutcome
}

data class SkippedExternalItem(
	val externalUuid: String,
	val reason: ExternalSkipReason,
)

data class BatchClaimResult(
	val claimed: List<ValidatedSession>,
	val skipped: List<SkippedExternalItem>,
	val mostRecentClaimedSession: ValidatedSession?,
)
