package com.capyclub.app.health

import com.capyclub.app.model.WorkoutModality
import kotlin.native.ObjCName

/**
 * Normalized workout sample imported from a platform health store.
 *
 * @property externalUuid Stable platform-assigned UUID string used for deduplication.
 * @property startedAtEpochMs Workout start timestamp in Unix epoch milliseconds.
 * @property endedAtEpochMs Workout end timestamp in Unix epoch milliseconds.
 * @property durationSeconds Non-negative workout duration in whole seconds.
 * @property modality Normalized workout modality mapped from the platform activity type.
 * @property sourceName Optional display name of the app or device that recorded the workout.
 */
@ObjCName(name = "CPYHealthWorkoutSample", swiftName = "CPYHealthWorkoutSample", exact = true)
data class HealthWorkoutSample(
	val externalUuid: String,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Int,
	val modality: WorkoutModality,
	val sourceName: String? = null,
)
