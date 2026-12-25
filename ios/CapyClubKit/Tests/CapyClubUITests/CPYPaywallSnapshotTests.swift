@testable import CapyClubUI
import Foundation
import Testing
import UIKit

@MainActor
@Suite("Paywall Golden Snapshots")
struct CPYPaywallSnapshotTests {
	private static let englishOfferings: [CPYPaywallPlanInput] = [
		CPYPaywallPlanInput(
			productId: "com.capyclub.pro.annual",
			planKind: .annual,
			formattedPrice: "$29.99",
			priceDecimal: Decimal(string: "29.99") ?? 0,
			introOfferDays: 7
		),
		CPYPaywallPlanInput(
			productId: "com.capyclub.pro.monthly",
			planKind: .monthly,
			formattedPrice: "$4.99",
			priceDecimal: Decimal(string: "4.99") ?? 0
		),
		CPYPaywallPlanInput(
			productId: "com.capyclub.pro.lifetime",
			planKind: .lifetime,
			formattedPrice: "$79.99",
			priceDecimal: Decimal(string: "79.99") ?? 0
		)
	]

	private static let portugueseOfferings: [CPYPaywallPlanInput] = [
		CPYPaywallPlanInput(
			productId: "com.capyclub.pro.annual",
			planKind: .annual,
			formattedPrice: "R$ 99,90",
			priceDecimal: Decimal(string: "99.90") ?? 0,
			introOfferDays: 7
		),
		CPYPaywallPlanInput(
			productId: "com.capyclub.pro.monthly",
			planKind: .monthly,
			formattedPrice: "R$ 14,90",
			priceDecimal: Decimal(string: "14.90") ?? 0
		),
		CPYPaywallPlanInput(
			productId: "com.capyclub.pro.lifetime",
			planKind: .lifetime,
			formattedPrice: "R$ 249,90",
			priceDecimal: Decimal(string: "249.90") ?? 0
		)
	]

	@Test func golden_loadedEnglish() {
		let controller = makeLoadedController(
			offerings: Self.englishOfferings,
			locale: Locale(identifier: "en")
		)

		assertGolden(controller, named: "loaded.en", testName: "test_golden_loadedEnglish")
	}

	@Test func golden_loadedPortugueseBR() {
		let controller = makeLoadedController(
			offerings: Self.portugueseOfferings,
			locale: Locale(identifier: "pt-BR")
		)

		assertGolden(controller, named: "loaded.ptBR", testName: "test_golden_loadedPortugueseBR")
	}

	@Test func golden_skeletonLoading() {
		let controller = CPYPaywallViewController(autoLoadOnViewDidLoad: false)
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
		offerings: [CPYPaywallPlanInput],
		locale: Locale
	) -> CPYPaywallViewController {
		let controller = CPYPaywallViewController(autoLoadOnViewDidLoad: false)
		controller.loadViewIfNeeded()
		let presenter = CPYPaywallPresenter(locale: locale)
		let state = CPYPaywallState(
			loadState: .loaded,
			offerings: offerings,
			selectedProductId: "com.capyclub.pro.annual",
			isTrialEligible: true,
			isTrialReminderOptedIn: true
		)
		controller.display(presenter.makeViewModel(from: state))
		return controller
	}
}
