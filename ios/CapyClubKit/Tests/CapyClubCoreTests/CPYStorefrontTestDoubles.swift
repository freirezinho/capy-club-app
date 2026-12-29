import CapyClubCore
import CapyClubShared
import CapyClubUI
import Foundation

final class SpyStorefrontAnalytics: CPYAnalyticsProvider {
	private(set) var events: [CPYAnalyticsEvent] = []

	func track(event: CPYAnalyticsEvent) {
		events.append(event)
	}

	func setUserProperties(properties: [String: CPYAnalyticsValue]) {}

	func resetAnonymousId() {}
}

enum StorefrontFixtures {
	static let headYuzuId = "head_yuzu"
	static let headSweatbandId = "head_sweatband"
	static let headCrownId = "head_crown_gold"
	static let sceneArchId = "scene_club_arch"
	static let sceneOnsenId = "scene_onsen"
	static let widgetClassicId = "widget_classic"
	static let widgetSunriseId = "widget_sunrise_pro"
	static let cardCreamId = "card_warm_cream"
	static let cardOnsenId = "card_onsen_night"

	static let itemNames: [String: String] = [
		headYuzuId: "Yuzu Citrus",
		headSweatbandId: "Club Sweatband",
		headCrownId: "Golden Crown",
		sceneArchId: "Club Arch",
		sceneOnsenId: "Onsen Night",
		widgetClassicId: "Classic Frame",
		widgetSunriseId: "Sunrise Frame",
		cardCreamId: "Warm Cream",
		cardOnsenId: "Onsen Night"
	]

	static let catalog: [CPYCosmeticItem] = [
		makeItem(
			id: headYuzuId,
			category: .head,
			requirement: CPYCosmeticUnlockRequirementDefault.shared,
			resourceName: "head_yuzu",
			isDefault: true
		),
		makeItem(
			id: headSweatbandId,
			category: .head,
			requirement: CPYCosmeticUnlockRequirementStamps(cost: 3),
			resourceName: "head_sweatband"
		),
		makeItem(
			id: headCrownId,
			category: .head,
			requirement: CPYCosmeticUnlockRequirementTier(tier: .pro),
			resourceName: "head_crown_gold"
		),
		makeItem(
			id: sceneArchId,
			category: .scene,
			requirement: CPYCosmeticUnlockRequirementDefault.shared,
			resourceName: "scene_club_arch",
			isDefault: true
		),
		makeItem(
			id: sceneOnsenId,
			category: .scene,
			requirement: CPYCosmeticUnlockRequirementStamps(cost: 5),
			resourceName: "scene_onsen"
		),
		makeItem(
			id: widgetClassicId,
			category: .widgetFrame,
			requirement: CPYCosmeticUnlockRequirementDefault.shared,
			resourceName: "widget_classic",
			isDefault: true
		),
		makeItem(
			id: widgetSunriseId,
			category: .widgetFrame,
			requirement: CPYCosmeticUnlockRequirementTier(tier: .pro),
			resourceName: "widget_sunrise_pro"
		),
		makeItem(
			id: cardCreamId,
			category: .cardTheme,
			requirement: CPYCosmeticUnlockRequirementDefault.shared,
			resourceName: "card_warm_cream",
			isDefault: true
		),
		makeItem(
			id: cardOnsenId,
			category: .cardTheme,
			requirement: CPYCosmeticUnlockRequirementTier(tier: .pro),
			resourceName: "card_onsen_night"
		)
	]

	static let defaultEquipped: [CPYCosmeticCategory: String] = [
		.head: headYuzuId,
		.scene: sceneArchId,
		.widgetFrame: widgetClassicId,
		.cardTheme: cardCreamId
	]

	private static func makeItem(
		id: String,
		category: CPYCosmeticCategory,
		requirement: CPYCosmeticUnlockRequirement,
		resourceName: String,
		isDefault: Bool = false
	) -> CPYCosmeticItem {
		CPYCosmeticItem(
			id: id,
			category: category,
			unlockRequirement: requirement,
			assetRef: CPYCosmeticAssetRef(
				itemId: id,
				source: CPYCosmeticAssetSourceBundled(resourceName: resourceName),
				anchorsByStageId: [:]
			),
			isDefault: isDefault
		)
	}
}
