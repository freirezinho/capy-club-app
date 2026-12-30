import Foundation

/// VIP presenter formatting localized onboarding copy, weekly goal pills, and neutral Health status notices.
@MainActor
public final class CPYOnboardingPresenter: CPYPresenter<CPYOnboardingDisplayLogic>, CPYOnboardingPresentationLogic {
	/// Optional locale override used for deterministic localization in snapshots and tests.
	public let locale: Locale?

	/// Creates an onboarding presenter with an optional explicit `locale`.
	public init(locale: Locale? = nil) {
		self.locale = locale
		super.init()
	}

	/// Formats `state` into a localized ``CPYOnboardingViewModel`` and forwards it to the view controller.
	public func present(state: CPYOnboardingState) {
		viewController?.display(makeViewModel(from: state))
	}

	/// Forwards terminal onboarding completion to the view controller.
	public func presentCompleted(_ completion: CPYOnboardingCompletion) {
		viewController?.displayCompleted(completion)
	}

	/// Pure formatting helper converting `state` into a ``CPYOnboardingViewModel``.
	public func makeViewModel(from state: CPYOnboardingState) -> CPYOnboardingViewModel {
		let goalOptions = CPYOnboardingDefaults.weeklyGoalRange.map { value in
			let optionTitle = tr(CPYL10n.Key.onboardingGoalOptionFormat, value)
			let summary = tr(CPYL10n.Key.onboardingGoalSelectedSummaryFormat, value)
			return CPYOnboardingGoalOption(
				value: value,
				title: optionTitle,
				isSelected: value == state.weeklyGoal,
				accessibilityLabel: summary
			)
		}

		let primaryCtaTitle: String
		if state.isSubmitting {
			primaryCtaTitle = tr(CPYL10n.Key.onboardingCtaFinishing)
		} else if state.currentStep == .healthPermission {
			primaryCtaTitle = tr(CPYL10n.Key.onboardingHealthConnectCta)
		} else {
			primaryCtaTitle = tr(CPYL10n.Key.onboardingCtaContinue)
		}

		return CPYOnboardingViewModel(
			currentStep: state.currentStep,
			stepIndicatorText: tr(
				CPYL10n.Key.onboardingStepIndicatorFormat,
				state.currentStep.stepNumber,
				CPYOnboardingStep.totalSteps
			),
			showsBackButton: state.currentStep != .mascotName,
			backAccessibilityLabel: tr(CPYL10n.Key.onboardingBackAccessibility),
			isSubmitting: state.isSubmitting,
			nameTitle: tr(CPYL10n.Key.onboardingNameTitle),
			nameSubtitle: tr(CPYL10n.Key.onboardingNameSubtitle),
			mascotNameInput: state.mascotNameInput,
			namePlaceholder: tr(CPYL10n.Key.onboardingNamePlaceholder),
			nameHelperText: tr(CPYL10n.Key.onboardingNameHelper),
			nameInputAccessibilityLabel: tr(CPYL10n.Key.onboardingNameInputAccessibility),
			goalTitle: tr(CPYL10n.Key.onboardingGoalTitle),
			goalSubtitle: tr(CPYL10n.Key.onboardingGoalSubtitle),
			goalOptions: goalOptions,
			goalSelectedSummary: tr(CPYL10n.Key.onboardingGoalSelectedSummaryFormat, state.weeklyGoal),
			goalReassuranceText: tr(CPYL10n.Key.onboardingGoalReassurance),
			healthTitle: tr(CPYL10n.Key.onboardingHealthTitle),
			healthSubtitle: tr(CPYL10n.Key.onboardingHealthSubtitle),
			healthPrivacyNote: tr(CPYL10n.Key.onboardingHealthPrivacyNote),
			healthNoticeText: healthNoticeText(for: state.healthNotice),
			primaryCtaTitle: primaryCtaTitle,
			skipCtaTitle: tr(CPYL10n.Key.onboardingHealthSkipCta)
		)
	}

	private func healthNoticeText(for notice: CPYOnboardingHealthNotice) -> String? {
		switch notice {
		case .none:
			return nil
		case .promptCompleted:
			return tr(CPYL10n.Key.onboardingHealthStatusPromptCompleted)
		case .unavailable:
			return tr(CPYL10n.Key.onboardingHealthStatusUnavailable)
		}
	}

	private func tr(_ key: String) -> String {
		CPYL10n.tr(key, locale: locale)
	}

	private func tr(_ key: String, _ args: CVarArg...) -> String {
		String(format: CPYL10n.tr(key, locale: locale), locale: locale ?? .current, arguments: args)
	}
}
