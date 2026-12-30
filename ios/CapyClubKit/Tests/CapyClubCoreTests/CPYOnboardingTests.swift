import CapyClubCore
import CapyClubShared
import CapyClubUI
import Foundation
import Testing

private final class SpyOnboardingAnalytics: CPYAnalyticsProvider {
	private(set) var events: [CPYAnalyticsEvent] = []

	func track(event: CPYAnalyticsEvent) {
		events.append(event)
	}

	func setUserProperties(properties: [String: CPYAnalyticsValue]) {}

	func resetAnonymousId() {}

	func stepViewedNumbers() -> [Int] {
		events.compactMap { event in
			(event as? CPYAnalyticsEventOnboardingStepViewed).map { Int($0.stepNumber) }
		}
	}

	func completedEvents() -> [CPYAnalyticsEventOnboardingCompleted] {
		events.compactMap { $0 as? CPYAnalyticsEventOnboardingCompleted }
	}
}

private actor StubOnboardingHealthAuthorizer: CPYOnboardingHealthAuthorizing {
	private let response: CPYHealthAuthState
	private(set) var requestCount = 0

	init(response: CPYHealthAuthState) {
		self.response = response
	}

	func requestAuthorization() async -> CPYHealthAuthState {
		requestCount += 1
		return response
	}
}

private final class RecordingWidgetSnapshotHook: CPYWidgetSnapshotHook {
	private(set) var snapshots: [CPYWidgetSnapshot] = []

	func onSnapshotUpdated(snapshot: CPYWidgetSnapshot) {
		snapshots.append(snapshot)
	}
}

@MainActor
private final class SpyOnboardingDisplay: CPYOnboardingDisplayLogic {
	private(set) var displayedViewModels: [CPYOnboardingViewModel] = []
	private(set) var completions: [CPYOnboardingCompletion] = []

	func display(_ viewModel: CPYOnboardingViewModel) {
		displayedViewModels.append(viewModel)
	}

	func displayCompleted(_ completion: CPYOnboardingCompletion) {
		completions.append(completion)
	}
}

@MainActor
@Suite("Onboarding VIP Flow", .serialized)
struct CPYOnboardingTests {
	private let fixedDate = Date(timeIntervalSince1970: 1_735_689_600)
	private var fixedCalendar: Calendar {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
		return calendar
	}

	private func makeExecutor() -> CPYSerialDatabaseExecutor {
		let database = CPYDatabaseFactory().create(path: "capy-onboarding-test-\(UUID().uuidString).sqlite")
		return CPYSerialDatabaseExecutor(database: database)
	}

	@Test func startOnboarding_displaysStepOneAndTracksViewOnce() {
		let executor = makeExecutor()
		let analytics = SpyOnboardingAnalytics()
		let display = SpyOnboardingDisplay()
		let presenter = CPYOnboardingPresenter(locale: Locale(identifier: "en"))
		presenter.viewController = display
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: executor,
			analytics: analytics,
			locale: Locale(identifier: "en"),
			calendar: fixedCalendar,
			now: { fixedDate },
			presenter: presenter
		)

		interactor.startOnboarding()
		interactor.startOnboarding()

		let latest = display.displayedViewModels.last
		#expect(latest?.currentStep == .mascotName)
		#expect(latest?.showsBackButton == false)
		#expect(latest?.stepIndicatorText == "Step 1 of 3")
		#expect(analytics.stepViewedNumbers() == [1])
	}

	@Test func stepNavigation_tracksEachStepOnceAcrossBackAndForward() {
		let executor = makeExecutor()
		let analytics = SpyOnboardingAnalytics()
		let display = SpyOnboardingDisplay()
		let presenter = CPYOnboardingPresenter(locale: Locale(identifier: "en"))
		presenter.viewController = display
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: executor,
			analytics: analytics,
			locale: Locale(identifier: "en"),
			calendar: fixedCalendar,
			now: { fixedDate },
			presenter: presenter
		)

		interactor.startOnboarding()
		interactor.continueFromCurrentStep()
		interactor.goBack()
		interactor.continueFromCurrentStep()
		interactor.continueFromCurrentStep()

		#expect(interactor.state.currentStep == .healthPermission)
		#expect(display.displayedViewModels.last?.showsBackButton == true)
		#expect(display.displayedViewModels.last?.stepIndicatorText == "Step 3 of 3")
		#expect(analytics.stepViewedNumbers() == [1, 2, 3])
	}

	@Test func selectWeeklyGoal_clampsToSupportedRangeOneThroughSeven() {
		let executor = makeExecutor()
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: executor,
			calendar: fixedCalendar,
			now: { fixedDate }
		)

		interactor.selectWeeklyGoal(0)
		#expect(interactor.state.weeklyGoal == 1)

		interactor.selectWeeklyGoal(9)
		#expect(interactor.state.weeklyGoal == 7)

		interactor.selectWeeklyGoal(5)
		#expect(interactor.state.weeklyGoal == 5)
	}

	@Test func completeWithDefaultNameAndHealthPrompt_persistsAndEmitsStrictTelemetry() async {
		let executor = makeExecutor()
		let analytics = SpyOnboardingAnalytics()
		let health = StubOnboardingHealthAuthorizer(response: .promptCompleted)
		let widgetHook = RecordingWidgetSnapshotHook()
		let display = SpyOnboardingDisplay()
		let presenter = CPYOnboardingPresenter(locale: Locale(identifier: "en"))
		presenter.viewController = display
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: executor,
			healthAuthorizer: health,
			analytics: analytics,
			widgetSnapshotHook: widgetHook,
			locale: Locale(identifier: "en"),
			calendar: fixedCalendar,
			now: { fixedDate },
			presenter: presenter
		)

		interactor.startOnboarding()
		interactor.updateMascotName("   ")
		interactor.continueFromCurrentStep()
		interactor.selectWeeklyGoal(4)
		interactor.continueFromCurrentStep()
		await interactor.connectHealthAndCompleteAsync()

		#expect(await health.requestCount == 1)
		let completed = analytics.completedEvents().first
		#expect(completed?.usedDefaultName == true)
		#expect(completed?.weeklyGoal == 4)
		#expect(completed?.healthStatus == "prompt_completed")
		#expect(display.displayedViewModels.last?.healthNoticeText?.contains("Sync Active") == false)
		#expect(display.completions.first?.mascotName == "Capy")

		var persistedProfileId: String?
		var persistedOnboardedMs: Int64?
		var persistedOnboardedIso: String?
		var persistedName: String?
		var persistedGoal: String?
		_ = executor.read { db in
			let profile = db.userProfileQueries.selectProfile().executeAsOneOrNull()
			persistedProfileId = profile?.id
			persistedOnboardedMs = profile?.onboarded_at_epoch_ms
			persistedOnboardedIso = profile?.onboarded_date_iso
			persistedName = db.userPreferenceKvQueries.selectPreference(key: CPYUserPreferenceKeys.shared.MASCOT_NAME)
				.executeAsOneOrNull()?.value_
			persistedGoal = db.userPreferenceKvQueries.selectPreference(key: CPYUserPreferenceKeys.shared.WEEKLY_GOAL)
				.executeAsOneOrNull()?.value_
			return nil
		}
		#expect(persistedProfileId == "DEFAULT_PROFILE")
		#expect(persistedOnboardedMs == fixedDate.cpy.epochMs)
		#expect(persistedOnboardedIso == "2025-01-01")
		#expect(persistedName == "Capy")
		#expect(persistedGoal == "4")

		#expect(widgetHook.snapshots.count == 1)
		#expect(widgetHook.snapshots.first?.isOnboarded == true)
		#expect(widgetHook.snapshots.first?.mascotName == "Capy")
		#expect(widgetHook.snapshots.first?.weeklyGoal == 4)
	}

	@Test func completeWithCustomNameAndHealthSkipped_persistsTrimmedNameAndEmitsSkipped() async {
		let executor = makeExecutor()
		let analytics = SpyOnboardingAnalytics()
		let health = StubOnboardingHealthAuthorizer(response: .promptCompleted)
		let widgetHook = RecordingWidgetSnapshotHook()
		let display = SpyOnboardingDisplay()
		let presenter = CPYOnboardingPresenter(locale: Locale(identifier: "en"))
		presenter.viewController = display
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: executor,
			healthAuthorizer: health,
			analytics: analytics,
			widgetSnapshotHook: widgetHook,
			locale: Locale(identifier: "en"),
			calendar: fixedCalendar,
			now: { fixedDate },
			presenter: presenter
		)

		interactor.startOnboarding()
		interactor.updateMascotName("  Biscoito  ")
		interactor.continueFromCurrentStep()
		interactor.selectWeeklyGoal(6)
		interactor.continueFromCurrentStep()
		await interactor.skipHealthAndCompleteAsync()

		#expect(await health.requestCount == 0)
		let completed = analytics.completedEvents().first
		#expect(completed?.usedDefaultName == false)
		#expect(completed?.weeklyGoal == 6)
		#expect(completed?.healthStatus == "skipped")

		var persistedName: String?
		_ = executor.read { db in
			persistedName = db.userPreferenceKvQueries.selectPreference(key: CPYUserPreferenceKeys.shared.MASCOT_NAME)
				.executeAsOneOrNull()?.value_
			return nil
		}
		#expect(persistedName == "Biscoito")
		#expect(widgetHook.snapshots.first?.mascotName == "Biscoito")
		#expect(display.completions.first?.healthStatus == .skipped)
	}

	@Test func healthDeniedOrUnavailable_stillEmitsPromptCompletedStatus() async {
		let executor = makeExecutor()
		let analytics = SpyOnboardingAnalytics()
		let health = StubOnboardingHealthAuthorizer(response: .unavailable)
		let display = SpyOnboardingDisplay()
		let presenter = CPYOnboardingPresenter(locale: Locale(identifier: "en"))
		presenter.viewController = display
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: executor,
			healthAuthorizer: health,
			analytics: analytics,
			locale: Locale(identifier: "en"),
			calendar: fixedCalendar,
			now: { fixedDate },
			presenter: presenter
		)

		interactor.startOnboarding()
		interactor.continueFromCurrentStep()
		interactor.continueFromCurrentStep()
		await interactor.connectHealthAndCompleteAsync()

		#expect(analytics.completedEvents().first?.healthStatus == "prompt_completed")
		#expect(display.displayedViewModels.last?.healthNoticeText != nil)
	}

	@Test func sceneFactory_wiresVipStackAndDeliversCompletionCallback() async {
		let executor = makeExecutor()
		var routedCompletion: CPYOnboardingCompletion?
		let controller = CPYOnboardingSceneFactory.makeViewController(
			databaseExecutor: executor,
			callbacks: CPYOnboardingRouterCallbacks { completion in
				routedCompletion = completion
			},
			locale: Locale(identifier: "en"),
			calendar: fixedCalendar,
			now: { fixedDate },
			autoStart: false
		)
		controller.loadViewIfNeeded()

		let interactor = controller.interactor as? CPYOnboardingInteractor
		interactor?.startOnboarding()
		interactor?.updateMascotName("Pipoca")
		interactor?.continueFromCurrentStep()
		interactor?.selectWeeklyGoal(2)
		interactor?.continueFromCurrentStep()
		await interactor?.skipHealthAndCompleteAsync()

		#expect(routedCompletion?.mascotName == "Pipoca")
		#expect(routedCompletion?.weeklyGoal == 2)
		#expect(routedCompletion?.healthStatus == .skipped)
	}
}
