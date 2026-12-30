@testable import CapyClubUI
import CoreGraphics
import Foundation
import Testing
import UIKit

@MainActor
@Suite("Storefront Golden Snapshots")
struct CPYStorefrontSnapshotTests {
	private static let englishItems: [CPYStorefrontItemInput] = [
		CPYStorefrontItemInput(
			id: "head_yuzu",
			tab: .head,
			displayName: "Yuzu Citrus",
			assetName: "head_yuzu",
			status: .equipped,
			previewLayer: CPYShareCardRenderLayer(
				slot: .head,
				itemId: "head_yuzu",
				assetName: "head_yuzu",
				zIndex: 1,
				transform: CGAffineTransform(translationX: 40, y: -56)
			)
		),
		CPYStorefrontItemInput(
			id: "head_sweatband",
			tab: .head,
			displayName: "Club Sweatband",
			assetName: "head_sweatband",
			status: .stampPriced(cost: 3),
			previewLayer: CPYShareCardRenderLayer(
				slot: .head,
				itemId: "head_sweatband",
				assetName: "head_sweatband",
				zIndex: 1,
				transform: CGAffineTransform(translationX: 40, y: -50)
			)
		),
		CPYStorefrontItemInput(
			id: "head_crown_gold",
			tab: .head,
			displayName: "Golden Crown",
			assetName: "head_crown_gold",
			status: .proLocked,
			previewLayer: CPYShareCardRenderLayer(
				slot: .head,
				itemId: "head_crown_gold",
				assetName: "head_crown_gold",
				zIndex: 1,
				transform: CGAffineTransform(translationX: 40, y: -62)
			)
		),
		CPYStorefrontItemInput(
			id: "scene_club_arch",
			tab: .scene,
			displayName: "Club Arch",
			assetName: "scene_club_arch",
			status: .equipped,
			previewLayer: CPYShareCardRenderLayer(
				slot: .scene,
				itemId: "scene_club_arch",
				assetName: "scene_club_arch",
				zIndex: -1
			)
		),
		CPYStorefrontItemInput(
			id: "scene_onsen",
			tab: .scene,
			displayName: "Onsen Night",
			assetName: "scene_onsen",
			status: .stampPriced(cost: 5),
			previewLayer: CPYShareCardRenderLayer(
				slot: .scene,
				itemId: "scene_onsen",
				assetName: "scene_onsen",
				zIndex: -1
			)
		),
		CPYStorefrontItemInput(
			id: "widget_classic",
			tab: .widget,
			displayName: "Classic Frame",
			assetName: "widget_classic",
			status: .equipped
		),
		CPYStorefrontItemInput(
			id: "widget_sunrise_pro",
			tab: .widget,
			displayName: "Sunrise Frame",
			assetName: "widget_sunrise_pro",
			status: .proLocked
		),
		CPYStorefrontItemInput(
			id: "card_warm_cream",
			tab: .card,
			displayName: "Warm Cream",
			assetName: "card_warm_cream",
			status: .equipped,
			cardTheme: .warmCream
		),
		CPYStorefrontItemInput(
			id: "card_onsen_night",
			tab: .card,
			displayName: "Onsen Night",
			assetName: "card_onsen_night",
			status: .proLocked,
			cardTheme: .onsenNight
		)
	]

	private static let portugueseItems: [CPYStorefrontItemInput] = [
		CPYStorefrontItemInput(
			id: "head_yuzu",
			tab: .head,
			displayName: "Yuzu Cítrico",
			assetName: "head_yuzu",
			status: .equipped,
			previewLayer: CPYShareCardRenderLayer(
				slot: .head,
				itemId: "head_yuzu",
				assetName: "head_yuzu",
				zIndex: 1,
				transform: CGAffineTransform(translationX: 40, y: -56)
			)
		),
		CPYStorefrontItemInput(
			id: "head_sweatband",
			tab: .head,
			displayName: "Faixa do Clube",
			assetName: "head_sweatband",
			status: .stampPriced(cost: 3),
			previewLayer: CPYShareCardRenderLayer(
				slot: .head,
				itemId: "head_sweatband",
				assetName: "head_sweatband",
				zIndex: 1,
				transform: CGAffineTransform(translationX: 40, y: -50)
			)
		),
		CPYStorefrontItemInput(
			id: "head_crown_gold",
			tab: .head,
			displayName: "Coroa Dourada",
			assetName: "head_crown_gold",
			status: .proLocked,
			previewLayer: CPYShareCardRenderLayer(
				slot: .head,
				itemId: "head_crown_gold",
				assetName: "head_crown_gold",
				zIndex: 1,
				transform: CGAffineTransform(translationX: 40, y: -62)
			)
		)
	]

	@Test func golden_headTabEnglish() {
		let controller = makeController(
			tab: .head,
			selectedItemId: "head_sweatband",
			items: Self.englishItems,
			locale: Locale(identifier: "en")
		)
		assertGolden(controller, named: "head.en", testName: "test_golden_headTabEnglish")
	}

	@Test func golden_headTabPortugueseBR() {
		let controller = makeController(
			tab: .head,
			selectedItemId: "head_crown_gold",
			items: Self.portugueseItems,
			locale: Locale(identifier: "pt-BR")
		)
		assertGolden(controller, named: "head.ptBR", testName: "test_golden_headTabPortugueseBR")
	}

	@Test func golden_sceneTabEnglish() {
		let controller = makeController(
			tab: .scene,
			selectedItemId: "scene_onsen",
			items: Self.englishItems,
			locale: Locale(identifier: "en")
		)
		assertGolden(
			controller,
			named: "scene.en",
			viewports: [.standard],
			testName: "test_golden_sceneTabEnglish"
		)
	}

	@Test func golden_widgetTabEnglish() {
		let controller = makeController(
			tab: .widget,
			selectedItemId: "widget_sunrise_pro",
			items: Self.englishItems,
			locale: Locale(identifier: "en")
		)
		assertGolden(
			controller,
			named: "widget.en",
			viewports: [.standard],
			testName: "test_golden_widgetTabEnglish"
		)
	}

	@Test func golden_cardTabEnglish() {
		let controller = makeController(
			tab: .card,
			selectedItemId: "card_onsen_night",
			items: Self.englishItems,
			locale: Locale(identifier: "en")
		)
		assertGolden(
			controller,
			named: "card.en",
			viewports: [.standard],
			testName: "test_golden_cardTabEnglish"
		)
	}

	private func makeController(
		tab: CPYStorefrontTab,
		selectedItemId: String,
		items: [CPYStorefrontItemInput],
		locale: Locale
	) -> CPYStorefrontViewController {
		let controller = CPYStorefrontViewController(autoLoadOnViewDidLoad: false)
		controller.loadViewIfNeeded()
		let presenter = CPYStorefrontPresenter(locale: locale)
		let state = CPYStorefrontState(
			selectedTab: tab,
			selectedItemId: selectedItemId,
			stampBalance: 12,
			stageId: "2",
			items: items
		)
		controller.display(presenter.makeViewModel(from: state))
		return controller
	}
}
