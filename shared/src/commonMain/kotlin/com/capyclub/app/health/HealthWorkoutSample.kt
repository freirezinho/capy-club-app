package com.capyclub.app.health

/**
 * Normalized workout sample imported from a platform health store.
 *
 * @property externalUuid Stable platform-assigned UUID string used for deduplication.
 * @property startedAtEpochMs Workout start timestamp in Unix epoch milliseconds.
 * @property endedAtEpochMs Workout end timestamp in Unix epoch milliseconds.
 * @property durationSeconds Non-negative workout duration in whole seconds.
 * @property rawActivityType Normalized modality identifier (e.g., `RUNNING`, `WEIGHTLIFTING`, `OTHER`).
 * @property sourceName Optional display name of the app or device that recorded the workout.
 */
data class HealthWorkoutSample(
	val externalUuid: String,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Int,
	val rawActivityType: String,
	val sourceName: String? = null,
)
