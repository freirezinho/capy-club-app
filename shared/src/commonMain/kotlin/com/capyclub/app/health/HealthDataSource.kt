package com.capyclub.app.health

import kotlin.native.ObjCName

/** Synchronous port; intentionally excludes `suspend`/`Flow` so the Swift/XCFramework boundary stays pure. */
@ObjCName(name = "CPYHealthDataSource", swiftName = "CPYHealthDataSource", exact = true)
interface HealthDataSource {
	/** Returns the current honest authorization state without assuming read access was granted. */
	fun authorizationState(): HealthAuthState

	/**
	 * Reads workouts ending at or after [sinceEpochMs] (Unix epoch milliseconds).
	 */
	fun readWorkouts(sinceEpochMs: Long): List<HealthWorkoutSample>

	/**
	 * Reads the daily step total for [dateIso] formatted as `YYYY-MM-DD` in the user's local calendar.
	 */
	fun readDailySteps(dateIso: String): HealthStepSummary
}
