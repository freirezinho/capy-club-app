package com.capyclub.app.health

/**
 * Synchronous KMP port for passive health data produced by platform-native async adapters
 * (`CPYHealthKitAdapter` on iOS, `HealthConnectAdapter` on Android).
 *
 * Intentionally excludes `suspend` and `Flow` so the Swift/XCFramework boundary stays pure.
 */
interface HealthDataSource {
	fun authorizationState(): HealthAuthState
	fun readWorkouts(sinceEpochMs: Long): List<HealthWorkoutSample>
	fun readDailySteps(dateIso: String): HealthStepSummary
}
