import Foundation

/// Ordered steps in the 3-step onboarding flow.
public enum CPYOnboardingStep: Int, CaseIterable, Equatable, Sendable {
	/// Step 1: Companion mascot name selection.
	case mascotName = 1
	/// Step 2: Weekly workout goal selection (`1x–7x`).
	case weeklyGoal = 2
	/// Step 3: Optional Apple Health permission prompt.
	case healthPermission = 3

	/// One-based step number emitted in onboarding telemetry and progress indicators.
	public var stepNumber: Int { rawValue }

	/// Total number of steps in the onboarding flow.
	public static let totalSteps = allCases.count
}

/// Pure UI representation of the Health permission outcome recorded during onboarding.
public enum CPYOnboardingHealthStatus: String, Equatable, Sendable {
	/// The user tapped Connect Apple Health and the permission prompt flow completed.
	case promptCompleted = "prompt_completed"
	/// The user skipped Apple Health setup during onboarding.
	case skipped
}

/// Shared constants and clamping helpers for onboarding inputs.
public enum CPYOnboardingDefaults {
	/// Minimum selectable weekly workout goal.
	public static let minWeeklyGoal = 1
	/// Maximum selectable weekly workout goal.
	public static let maxWeeklyGoal = 7
	/// Supported inclusive range of weekly workout goals.
	public static let weeklyGoalRange = minWeeklyGoal...maxWeeklyGoal
	/// Gentle default weekly workout goal.
	public static let defaultWeeklyGoal = 3
	/// Clamps an arbitrary integer to the supported `1x–7x` weekly goal range.
	public static func clampedWeeklyGoal(_ value: Int) -> Int {
		min(max(value, minWeeklyGoal), maxWeeklyGoal)
	}
}

/// Pure UI notice shown on the Health permission step without claiming read access is active.
public enum CPYOnboardingHealthNotice: Equatable, Sendable {
	/// No status notice is shown.
	case none
	/// The iOS permission sheet completed; actual read access remains opaque.
	case promptCompleted
	/// Apple Health is unavailable on the current device.
	case unavailable
}

/// Unformatted pure UI state forwarded from the interactor to ``CPYOnboardingPresenter``.
public struct CPYOnboardingState: CPYModel, Equatable {
	/// Currently displayed onboarding step.
	public var currentStep: CPYOnboardingStep
	/// Raw user-entered mascot name text.
	public var mascotNameInput: String
	/// Friendly default mascot name used when the user leaves input blank.
	public var defaultMascotName: String
	/// Selected weekly workout goal clamped to `1...7`.
	public var weeklyGoal: Int
	/// Whether onboarding completion persistence or Health prompt is currently in flight.
	public var isSubmitting: Bool
	/// Optional neutral Health step notice displayed before routing out of onboarding.
	public var healthNotice: CPYOnboardingHealthNotice

	/// Creates an onboarding state snapshot.
	public init(
		currentStep: CPYOnboardingStep = .mascotName,
		mascotNameInput: String = "",
		defaultMascotName: String = "Capy",
		weeklyGoal: Int = CPYOnboardingDefaults.defaultWeeklyGoal,
		isSubmitting: Bool = false,
		healthNotice: CPYOnboardingHealthNotice = .none
	) {
		self.currentStep = currentStep
		self.mascotNameInput = mascotNameInput
		self.defaultMascotName = defaultMascotName
		self.weeklyGoal = CPYOnboardingDefaults.clampedWeeklyGoal(weeklyGoal)
		self.isSubmitting = isSubmitting
		self.healthNotice = healthNotice
	}

	/// Resolved non-empty mascot name and whether it fell back to ``defaultMascotName``.
	public var resolvedMascotName: (name: String, usedDefaultName: Bool) {
		let trimmed = mascotNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
		if trimmed.isEmpty {
			return (name: defaultMascotName, usedDefaultName: true)
		}
		return (name: trimmed, usedDefaultName: trimmed == defaultMascotName)
	}
}

/// Display model for a single weekly goal option pill (`1x` through `7x`).
public struct CPYOnboardingGoalOption: CPYModel, Equatable {
	/// Numeric weekly workout count (`1...7`).
	public let value: Int
	/// Localized short pill title (for example, `3x`).
	public let title: String
	/// Whether this option is currently selected.
	public let isSelected: Bool
	/// Localized VoiceOver label describing this weekly goal choice.
	public let accessibilityLabel: String

	/// Creates a weekly goal option display model.
	public init(value: Int, title: String, isSelected: Bool, accessibilityLabel: String) {
		self.value = value
		self.title = title
		self.isSelected = isSelected
		self.accessibilityLabel = accessibilityLabel
	}
}

/// Terminal summary delivered to the router when onboarding finishes.
public struct CPYOnboardingCompletion: CPYModel, Equatable {
	/// Final mascot name persisted in local preferences.
	public let mascotName: String
	/// Whether the user kept the default mascot name.
	public let usedDefaultName: Bool
	/// Persisted weekly workout goal (`1...7`).
	public let weeklyGoal: Int
	/// Strict Guideline 5.1.3 health telemetry status (`prompt_completed` or `skipped`).
	public let healthStatus: CPYOnboardingHealthStatus

	/// Creates a terminal onboarding completion payload.
	public init(
		mascotName: String,
		usedDefaultName: Bool,
		weeklyGoal: Int,
		healthStatus: CPYOnboardingHealthStatus
	) {
		self.mascotName = mascotName
		self.usedDefaultName = usedDefaultName
		self.weeklyGoal = CPYOnboardingDefaults.clampedWeeklyGoal(weeklyGoal)
		self.healthStatus = healthStatus
	}
}

/// Complete localized view model rendered by ``CPYOnboardingViewController``.
public struct CPYOnboardingViewModel: CPYModel, Equatable {
	/// Active onboarding step.
	public let currentStep: CPYOnboardingStep
	/// Localized progress indicator copy (for example, `Step 1 of 3`).
	public let stepIndicatorText: String
	/// Whether the back navigation control should be visible.
	public let showsBackButton: Bool
	/// Accessibility label for the back button.
	public let backAccessibilityLabel: String
	/// Whether controls should be temporarily disabled while submitting.
	public let isSubmitting: Bool
	/// Step 1 headline copy.
	public let nameTitle: String
	/// Step 1 supporting copy.
	public let nameSubtitle: String
	/// Step 1 current text field value.
	public let mascotNameInput: String
	/// Step 1 text field placeholder.
	public let namePlaceholder: String
	/// Step 1 helper note below the input field.
	public let nameHelperText: String
	/// Step 1 accessibility label for the text input.
	public let nameInputAccessibilityLabel: String
	/// Step 2 headline copy.
	public let goalTitle: String
	/// Step 2 anti-guilt supporting copy.
	public let goalSubtitle: String
	/// Weekly goal selector options for `1x–7x`.
	public let goalOptions: [CPYOnboardingGoalOption]
	/// Localized summary of the currently selected weekly goal.
	public let goalSelectedSummary: String
	/// Anti-guilt reassurance note below the weekly goal selector.
	public let goalReassuranceText: String
	/// Step 3 headline copy.
	public let healthTitle: String
	/// Step 3 supporting copy describing read-only Health import.
	public let healthSubtitle: String
	/// Step 3 privacy disclosure copy.
	public let healthPrivacyNote: String
	/// Optional neutral notice shown after Health prompt completion or when unavailable.
	public let healthNoticeText: String?
	/// Primary button label appropriate for the active step.
	public let primaryCtaTitle: String
	/// Secondary skip button label shown on Step 3.
	public let skipCtaTitle: String

	/// Creates a complete onboarding view model.
	public init(
		currentStep: CPYOnboardingStep,
		stepIndicatorText: String,
		showsBackButton: Bool,
		backAccessibilityLabel: String,
		isSubmitting: Bool,
		nameTitle: String,
		nameSubtitle: String,
		mascotNameInput: String,
		namePlaceholder: String,
		nameHelperText: String,
		nameInputAccessibilityLabel: String,
		goalTitle: String,
		goalSubtitle: String,
		goalOptions: [CPYOnboardingGoalOption],
		goalSelectedSummary: String,
		goalReassuranceText: String,
		healthTitle: String,
		healthSubtitle: String,
		healthPrivacyNote: String,
		healthNoticeText: String?,
		primaryCtaTitle: String,
		skipCtaTitle: String
	) {
		self.currentStep = currentStep
		self.stepIndicatorText = stepIndicatorText
		self.showsBackButton = showsBackButton
		self.backAccessibilityLabel = backAccessibilityLabel
		self.isSubmitting = isSubmitting
		self.nameTitle = nameTitle
		self.nameSubtitle = nameSubtitle
		self.mascotNameInput = mascotNameInput
		self.namePlaceholder = namePlaceholder
		self.nameHelperText = nameHelperText
		self.nameInputAccessibilityLabel = nameInputAccessibilityLabel
		self.goalTitle = goalTitle
		self.goalSubtitle = goalSubtitle
		self.goalOptions = goalOptions
		self.goalSelectedSummary = goalSelectedSummary
		self.goalReassuranceText = goalReassuranceText
		self.healthTitle = healthTitle
		self.healthSubtitle = healthSubtitle
		self.healthPrivacyNote = healthPrivacyNote
		self.healthNoticeText = healthNoticeText
		self.primaryCtaTitle = primaryCtaTitle
		self.skipCtaTitle = skipCtaTitle
	}
}

/// Business logic contract consumed by ``CPYOnboardingViewController``.
@MainActor
public protocol CPYOnboardingBusinessLogic: CPYBusinessLogic {
	/// Renders initial onboarding state and emits telemetry for Step 1.
	func startOnboarding()
	/// Updates the mascot name input text.
	func updateMascotName(_ name: String)
	/// Updates the selected weekly workout goal, clamped to `1...7`.
	func selectWeeklyGoal(_ goal: Int)
	/// Advances to the next step or starts the Health authorization prompt on Step 3.
	func continueFromCurrentStep()
	/// Returns to the previous onboarding step when available.
	func goBack()
	/// Skips Apple Health setup on Step 3 and completes onboarding.
	func skipHealthPermission()
}

/// Presentation contract transforming onboarding state into localized view models.
@MainActor
public protocol CPYOnboardingPresentationLogic: CPYPresentationLogic {
	/// Formats and delivers `state` to the display view controller.
	func present(state: CPYOnboardingState)
	/// Notifies the display view controller that onboarding finished.
	func presentCompleted(_ completion: CPYOnboardingCompletion)
}

/// Main-actor display contract implemented by ``CPYOnboardingViewController``.
@MainActor
public protocol CPYOnboardingDisplayLogic: CPYDisplayLogic {
	/// Renders `viewModel` on screen.
	func display(_ viewModel: CPYOnboardingViewModel)
	/// Routes onboarding completion to the host application.
	func displayCompleted(_ completion: CPYOnboardingCompletion)
}
