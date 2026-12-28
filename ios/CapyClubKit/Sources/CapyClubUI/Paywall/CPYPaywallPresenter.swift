import Foundation

/// VIP presenter formatting localized paywall copy, dynamic savings, and legal disclosures.
@MainActor
public final class CPYPaywallPresenter: CPYPresenter<CPYPaywallDisplayLogic>, CPYPaywallPresentationLogic {
	/// Optional locale override used for deterministic localization in snapshots and tests.
	public let locale: Locale?

	/// Creates a paywall presenter with an optional explicit `locale`.
	public init(locale: Locale? = nil) {
		self.locale = locale
		super.init()
	}

	/// Formats `state` into a localized ``CPYPaywallViewModel`` and forwards it to the view controller.
	public func present(state: CPYPaywallState) {
		viewController?.display(makeViewModel(from: state))
	}

	/// Forwards paywall dismissal to the view controller.
	public func presentDismiss() {
		viewController?.displayDismiss()
	}

	/// Forwards Pro unlock completion to the view controller.
	public func presentProUnlocked(_ planKind: CPYPaywallPlanKind) {
		viewController?.displayProUnlocked(planKind)
	}

	/// Pure formatting helper converting `state` into a ``CPYPaywallViewModel``.
	public func makeViewModel(from state: CPYPaywallState) -> CPYPaywallViewModel {
		let savingsPercent = computeAnnualSavingsPercent(from: state.offerings)
		let selectedOffering = resolveSelectedOffering(from: state)
		let offeringModels = state.offerings.map { offering in
			makeOfferingDisplayModel(
				offering: offering,
				isSelected: offering.productId == selectedOffering?.productId,
				isTrialEligible: state.isTrialEligible,
				annualSavingsPercent: savingsPercent
			)
		}

		let showsTrialToggle = state.loadState == .loaded
			&& isOfferingEligibleForTrial(selectedOffering, isTrialEligible: state.isTrialEligible)

		return CPYPaywallViewModel(
			loadState: state.loadState,
			badgeText: tr(CPYL10n.Key.paywallBadgeProPass),
			title: tr(CPYL10n.Key.paywallHeaderTitle),
			subtitle: tr(CPYL10n.Key.paywallHeaderSubtitle),
			closeAccessibilityLabel: tr(CPYL10n.Key.paywallCloseAccessibility),
			isCloseEnabled: true,
			offerings: offeringModels,
			showsTrialReminderToggle: showsTrialToggle,
			isTrialReminderEnabled: state.isTrialReminderOptedIn,
			trialReminderTitle: tr(CPYL10n.Key.paywallTrialReminderTitle),
			trialReminderSubtitle: tr(CPYL10n.Key.paywallTrialReminderSubtitle),
			primaryCtaTitle: primaryCtaTitle(for: state, selectedOffering: selectedOffering),
			isPrimaryCtaEnabled: state.loadState == .loaded && !state.isPurchasing && !state.isRestoring
				&& selectedOffering != nil,
			isPurchasing: state.isPurchasing,
			statusBanner: state.statusBanner,
			statusBannerMessage: statusBannerMessage(for: state.statusBanner),
			restoreTitle: tr(CPYL10n.Key.paywallActionRestore),
			isRestoreEnabled: !state.isPurchasing && !state.isRestoring,
			termsTitle: tr(CPYL10n.Key.paywallActionTerms),
			privacyTitle: tr(CPYL10n.Key.paywallActionPrivacy),
			errorMessage: state.loadState == .error ? tr(CPYL10n.Key.paywallErrorOfferingsUnavailable) : nil,
			retryTitle: tr(CPYL10n.Key.paywallCtaRetry),
			trialDisclosureText: trialDisclosureText(for: state, selectedOffering: selectedOffering),
			subscriptionTermsText: tr(CPYL10n.Key.paywallLegalSubscriptionTerms),
			lifetimeAndStorageNoticeText: tr(CPYL10n.Key.paywallLegalLifetimeAndStorage)
		)
	}

	private func makeOfferingDisplayModel(
		offering: CPYPaywallPlanInput,
		isSelected: Bool,
		isTrialEligible: Bool,
		annualSavingsPercent: Int?
	) -> CPYPaywallOfferingDisplayModel {
		let title: String
		let period: String
		switch offering.planKind {
		case .annual:
			title = tr(CPYL10n.Key.paywallPlanAnnualTitle)
			period = tr(CPYL10n.Key.paywallPlanAnnualPeriod)
		case .monthly:
			title = tr(CPYL10n.Key.paywallPlanMonthlyTitle)
			period = tr(CPYL10n.Key.paywallPlanMonthlyPeriod)
		case .lifetime:
			title = tr(CPYL10n.Key.paywallPlanLifetimeTitle)
			period = tr(CPYL10n.Key.paywallPlanLifetimePeriod)
		}

		let savingsBadge: String?
		if offering.planKind == .annual, let percent = annualSavingsPercent, percent > 0 {
			savingsBadge = tr(CPYL10n.Key.paywallBadgeSavingsFormat, percent)
		} else {
			savingsBadge = nil
		}

		let trialBadge: String?
		if offering.planKind == .annual, isTrialEligible, let days = offering.introOfferDays, days > 0 {
			trialBadge = tr(CPYL10n.Key.paywallBadgeFreeTrialFormat, days)
		} else {
			trialBadge = nil
		}

		return CPYPaywallOfferingDisplayModel(
			productId: offering.productId,
			planKind: offering.planKind,
			title: title,
			priceText: offering.formattedPrice,
			periodText: period,
			savingsBadgeText: savingsBadge,
			trialBadgeText: trialBadge,
			isSelected: isSelected
		)
	}

	private func computeAnnualSavingsPercent(from offerings: [CPYPaywallPlanInput]) -> Int? {
		guard let monthly = offerings.first(where: { $0.planKind == .monthly }),
			let annual = offerings.first(where: { $0.planKind == .annual }) else {
			return nil
		}
		return CPYPaywallPricing.annualSavingsPercent(
			monthlyPrice: monthly.priceDecimal,
			annualPrice: annual.priceDecimal
		)
	}

	private func resolveSelectedOffering(from state: CPYPaywallState) -> CPYPaywallPlanInput? {
		guard let selectedId = state.selectedProductId else { return state.offerings.first }
		return state.offerings.first { $0.productId == selectedId } ?? state.offerings.first
	}

	private func isOfferingEligibleForTrial(
		_ offering: CPYPaywallPlanInput?,
		isTrialEligible: Bool
	) -> Bool {
		guard let offering, offering.planKind == .annual, isTrialEligible, let days = offering.introOfferDays else {
			return false
		}
		return days > 0
	}

	private func primaryCtaTitle(
		for state: CPYPaywallState,
		selectedOffering: CPYPaywallPlanInput?
	) -> String {
		if state.isPurchasing {
			return tr(CPYL10n.Key.paywallCtaProcessing)
		}
		if let offering = selectedOffering,
			isOfferingEligibleForTrial(offering, isTrialEligible: state.isTrialEligible),
			let days = offering.introOfferDays {
			return tr(CPYL10n.Key.paywallCtaStartTrialFormat, days)
		}
		if selectedOffering?.planKind == .lifetime {
			return tr(CPYL10n.Key.paywallCtaUnlockLifetime)
		}
		return tr(CPYL10n.Key.paywallCtaContinue)
	}

	private func trialDisclosureText(
		for state: CPYPaywallState,
		selectedOffering: CPYPaywallPlanInput?
	) -> String? {
		guard state.loadState == .loaded,
			let offering = selectedOffering,
			isOfferingEligibleForTrial(offering, isTrialEligible: state.isTrialEligible),
			let days = offering.introOfferDays else {
			return nil
		}
		return tr(CPYL10n.Key.paywallLegalTrialDisclosureFormat, days, offering.formattedPrice)
	}

	private func statusBannerMessage(for banner: CPYPaywallStatusBanner) -> String? {
		switch banner {
		case .none:
			return nil
		case .pendingApproval:
			return tr(CPYL10n.Key.paywallBannerPendingApproval)
		case .restoreSuccess:
			return tr(CPYL10n.Key.paywallBannerRestoreSuccess)
		case .restoreEmpty:
			return tr(CPYL10n.Key.paywallBannerRestoreEmpty)
		case let .error(detail):
			let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
			return trimmed.isEmpty ? tr(CPYL10n.Key.paywallBannerPurchaseError) : trimmed
		}
	}

	private func tr(_ key: String) -> String {
		CPYL10n.tr(key, locale: locale)
	}

	private func tr(_ key: String, _ args: CVarArg...) -> String {
		String(format: CPYL10n.tr(key, locale: locale), locale: locale ?? .current, arguments: args)
	}
}
