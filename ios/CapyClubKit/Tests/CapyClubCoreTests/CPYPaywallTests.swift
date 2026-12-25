import CapyClubCore
import CapyClubShared
@testable import CapyClubUI
import Foundation
import Testing
import UIKit
import UserNotifications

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
		let controller = CPYPaywallSceneFactory.makeViewController(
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
		let expected = CPYAnalyticsEventPaywallDismissed(duringSkeletonLoad: true, timeOnPaywallSec: 4)
		#expect(analytics.events.count == 1)
		#expect(isEqualEvent(analytics.events.first, expected))
	}

	@Test func loadFullCatalog_emitsPaywallViewedWithSavingsAndTrialCopy() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)

		await interactor(of: controller)?.loadPaywallAsync()

		let model = controller.currentViewModel
		#expect(model?.loadState == .loaded)
		#expect(model?.offerings.map(\.planKind) == [.annual, .monthly, .lifetime])
		#expect(model?.offerings.first?.savingsBadgeText == "50% off")
		#expect(model?.offerings.first?.trialBadgeText == "7-day free trial")
		#expect(model?.showsTrialReminderToggle == true)
		#expect(model?.primaryCtaTitle == "Start 7-day free trial")
		#expect(model?.trialDisclosureText?.contains("$29.99") == true)
		let expected = CPYAnalyticsEventPaywallViewed(
			triggerSource: "storefront",
			sourceTab: "head",
			sourceItemId: "crown_gold",
			isTrialEligible: true,
			partialSkuLoad: false
		)
		#expect(analytics.events.count == 1)
		#expect(isEqualEvent(analytics.events.first, expected))
	}

	@Test func partialSkuLoad_setsPartialFlagAndHidesMissingSavingsBadge() async {
		let provider = FakePaywallSubscriptionProvider()
		let annualOnly = [PaywallFixtures.fullOfferings[1]]
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: annualOnly))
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
		let expected = CPYAnalyticsEventPaywallViewed(
			triggerSource: "storefront",
			sourceTab: "head",
			sourceItemId: "crown_gold",
			isTrialEligible: false,
			partialSkuLoad: true
		)
		#expect(analytics.events.count == 1)
		#expect(isEqualEvent(analytics.events.first, expected))
	}

	@Test func selectingLifetime_hidesTrialReminderAndUpdatesCta() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let controller = makeController(provider: provider)
		await interactor(of: controller)?.loadPaywallAsync()

		controller.interactor?.selectPlan(productId: PaywallFixtures.lifetimeId)

		#expect(controller.currentViewModel?.showsTrialReminderToggle == false)
		#expect(controller.currentViewModel?.trialDisclosureText == nil)
		#expect(controller.currentViewModel?.primaryCtaTitle == "Unlock Lifetime")
	}

	@Test func offeringsFailure_showsErrorStateAndAllowsRetry() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultFailure(reason: "Store unavailable"))
		let controller = makeController(provider: provider)

		await interactor(of: controller)?.loadPaywallAsync()
		let failedState = controller.currentViewModel?.loadState
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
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
}

@MainActor
@Suite("Paywall Purchase and Restore Flows")
struct CPYPaywallPurchaseTests {
	@Test func purchaseAnnualTrialWithOptIn_schedulesTwoDayReminderAndUnlocksPro() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let entitlement = CPYEntitlementStatePro(plan: .annual, expirationEpochMs: nil)
		await provider.setPurchaseOutcome(CPYPurchaseOutcomeSuccess(entitlement: entitlement))
		let notificationClient = SpyPaywallNotificationCenterClient()
		await notificationClient.setStatus(.notDetermined)
		let analytics = SpyPaywallAnalytics()
		var unlocked: CPYEntitlementState?
		var unlockedPlan: CPYPaywallPlanKind?
		let controller = makeController(
			provider: provider,
			notificationClient: notificationClient,
			analytics: analytics,
			callbacks: CPYPaywallRouterCallbacks(onDidUnlockPlan: { unlockedPlan = $0 }),
			onDidUnlockPro: { unlocked = $0 }
		)
		await interactor(of: controller)?.loadPaywallAsync()
		controller.interactor?.setTrialReminderOptedIn(true)

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let addedRequests = await notificationClient.addedRequests
		let permissionRequests = await notificationClient.requestPermissionCount
		let expected = CPYAnalyticsEventPurchaseOutcomeTracked(
			outcome: "success",
			plan: "annual",
			regionTier: "tier_1",
			trialReminderOptedIn: true
		)
		#expect(isEqualEntitlement(unlocked, entitlement))
		#expect(unlockedPlan == .annual)
		#expect(permissionRequests == 1)
		#expect(addedRequests.count == 1)
		#expect(addedRequests.first?.identifier == CPYNotificationSchedulingPolicy.companion.TRIAL_REMINDER_ID)
		let trigger = addedRequests.first?.trigger as? UNCalendarNotificationTrigger
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
		let expectedFireDate = PaywallFixtures.baseDate.addingTimeInterval(5 * 86_400)
		let expectedComponents = calendar.dateComponents(
			[.year, .month, .day, .hour, .minute, .second],
			from: expectedFireDate
		)
		#expect(trigger?.dateComponents == expectedComponents)
		#expect(isEqualEvent(analytics.events.last, expected))
	}

	@Test func purchaseAnnualOptedOut_doesNotScheduleTrialReminder() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let entitlement = CPYEntitlementStatePro(plan: .annual, expirationEpochMs: nil)
		await provider.setPurchaseOutcome(CPYPurchaseOutcomeSuccess(entitlement: entitlement))
		let notificationClient = SpyPaywallNotificationCenterClient()
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, notificationClient: notificationClient, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let addedRequests = await notificationClient.addedRequests
		let expected = CPYAnalyticsEventPurchaseOutcomeTracked(
			outcome: "success",
			plan: "annual",
			regionTier: "tier_1",
			trialReminderOptedIn: false
		)
		#expect(addedRequests.isEmpty)
		#expect(isEqualEvent(analytics.events.last, expected))
	}

	@Test func purchaseLifetimeWithToggleOn_doesNotScheduleTrialReminder() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		let entitlement = CPYEntitlementStatePro(plan: .lifetime, expirationEpochMs: nil)
		await provider.setPurchaseOutcome(CPYPurchaseOutcomeSuccess(entitlement: entitlement))
		let notificationClient = SpyPaywallNotificationCenterClient()
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, notificationClient: notificationClient, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()
		controller.interactor?.setTrialReminderOptedIn(true)
		controller.interactor?.selectPlan(productId: PaywallFixtures.lifetimeId)

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let addedRequests = await notificationClient.addedRequests
		let expected = CPYAnalyticsEventPurchaseOutcomeTracked(
			outcome: "success",
			plan: "lifetime",
			regionTier: "tier_1",
			trialReminderOptedIn: false
		)
		#expect(addedRequests.isEmpty)
		#expect(isEqualEvent(analytics.events.last, expected))
	}

	@Test func purchaseCancelled_staysSilentWithoutErrorBanner() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setIntroEligibility([PaywallFixtures.annualId: true])
		await provider.setPurchaseOutcome(CPYPurchaseOutcomeCancelled.shared)
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let expected = CPYAnalyticsEventPurchaseOutcomeTracked(
			outcome: "cancelled",
			plan: "annual",
			regionTier: "tier_1",
			trialReminderOptedIn: false
		)
		#expect(controller.currentViewModel?.statusBanner == CPYPaywallStatusBanner.none)
		#expect(controller.currentViewModel?.statusBannerMessage == nil)
		#expect(controller.bannerView.isHidden)
		#expect(isEqualEvent(analytics.events.last, expected))
	}

	@Test func purchasePendingApproval_surfacesAskToBuyBanner() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		await provider.setPurchaseOutcome(CPYPurchaseOutcomePendingApproval.shared)
		let analytics = SpyPaywallAnalytics()
		let controller = makeController(provider: provider, analytics: analytics)
		await interactor(of: controller)?.loadPaywallAsync()

		await interactor(of: controller)?.purchaseSelectedPlanAsync()

		let expected = CPYAnalyticsEventPurchaseOutcomeTracked(
			outcome: "pending_approval",
			plan: "annual",
			regionTier: "tier_1",
			trialReminderOptedIn: false
		)
		#expect(controller.currentViewModel?.statusBanner == .pendingApproval)
		#expect(controller.currentViewModel?.statusBannerMessage?.contains("Ask to Buy") == true)
		#expect(!controller.bannerView.isHidden)
		#expect(isEqualEvent(analytics.events.last, expected))
	}

	@Test func restorePurchases_handlesSuccessEmptyAndFailureWithExplicitFeedback() async {
		let provider = FakePaywallSubscriptionProvider()
		await provider.setOfferings(CPYOfferingsResultSuccess(offerings: PaywallFixtures.fullOfferings))
		let analytics = SpyPaywallAnalytics()
		var unlocked: CPYEntitlementState?
		var unlockedPlan: CPYPaywallPlanKind?
		let controller = makeController(
			provider: provider,
			analytics: analytics,
			callbacks: CPYPaywallRouterCallbacks(onDidUnlockPlan: { unlockedPlan = $0 }),
			onDidUnlockPro: { unlocked = $0 }
		)
		await interactor(of: controller)?.loadPaywallAsync()

		await provider.setRestoreResult(CPYRestoreResultSuccess(entitlement: CPYEntitlementStateFree.shared))
		await interactor(of: controller)?.restorePurchasesAsync()
		let emptyBanner = controller.currentViewModel?.statusBanner

		await provider.setRestoreResult(CPYRestoreResultFailure(reason: "Network offline"))
		await interactor(of: controller)?.restorePurchasesAsync()
		let failureBanner = controller.currentViewModel?.statusBanner

		let lifetime = CPYEntitlementStatePro(plan: .lifetime, expirationEpochMs: nil)
		await provider.setRestoreResult(CPYRestoreResultSuccess(entitlement: lifetime))
		await interactor(of: controller)?.restorePurchasesAsync()
		let successBanner = controller.currentViewModel?.statusBanner

		#expect(emptyBanner == .restoreEmpty)
		#expect(failureBanner == .error("Network offline"))
		#expect(successBanner == .restoreSuccess)
		#expect(isEqualEntitlement(unlocked, lifetime))
		#expect(unlockedPlan == .lifetime)
		let tail = Array(analytics.events.suffix(3))
		#expect(tail.count == 3)
		#expect(isEqualEvent(tail[0], CPYAnalyticsEventRestorePurchasesAttempted(result: "no_active_entitlement")))
		#expect(isEqualEvent(tail[1], CPYAnalyticsEventRestorePurchasesAttempted(result: "failure")))
		#expect(isEqualEvent(tail[2], CPYAnalyticsEventRestorePurchasesAttempted(result: "success")))
	}
}

@MainActor
private func makeController(
	provider: FakePaywallSubscriptionProvider,
	notificationClient: SpyPaywallNotificationCenterClient = SpyPaywallNotificationCenterClient(),
	analytics: SpyPaywallAnalytics? = nil,
	callbacks: CPYPaywallRouterCallbacks = CPYPaywallRouterCallbacks(),
	onDidUnlockPro: (@MainActor (CPYEntitlementState) -> Void)? = nil,
	locale: Locale = Locale(identifier: "en")
) -> CPYPaywallViewController {
	var calendar = Calendar(identifier: .gregorian)
	calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
	let scheduler = CPYNotificationScheduler(client: notificationClient, calendar: calendar)
	let controller = CPYPaywallSceneFactory.makeViewController(
		context: PaywallFixtures.context,
		subscriptionProvider: provider,
		notificationScheduler: scheduler,
		analytics: analytics ?? SpyPaywallAnalytics(),
		callbacks: callbacks,
		onDidUnlockPro: onDidUnlockPro,
		locale: locale,
		now: { PaywallFixtures.baseDate },
		autoLoad: false
	)
	controller.loadViewIfNeeded()
	return controller
}

@MainActor
private func interactor(of controller: CPYPaywallViewController) -> CPYPaywallInteractor? {
	controller.interactor as? CPYPaywallInteractor
}

private func isEqualEvent(_ lhs: CPYAnalyticsEvent?, _ rhs: CPYAnalyticsEvent) -> Bool {
	guard let lhs else { return false }
	return (lhs as AnyObject).isEqual(rhs as AnyObject)
}

private func isEqualEntitlement(_ lhs: CPYEntitlementState?, _ rhs: CPYEntitlementState) -> Bool {
	guard let lhs else { return false }
	return (lhs as AnyObject).isEqual(rhs as AnyObject)
}
