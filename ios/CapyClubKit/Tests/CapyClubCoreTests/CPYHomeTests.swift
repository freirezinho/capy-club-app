import CapyClubCore
import CapyClubShared
import CapyClubUI
import Foundation
import Testing

@MainActor
@Suite("Home VIP Scene & 2-Tap Logging", .serialized)
struct CPYHomeTests {
	private static let baseDate = Date(timeIntervalSince1970: 1_798_502_400)
	private static let runWeekSeed = Int(Date().timeIntervalSince1970) % 10_000

	private static func testDate(weekOffset: Int) -> Date {
		let totalWeeks = runWeekSeed + weekOffset
		return baseDate.addingTimeInterval(Double(totalWeeks) * 7 * 86_400)
	}

	@Test func logTodayWorkout_persistsTodaySessionAndActivatesUndoBanner() {
		let nowDate = Self.testDate(weekOffset: 10)
		let harness = CPYHomeDatabaseHarness(weeklyGoal: 3, baseDate: nowDate)
		let interactor = harness.makeInteractor(now: { nowDate })
		interactor.loadHome()

		interactor.logTodayWorkout(modality: .running)

		#expect(harness.activeSessionCount() == 1)
		#expect(interactor.state.weeklyCompleted == 1)
		#expect(interactor.state.stampBalance > 0)
		if case let .active(_, modality, stampsEarned) = interactor.state.undoBanner {
			#expect(modality == .running)
			#expect(stampsEarned > 0)
		} else {
			Issue.record("Expected active undo banner after 2-tap log")
		}
		#expect(interactor.lastAnalyticsPayload?.name == "workout_logged")
		#expect(interactor.lastAnalyticsPayload?.parameters["source"] == "retroactive_log")
		#expect(interactor.lastAnalyticsPayload?.parameters["modality"] == "RUNNING")
	}

	@Test func undoLastWorkout_softDeletesSessionAndClearsBanner() {
		let nowDate = Self.testDate(weekOffset: 11)
		let harness = CPYHomeDatabaseHarness(weeklyGoal: 3, baseDate: nowDate)
		let interactor = harness.makeInteractor(now: { nowDate })
		interactor.loadHome()
		interactor.logTodayWorkout(modality: .yoga)
		let balanceAfterLog = interactor.state.stampBalance

		interactor.undoLastWorkout()

		#expect(harness.activeSessionCount() == 0)
		#expect(interactor.state.undoBanner == .none)
		#expect(interactor.state.stampBalance < balanceAfterLog)
	}

	@Test func logTodayWorkout_emitsWeeklyGoalMetWhenCrossingGoal() {
		let nowDate = Self.testDate(weekOffset: 12)
		let harness = CPYHomeDatabaseHarness(weeklyGoal: 1, baseDate: nowDate)
		let interactor = harness.makeInteractor(now: { nowDate })
		interactor.loadHome()

		interactor.logTodayWorkout(modality: .weightlifting)

		let goalEvents = harness.analytics.events.compactMap { $0 as? CPYAnalyticsEventWeeklyGoalMet }
		#expect(goalEvents.count == 1)
		#expect(goalEvents.first?.weeklyGoal == 1)
	}

	@Test func logTodayWorkout_stripsModalityWhenHealthKitBackedSteps() {
		let nowDate = Self.testDate(weekOffset: 13)
		let harness = CPYHomeDatabaseHarness(weeklyGoal: 3, baseDate: nowDate)
		let interactor = harness.makeInteractor(now: { nowDate })
		interactor.loadHome()

		interactor.logTodayWorkout(modality: .walking, isHealthKitBackedSteps: true)

		#expect(interactor.lastAnalyticsPayload?.name == "workout_logged")
		#expect(interactor.lastAnalyticsPayload?.parameters["source"] == "retroactive_log")
		#expect(interactor.lastAnalyticsPayload?.parameters["modality"] == nil)
		#expect(interactor.lastAnalyticsPayload?.parameters["is_minimum_day"] == nil)
	}

	@Test func claimStepsMinimumDay_logsPassiveClaimAndMarksCardClaimed() {
		let nowDate = Self.testDate(weekOffset: 14)
		let harness = CPYHomeDatabaseHarness(weeklyGoal: 3, baseDate: nowDate)
		let interactor = harness.makeInteractor(
			now: { nowDate },
			initialState: CPYHomeState(
				priorityCandidates: [.stepsMinimumDay(currentSteps: 6500, goalSteps: 5000, isClaimed: false)]
			)
		)
		interactor.loadHome()

		interactor.handlePriorityCardAction(.claimStepsMinimumDay)

		#expect(harness.activeSessionCount() == 1)
		#expect(interactor.lastAnalyticsPayload?.name == "workout_logged")
		#expect(interactor.lastAnalyticsPayload?.parameters["source"] == "passive_claim")
		#expect(interactor.lastAnalyticsPayload?.parameters["modality"] == nil)
		let presenter = CPYHomePresenter(locale: Locale(identifier: "en"))
		let card = presenter.resolvePriorityCard(from: interactor.state.priorityCandidates)
		#expect(card?.action == nil)
		#expect(card?.statusBadgeText == "Claimed for today")
	}

	@Test func prioritySlot_prefersExternalBatchClaimOverStepsAndProExpired() {
		let presenter = CPYHomePresenter(locale: Locale(identifier: "en"))
		let externalCard = CPYHomeExternalClaimCard(
			id: "batch-1",
			title: "2 workouts ready",
			subtitle: "Review and claim together.",
			actionTitle: "Claim all"
		)
		let candidates: [CPYHomePriorityCardCandidate] = [
			.proExpiredNotice,
			.stepsMinimumDay(currentSteps: 6000, goalSteps: 5000, isClaimed: false),
			.externalBatchClaim(externalCard)
		]

		let winner = presenter.resolvePriorityCard(from: candidates)

		#expect(winner?.title == "2 workouts ready")
		#expect(winner?.action == .claimExternalBatch(id: "batch-1"))
	}

	@Test func sceneFactory_assemblesVIPStack() {
		let harness = CPYHomeDatabaseHarness(weeklyGoal: 3, baseDate: Self.testDate(weekOffset: 15))
		let controller = CPYHomeSceneFactory.makeViewController(
			completeWorkoutUseCase: harness.completeWorkoutUseCase,
			deleteSessionUseCase: harness.deleteSessionUseCase,
			reconcileWeeklyBonusUseCase: harness.reconcileWeeklyBonusUseCase,
			changeBus: harness.changeBus,
			analytics: harness.analytics,
			autoLoad: false
		)

		controller.loadViewIfNeeded()

		#expect(controller.interactor != nil)
		#expect(controller.router != nil)
	}
}
