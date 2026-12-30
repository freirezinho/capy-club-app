import CapyClubShared
import CapyClubUI
import Foundation

/// Minimal Health authorization contract consumed by ``CPYOnboardingInteractor``.
public protocol CPYOnboardingHealthAuthorizing: Sendable {
	/// Requests read-only Health authorization and returns the honest platform state.
	func requestAuthorization() async -> CPYHealthAuthState
}

extension CPYHealthKitAdapter: CPYOnboardingHealthAuthorizing {}

/// Default no-op Health authorizer used when HealthKit is not configured.
public struct CPYNoOpOnboardingHealthAuthorizer: CPYOnboardingHealthAuthorizing {
	/// Creates a no-op Health authorizer returning `.unavailable`.
	public init() {}

	/// Returns `.unavailable` without presenting a system sheet.
	public func requestAuthorization() async -> CPYHealthAuthState {
		.unavailable
	}
}

/// VIP interactor coordinating the 3-step onboarding flow, SQLDelight persistence,
/// HealthKit authorization, widget snapshot publishing, and Guideline 5.1.3-safe analytics.
@MainActor
public final class CPYOnboardingInteractor: CPYInteractor<CPYOnboardingPresentationLogic>, CPYOnboardingBusinessLogic {
	private static let defaultProfileId = "DEFAULT_PROFILE"
	private static let initialStageNumber: Int64 = 1
	private static let initialNodeId = "1"
	private static let defaultWeekStartDay: Int64 = 1

	private let databaseExecutor: CPYSerialDatabaseExecutor
	private let healthAuthorizer: CPYOnboardingHealthAuthorizing
	private let analytics: CPYAnalyticsProvider
	private let widgetSnapshotBuilder: CPYBuildWidgetSnapshotUseCase
	private let widgetSnapshotHook: CPYWidgetSnapshotHook?
	private let onDidComplete: (@MainActor (CPYOnboardingCompletion) -> Void)?
	private let calendar: Calendar
	private let now: @Sendable () -> Date

	/// Latest pure UI onboarding state forwarded to the presenter.
	public private(set) var state: CPYOnboardingState

	private var viewedSteps: Set<CPYOnboardingStep> = []
	private var hasCompleted = false
	private var activeTask: Task<Void, Never>?

	/// Creates an onboarding interactor with injectable persistence, Health, analytics, widget hook, and clock.
	public init(
		databaseExecutor: CPYSerialDatabaseExecutor,
		healthAuthorizer: CPYOnboardingHealthAuthorizing = CPYNoOpOnboardingHealthAuthorizer(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		widgetSnapshotBuilder: CPYBuildWidgetSnapshotUseCase? = nil,
		widgetSnapshotHook: CPYWidgetSnapshotHook? = nil,
		defaultMascotName: String? = nil,
		locale: Locale? = nil,
		calendar: Calendar = .current,
		now: @escaping @Sendable () -> Date = { Date() },
		onDidComplete: (@MainActor (CPYOnboardingCompletion) -> Void)? = nil,
		presenter: CPYOnboardingPresentationLogic? = nil
	) {
		self.databaseExecutor = databaseExecutor
		self.healthAuthorizer = healthAuthorizer
		self.analytics = analytics
		self.widgetSnapshotBuilder = widgetSnapshotBuilder ?? CPYBuildWidgetSnapshotUseCase(
			executor: databaseExecutor,
			economyEngine: CPYDefaultEconomyAndPauseEngine(),
			cosmeticCatalog: CPYInMemoryCosmeticCatalog(items: []),
			defaultMascotName: defaultMascotName ?? CPYL10n.tr(CPYL10n.Key.onboardingDefaultMascotName, locale: locale),
			defaultWeeklyGoal: Int32(CPYOnboardingDefaults.defaultWeeklyGoal)
		)
		self.widgetSnapshotHook = widgetSnapshotHook
		self.onDidComplete = onDidComplete
		self.calendar = calendar
		self.now = now
		let resolvedDefaultName = defaultMascotName
			?? CPYL10n.tr(CPYL10n.Key.onboardingDefaultMascotName, locale: locale)
		self.state = CPYOnboardingState(defaultMascotName: resolvedDefaultName)
		super.init(presenter: presenter)
	}

	/// Presents the initial onboarding step and tracks `onboarding_step_viewed(1)`.
	public func startOnboarding() {
		trackStepViewed(state.currentStep)
		presenter?.present(state: state)
	}

	/// Updates the raw mascot name input entered on Step 1.
	public func updateMascotName(_ name: String) {
		guard !state.isSubmitting else { return }
		state.mascotNameInput = name
		presenter?.present(state: state)
	}

	/// Updates the selected weekly workout goal, clamped to `1...7`.
	public func selectWeeklyGoal(_ goal: Int) {
		guard !state.isSubmitting else { return }
		state.weeklyGoal = CPYOnboardingDefaults.clampedWeeklyGoal(goal)
		presenter?.present(state: state)
	}

	/// Advances from Step 1 to Step 2, Step 2 to Step 3, or requests Health authorization on Step 3.
	public func continueFromCurrentStep() {
		guard !state.isSubmitting, !hasCompleted else { return }
		switch state.currentStep {
		case .mascotName:
			moveToStep(.weeklyGoal)
		case .weeklyGoal:
			moveToStep(.healthPermission)
		case .healthPermission:
			activeTask?.cancel()
			activeTask = Task { [weak self] in
				await self?.connectHealthAndCompleteAsync()
			}
		}
	}

	/// Steps back to the previous onboarding screen when not on Step 1.
	public func goBack() {
		guard !state.isSubmitting, !hasCompleted else { return }
		switch state.currentStep {
		case .mascotName:
			return
		case .weeklyGoal:
			moveToStep(.mascotName)
		case .healthPermission:
			moveToStep(.weeklyGoal)
		}
	}

	/// Skips Apple Health setup on Step 3 and completes onboarding asynchronously.
	public func skipHealthPermission() {
		guard !state.isSubmitting, !hasCompleted else { return }
		activeTask?.cancel()
		activeTask = Task { [weak self] in
			await self?.skipHealthAndCompleteAsync()
		}
	}

	/// Requests Health authorization, persists onboarding state, publishes a widget snapshot, and emits analytics.
	public func connectHealthAndCompleteAsync() async {
		guard !state.isSubmitting, !hasCompleted else { return }
		state.isSubmitting = true
		presenter?.present(state: state)

		let authState = await healthAuthorizer.requestAuthorization()
		state.healthNotice = authState == .unavailable ? .unavailable : .promptCompleted
		completeOnboarding(healthStatus: .promptCompleted)
	}

	/// Skips Health authorization, persists onboarding state, publishes a widget snapshot, and emits analytics.
	public func skipHealthAndCompleteAsync() async {
		guard !state.isSubmitting, !hasCompleted else { return }
		state.isSubmitting = true
		state.healthNotice = .none
		presenter?.present(state: state)

		completeOnboarding(healthStatus: .skipped)
	}

	private func moveToStep(_ step: CPYOnboardingStep) {
		state.currentStep = step
		trackStepViewed(step)
		presenter?.present(state: state)
	}

	private func trackStepViewed(_ step: CPYOnboardingStep) {
		guard !viewedSteps.contains(step) else { return }
		viewedSteps.insert(step)
		analytics.track(event: CPYAnalyticsEventOnboardingStepViewed(stepNumber: Int32(step.stepNumber)))
	}

	private func completeOnboarding(healthStatus: CPYOnboardingHealthStatus) {
		let resolvedName = state.resolvedMascotName
		let weeklyGoal = CPYOnboardingDefaults.clampedWeeklyGoal(state.weeklyGoal)
		let currentDate = now()
		let nowEpochMs = currentDate.cpy.epochMs
		let dateIso = formatDateIso(currentDate)
		let tzOffsetMinutes = Int32(calendar.timeZone.secondsFromGMT(for: currentDate) / 60)

		persistProfileAndPreferences(
			mascotName: resolvedName.name,
			weeklyGoal: weeklyGoal,
			nowEpochMs: nowEpochMs,
			dateIso: dateIso
		)

		let snapshot = widgetSnapshotBuilder.execute(
			request: CPYBuildWidgetSnapshotRequest(
				tier: .free,
				nowEpochMs: nowEpochMs,
				tzOffsetMinutes: tzOffsetMinutes
			)
		)
		widgetSnapshotHook?.onSnapshotUpdated(snapshot: snapshot)

		analytics.track(
			event: CPYAnalyticsEventOnboardingCompleted(
				usedDefaultName: resolvedName.usedDefaultName,
				weeklyGoal: Int32(weeklyGoal),
				healthStatus: healthStatus.rawValue
			)
		)

		hasCompleted = true
		state.isSubmitting = false
		let completion = CPYOnboardingCompletion(
			mascotName: resolvedName.name,
			usedDefaultName: resolvedName.usedDefaultName,
			weeklyGoal: weeklyGoal,
			healthStatus: healthStatus
		)
		presenter?.present(state: state)
		onDidComplete?(completion)
		presenter?.presentCompleted(completion)
	}

	private func persistProfileAndPreferences(
		mascotName: String,
		weeklyGoal: Int,
		nowEpochMs: Int64,
		dateIso: String
	) {
		databaseExecutor.transaction { db in
			db.userProfileQueries.upsertProfile(
				id: Self.defaultProfileId,
				onboarded_at_epoch_ms: nowEpochMs,
				onboarded_date_iso: dateIso,
				week_start_day: Self.defaultWeekStartDay,
				pending_week_start_day: nil,
				unlocked_stage_number: Self.initialStageNumber,
				unlocked_node_id: Self.initialNodeId,
				active_path: nil,
				stage3_banner_deferred: 0,
				guard_36_plus_shown: 0,
				return_bonus_remaining: 0,
				pro_card_dismissed_at_epoch_ms: nil,
				pro_expired_banner_pending: 0,
				last_path_switch_epoch_ms: nil,
				courtesy_switch_expires_epoch_ms: nil,
				updated_at: nowEpochMs
			)
			db.userPreferenceKvQueries.upsertPreference(
				key: CPYUserPreferenceKeys.shared.MASCOT_NAME,
				value_: mascotName,
				updated_at: nowEpochMs
			)
			db.userPreferenceKvQueries.upsertPreference(
				key: CPYUserPreferenceKeys.shared.WEEKLY_GOAL,
				value_: String(weeklyGoal),
				updated_at: nowEpochMs
			)
			return nil
		}
	}

	private func formatDateIso(_ date: Date) -> String {
		let formatter = DateFormatter()
		formatter.calendar = calendar
		formatter.timeZone = calendar.timeZone
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.dateFormat = "yyyy-MM-dd"
		return formatter.string(from: date)
	}
}
