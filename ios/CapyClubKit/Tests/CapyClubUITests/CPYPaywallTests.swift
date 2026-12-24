@testable import CapyClubUI
import Foundation
import Testing
import UIKit

@Suite("Paywall Pricing and Localization")
struct CPYPaywallPricingAndL10nTests {
	@Test func annualSavingsPercent_computesPositiveRoundedDiscount() {
		let monthly = Decimal(string: "4.99") ?? 0
		let annual = Decimal(string: "29.99") ?? 0

		let percent = CPYPaywallPricing.annualSavingsPercent(monthlyPrice: monthly, annualPrice: annual)

		#expect(percent == 50)
	}

	@Test func annualSavingsPercent_returnsNilWhenZeroOrNegativeSavings() {
		let monthly = Decimal(5)

		let zeroSavings = CPYPaywallPricing.annualSavingsPercent(monthlyPrice: monthly, annualPrice: Decimal(60))
		let negativeSavings = CPYPaywallPricing.annualSavingsPercent(monthlyPrice: monthly, annualPrice: Decimal(72))

		#expect(zeroSavings == nil)
		#expect(negativeSavings == nil)
	}

	@Test func annualSavingsPercent_returnsNilForNonPositivePrices() {
		let zeroMonthly = CPYPaywallPricing.annualSavingsPercent(monthlyPrice: 0, annualPrice: Decimal(29.99))
		let zeroAnnual = CPYPaywallPricing.annualSavingsPercent(monthlyPrice: Decimal(4.99), annualPrice: 0)
		let negativeMonthly = CPYPaywallPricing.annualSavingsPercent(monthlyPrice: Decimal(-4), annualPrice: Decimal(29))

		#expect(zeroMonthly == nil)
		#expect(zeroAnnual == nil)
		#expect(negativeMonthly == nil)
	}

	@Test func paywallKeys_resolveInEnglishAndBrazilianPortuguese() {
		let keys = [
			CPYL10n.Key.paywallBadgeProPass,
			CPYL10n.Key.paywallHeaderTitle,
			CPYL10n.Key.paywallHeaderSubtitle,
			CPYL10n.Key.paywallCloseAccessibility,
			CPYL10n.Key.paywallPlanAnnualTitle,
			CPYL10n.Key.paywallPlanMonthlyTitle,
			CPYL10n.Key.paywallPlanLifetimeTitle,
			CPYL10n.Key.paywallTrialReminderTitle,
			CPYL10n.Key.paywallActionRestore,
			CPYL10n.Key.paywallActionTerms,
			CPYL10n.Key.paywallActionPrivacy,
			CPYL10n.Key.paywallBannerPendingApproval,
			CPYL10n.Key.paywallBannerRestoreSuccess,
			CPYL10n.Key.paywallBannerRestoreEmpty,
			CPYL10n.Key.paywallLegalSubscriptionTerms,
			CPYL10n.Key.paywallLegalLifetimeAndStorage
		]

		for key in keys {
			let english = CPYL10n.tr(key, locale: Locale(identifier: "en"))
			let portuguese = CPYL10n.tr(key, locale: Locale(identifier: "pt-BR"))
			#expect(english != key)
			#expect(portuguese != key)
			#expect(english != portuguese)
		}
	}
}

@MainActor
@Suite("Paywall VIP Interactor and Presenter")
struct CPYPaywallVIPTests {
	@Test func skeletonState_keepsCloseEnabledAndTracksSkeletonDismissal() {
		let provider = FakePaywallSubscriptionProvider()
		let analytics = SpyPaywallAnalytics()
		var currentDate = PaywallFixtures.baseDate
		var didDismiss = false
		let controller = CPYPaywallRouter.build(
			context: PaywallFixtures.context,
			subscriptionProvider: provider,
			analytics: analytics,
			callbacks: CPYPaywallRouterCallbacks(onDismiss: { didDismiss = true }),
			locale: Locale(identifier: "en"),
			now: { currentDate },
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadPaywall()
		currentDate = PaywallFixtures.baseDate.addingTimeInterval(4)

		let isCloseEnabledDuringLoad = controller.closeButton.isEnabled
		let loadStateBeforeDismiss = controller.currentViewModel?.loadState
		simulateTap(on: controller.closeButton)

		#expect(loadStateBeforeDismiss == .loading)
		#expect(isCloseEnabledDuringLoad)
		#expect(didDismiss)
		#expect(analytics.events == [.paywallDismissed(duringSkeletonLoad: true, timeOnPaywallSec: 4)])
	}

	@Test func loadFullCatalog_emitsPaywallViewedWithSavingsAndTrialCopy() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)

		await interactor(of: controller)?.loadPaywallAsync()

		let model = controller.currentViewModel
		#expect(model?.loadState == .loaded)
		#expect(model?.offerings.map(\.planType) == [.annual, .monthly, .lifetime])
		#expect(model?.offerings.first?.savingsBadgeText == "50% off")
		#expect(model?.offerings.first?.trialBadgeText == "7-day free trial")
		#expect(model?.showsTrialReminderToggle == true)
		#expect(model?.primaryCtaTitle == "Start 7-day free trial")
		#expect(model?.trialDisclosureText?.contains("$29.99") == true)
		#expect(
			analytics.events == [
				.paywallViewed(
					triggerSource: "storefront",
					sourceTab: "head",
					sourceItemId: "crown_gold",
					isTrialEligible: true,
					partialSkuLoad: false
				)
			]
		)
	}

	@Test func partialSkuLoad_setsPartialFlagAndHidesMissingSavingsBadge() async {
		let provider = FakePaywallSubscriptionProvider()
		let annualOnly = [PaywallFixtures.fullOfferings[1]]
		await provider.setOfferings(.success(annualOnly))
		await provider.setIntroEligibility([PaywallFixtures.annualId: false])
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)

		await interactor(of: controller)?.loadPaywallAsync()

		let model = controller.currentViewModel
		#expect(model?.offerings.count == 1)
		#expect(model?.offerings.first?.savingsBadgeText == nil)
		#expect(model?.offerings.first?.trialBadgeText == nil)
		#expect(model?.showsTrialReminderToggle == false)
		#expect(model?.trialDisclosureText == nil)
		#expect(model?.primaryCtaTitle == "Continue")
		#expect(
			analytics.events == [
				.paywallViewed(
					triggerSource: "storefront",
					sourceTab: "head",
					sourceItemId: "crown_gold",
					isTrialEligible: false,
					partialSkuLoad: true
				)
			]
		)
	}

	@Test func selectingLifetime_hidesTrialReminderAndUpdatesCta() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let controller = makeController(provider: provider)
		await interactor(of: controller)?.loadPaywallAsync()

		controller.interactor?.selectPlan(productId: PaywallFixtures.lifetimeId)

		#expect(controller.currentViewModel?.showsTrialReminderToggle == false)
		#expect(controller.currentViewModel?.trialDisclosureText == nil)
		#expect(controller.currentViewModel?.primaryCtaTitle == "Unlock Lifetime")
	}

	@Test func purchaseAnnualTrialWithOptIn_schedulesTwoDayReminderAndUnlocksPro() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let entitlement = CPYEntitlementState.pro(plan: .annual, expirationDate: nil)
		await provider.setPurchaseOutcome(.success(entitlement))
		let scheduler = SpyPaywallNotificationScheduler()
		await scheduler.setPermissionStatus(.notDetermined)
		let analytics = SpyPaywallAnalytics()
		var unlocked: CPYEntitlementState?
		let controller = makeController(
			provider: provider,
			scheduler: scheduler,
			analytics: analytics,
			callbacks: CPYPaywallRouterCallbacks(onDidUnlockPro: { unlocked = $0 })
		)
		await interactor(of: controller)?.loadPaywallAsync()
		controller.interactor?.setTrialReminderOptedIn(true)

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let expectedTrialEnd = PaywallFixtures.baseDate.addingTimeInterval(7 * CPYNotificationScheduler.secondsPerDay)
		let scheduledCalls = await scheduler.scheduledCalls
		let permissionRequests = await scheduler.requestPermissionCount
		#expect(unlocked == entitlement)
		#expect(permissionRequests == 1)
		#expect(scheduledCalls.count == 1)
		#expect(scheduledCalls.first?.optedIn == true)
		#expect(scheduledCalls.first?.trialEndsAt == expectedTrialEnd)
		#expect(
			analytics.events.last == .purchaseOutcome(
				outcome: "success",
				plan: "annual",
				regionTier: "tier_1",
				trialReminderOptedIn: true
			)
		)
	}

	@Test func purchaseAnnualOptedOut_doesNotScheduleTrialReminder() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		await provider.setPurchaseOutcome(.success(.pro(plan: .annual, expirationDate: nil)))
		let scheduler = SpyPaywallNotificationScheduler()
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, scheduler: scheduler, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let scheduledCalls = await scheduler.scheduledCalls
		#expect(scheduledCalls.isEmpty)
		#expect(
			analytics.events.last == .purchaseOutcome(
				outcome: "success",
				plan: "annual",
				regionTier: "tier_1",
				trialReminderOptedIn: false
			)
		)
	}

	@Test func purchaseLifetimeWithToggleOn_doesNotScheduleTrialReminder() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		await provider.setPurchaseOutcome(.success(.pro(plan: .lifetime, expirationDate: nil)))
		let scheduler = SpyPaywallNotificationScheduler()
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, scheduler: scheduler, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()
		controller.interactor?.setTrialReminderOptedIn(true)
		controller.interactor?.selectPlan(productId: PaywallFixtures.lifetimeId)

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let scheduledCalls = await scheduler.scheduledCalls
		#expect(scheduledCalls.isEmpty)
		#expect(
			analytics.events.last == .purchaseOutcome(
				outcome: "success",
				plan: "lifetime",
				regionTier: "tier_1",
				trialReminderOptedIn: false
			)
		)
	}

	@Test func purchaseCancelled_staysSilentWithoutErrorBanner() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		await provider.setPurchaseOutcome(.cancelled)
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		#expect(controller.currentViewModel?.statusBanner == CPYPaywallStatusBanner.none)
		#expect(controller.currentViewModel?.statusBannerMessage == nil)
		#expect(controller.bannerView.isHidden)
		#expect(
			analytics.events.last == .purchaseOutcome(
				outcome: "cancelled",
				plan: "annual",
				regionTier: "tier_1",
				trialReminderOptedIn: false
			)
		)
	}

	@Test func purchasePendingApproval_surfacesAskToBuyBanner() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await provider.setPurchaseOutcome(.pendingApproval)
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		#expect(controller.currentViewModel?.statusBanner == .pendingApproval)
		#expect(controller.currentViewModel?.statusBannerMessage?.contains("Ask to Buy") == true)
		#expect(!controller.bannerView.isHidden)
		#expect(
			analytics.events.last == .purchaseOutcome(
				outcome: "pending_approval",
				plan: "annual",
				regionTier: "tier_1",
				trialReminderOptedIn: false
			)
		)
	}

	@Test func restorePurchases_handlesSuccessEmptyAndFailureWithExplicitFeedback() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		let analytics = SpyPaywallAnalytics()
		var unlocked: CPYEntitlementState?
		let controller = makeController(
			provider: provider,
			analytics: analytics,
			callbacks: CPYPaywallRouterCallbacks(onDidUnlockPro: { unlocked = $0 })
		)
		await interactor(of: controller)?.loadPaywallAsync()

		await provider.setRestoreResult(.success(.free))
		await interactor(of: controller)?.restorePurchasesAsync()
		let emptyBanner = controller.currentViewModel?.statusBanner

		await provider.setRestoreResult(.failure("Network offline"))
		await interactor(of: controller)?.restorePurchasesAsync()
		let failureBanner = controller.currentViewModel?.statusBanner

		await provider.setRestoreResult(.success(.pro(plan: .lifetime, expirationDate: nil)))
		await interactor(of: controller)?.restorePurchasesAsync()
		let successBanner = controller.currentViewModel?.statusBanner

		#expect(emptyBanner == .restoreEmpty)
		#expect(failureBanner == .error("Network offline"))
		#expect(successBanner == .restoreSuccess)
		#expect(unlocked == .pro(plan: .lifetime, expirationDate: nil))
		#expect(
			analytics.events.suffix(3) == [
				.restorePurchasesAttempted(result: "no_active_entitlement"),
				.restorePurchasesAttempted(result: "failure"),
				.restorePurchasesAttempted(result: "success")
			]
		)
	}

	@Test func offeringsFailure_showsErrorStateAndAllowsRetry() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(.failure("Store unavailable"))
		let controller = makeController(provider: provider)

		await interactor(of: controller)?.loadPaywallAsync()
		let failedState = controller.currentViewModel?.loadState
		await provider.setOfferings(.success(PaywallFixtures.fullOfferings))
		await interactor(of: controller)?.loadPaywallAsync()

		#expect(failedState == .error)
		#expect(controller.currentViewModel?.loadState == .loaded)
		#expect(controller.closeButton.isEnabled)
	}

	@Test func legalLinkTaps_forwardToRouterCallbacks() {
		let provider = FakePaywallSubscriptionProvider()
		var openedTerms = false
		var openedPrivacy = false
		let controller = makeController(
			provider: provider,
			callbacks: CPYPaywallRouterCallbacks(
				onOpenTerms: { openedTerms = true },
				onOpenPrivacy: { openedPrivacy = true }
			)
		)

		simulateTap(on: controller.termsButton)
		simulateTap(on: controller.privacyButton)

		#expect(openedTerms)
		#expect(openedPrivacy)
	}

	private func makeController(
		provider: FakePaywallSubscriptionProvider,
		scheduler: SpyPaywallNotificationScheduler = SpyPaywallNotificationScheduler(),
		analytics: SpyPaywallAnalytics? = nil,
		callbacks: CPYPaywallRouterCallbacks = CPYPaywallRouterCallbacks(),
		locale: Locale = Locale(identifier: "en")
	) -> CPYPaywallViewController {
		let controller = CPYPaywallRouter.build(
			context: PaywallFixtures.context,
			subscriptionProvider: provider,
			notificationScheduler: scheduler,
			analytics: analytics ?? SpyPaywallAnalytics(),
			callbacks: callbacks,
			locale: locale,
			now: { PaywallFixtures.baseDate },
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		return controller
	}

	private func interactor(of controller: CPYPaywallViewController) -> CPYPaywallInteractor? {
		controller.interactor as? CPYPaywallInteractor
	}
}
