import CapyClubCore
import CapyClubShared
import Testing

@Suite("CPYAnalyticsGuardrailMapper")
struct CPYAnalyticsGuardrailMapperTests {
	@Test func toPayload_stripsModalityAndMinimumDayForHealthKitBackedSteps() {
		let event = CPYAnalyticsEventWorkoutLogged(
			source: CPYWorkoutLoggedSourceLiveWorkout(modality: .running, isMinimumDay: true),
			muscleMemoryBonusApplied: false
		)

		let payload = CPYAnalyticsGuardrailMapper.shared.toPayload(
			event: event,
			isHealthKitBackedSteps: true,
			isIos: true
		)

		#expect(payload.name == "workout_logged")
		#expect(payload.parameters["source"] == "live_workout")
		#expect(payload.parameters["modality"] == nil)
		#expect(payload.parameters["is_minimum_day"] == nil)
		#expect(payload.parameters["muscle_memory_bonus_applied"] == "false")
	}

	@Test func toPayload_clampsIosOnboardingHealthStatusToPromptCompleted() {
		let event = CPYAnalyticsEventOnboardingCompleted(
			usedDefaultName: true,
			weeklyGoal: 3,
			healthStatus: "authorized"
		)

		let payload = CPYAnalyticsGuardrailMapper.shared.toPayload(
			event: event,
			isHealthKitBackedSteps: false,
			isIos: true
		)

		#expect(payload.name == "onboarding_completed")
		#expect(
			payload.parameters["health_status"] == CPYAnalyticsGuardrailMapper.shared.HEALTH_STATUS_PROMPT_COMPLETED
		)
	}
}
