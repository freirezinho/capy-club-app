@testable import CapyClubUI
import Foundation
import Testing
import UIKit

private actor SnapshotSubscriptionProvider: CPYSubscriptionProvider {
	let offerings: [CPYSubscriptionOffering]
	let trialEligible: Bool

	init(offerings: [CPYSubscriptionOffering], trialEligible: Bool) {
		self.offerings = offerings
		self.trialEligible = trialEligible
	}

	func fetchOfferings() async -> CPYOfferingsResult {
		.success(offerings)
	}

	func isEligibleForIntroOffer(productId: String) async -> Bool {
		trialEligible
	}

	func purchase(productId: String) async -> CPYPurchaseOutcome {
		.cancelled
	}

	func restorePurchases() async -> CPYRestoreResult {
		.success(.free)
	}

	nonisolated func observeEntitlements() -> AsyncStream<CPYEntitlementState> {
		AsyncStream { continuation in
			continuation.yield(.free)
			continuation.finish()
		}
	}
}

@MainActor
@Suite("Paywall Golden Snapshots")
struct CPYPaywallSnapshotTests {
	private static let englishOfferings: [CPYSubscriptionOffering] = [
		CPYSubscriptionOffering(
			productId: "com.capyclub.pro.annual",
			planType: .annual,
			formattedPrice: "$29.99",
			priceDecimal: 29.99,
			currencyCode: "USD",
			introOfferDays: 7
		),
		CPYSubscriptionOffering(
			productId: "com.capyclub.pro.monthly",
			planType: .monthly,
			formattedPrice: "$4.99",
			priceDecimal: 4.99,
			currencyCode: "USD"
		),
		CPYSubscriptionOffering(
			productId: "com.capyclub.pro.lifetime",
			planType: .lifetime,
			formattedPrice: "$79.99",
			priceDecimal: 79.99,
			currencyCode: "USD"
		)
	]

	private static let portugueseOfferings: [CPYSubscriptionOffering] = [
		CPYSubscriptionOffering(
			productId: "com.capyclub.pro.annual",
			planType: .annual,
			formattedPrice: "R$ 99,90",
			priceDecimal: 99.90,
			currencyCode: "BRL",
			introOfferDays: 7
		),
		CPYSubscriptionOffering(
			productId: "com.capyclub.pro.monthly",
			planType: .monthly,
			formattedPrice: "R$ 14,90",
			priceDecimal: 14.90,
			currencyCode: "BRL"
		),
		CPYSubscriptionOffering(
			productId: "com.capyclub.pro.lifetime",
			planType: .lifetime,
			formattedPrice: "R$ 249,90",
			priceDecimal: 249.90,
			currencyCode: "BRL"
		)
	]

	@Test func golden_loadedEnglish() async {
		let controller = await makeLoadedController(
			offerings: Self.englishOfferings,
			locale: Locale(identifier: "en")
		)

		assertGolden(controller, named: "loaded.en", testName: "test_golden_loadedEnglish")
	}

	@Test func golden_loadedPortugueseBR() async {
		let controller = await makeLoadedController(
			offerings: Self.portugueseOfferings,
			locale: Locale(identifier: "pt-BR")
		)

		assertGolden(controller, named: "loaded.ptBR", testName: "test_golden_loadedPortugueseBR")
	}

	@Test func golden_skeletonLoading() {
		let provider = SnapshotSubscriptionProvider(offerings: Self.englishOfferings, trialEligible: true)
		let controller = CPYPaywallRouter.build(
			context: CPYPaywallContext(triggerSource: "storefront"),
			subscriptionProvider: provider,
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		let presenter = CPYPaywallPresenter(locale: Locale(identifier: "en"))
		controller.display(presenter.makeViewModel(from: CPYPaywallState(loadState: .loading)))

		#expect(controller.closeButton.isEnabled)
		assertGolden(
			controller,
			named: "skeleton.en",
			viewports: [.standard],
			testName: "test_golden_skeletonLoading"
		)
	}

	private func makeLoadedController(
		offerings: [CPYSubscriptionOffering],
		locale: Locale
	) async -> CPYPaywallViewController {
		let provider = SnapshotSubscriptionProvider(offerings: offerings, trialEligible: true)
		let controller = CPYPaywallRouter.build(
			context: CPYPaywallContext(triggerSource: "storefront"),
			subscriptionProvider: provider,
			locale: locale,
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		if let interactor = controller.interactor as? CPYPaywallInteractor {
			await interactor.loadPaywallAsync()
			interactor.setTrialReminderOptedIn(true)
		}
		return controller
	}
}
