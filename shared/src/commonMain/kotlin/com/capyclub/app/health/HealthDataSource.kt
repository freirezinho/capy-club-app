package com.capyclub.app.health

/** Synchronous port; intentionally excludes `suspend`/`Flow` so the Swift/XCFramework boundary stays pure. */
interface HealthDataSource {
	fun authorizationState(): HealthAuthState
	fun readWorkouts(sinceEpochMs: Long): List<HealthWorkoutSample>
	fun readDailySteps(dateIso: String): HealthStepSummary
}
