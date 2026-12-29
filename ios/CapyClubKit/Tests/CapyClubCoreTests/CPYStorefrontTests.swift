import CapyClubCore
import CapyClubShared
import CapyClubUI
import Foundation
import Testing

@MainActor
@Suite("Storefront Core VIP Behavior")
struct CPYStorefrontTests {
	@Test func givenCatalog_whenSwitchingAcrossFourTabs_thenGridFiltersByCategory() {
		let controller = CPYStorefrontSceneFactory.makeViewController(
			catalogItems: StorefrontFixtures.catalog,
			itemNames: StorefrontFixtures.itemNames,
			equippedItemIds: StorefrontFixtures.defaultEquipped,
			stampBalance: 7,
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadStorefront()

		#expect(controller.currentViewModel?.tabs.map(\.tab) == [.head, .scene, .widget, .card])
		#expect(controller.currentViewModel?.items.map(\.id) == [
			StorefrontFixtures.headYuzuId,
			StorefrontFixtures.headSweatbandId,
			StorefrontFixtures.headCrownId
		])

		controller.interactor?.selectTab(.scene)
		#expect(controller.currentViewModel?.items.map(\.id) == [
			StorefrontFixtures.sceneArchId,
			StorefrontFixtures.sceneOnsenId
		])

		controller.interactor?.selectTab(.widget)
		#expect(controller.currentViewModel?.items.map(\.id) == [
			StorefrontFixtures.widgetClassicId,
			StorefrontFixtures.widgetSunriseId
		])

		controller.interactor?.selectTab(.card)
		#expect(controller.currentViewModel?.items.map(\.id) == [
			StorefrontFixtures.cardCreamId,
			StorefrontFixtures.cardOnsenId
		])
	}

	@Test func givenFreeUser_whenSelectingProLockedItem_thenPreviewUpdatesAndPaywallReceivesOriginContext() {
		let analytics = SpyStorefrontAnalytics()
		var capturedPaywallContext: CPYPaywallContext?
		let controller = CPYStorefrontSceneFactory.makeViewController(
			catalogItems: StorefrontFixtures.catalog,
			itemNames: StorefrontFixtures.itemNames,
			equippedItemIds: StorefrontFixtures.defaultEquipped,
			stampBalance: 4,
			hasProAccess: false,
			analytics: analytics,
			callbacks: CPYStorefrontRouterCallbacks(
				onOpenPaywall: { capturedPaywallContext = $0 }
			),
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadStorefront()

		controller.interactor?.selectItem(itemId: StorefrontFixtures.headCrownId)

		#expect(controller.currentViewModel?.previewLayers.contains { $0.itemId == StorefrontFixtures.headCrownId } == true)
		#expect(capturedPaywallContext == CPYPaywallContext(
			triggerSource: "storefront",
			sourceTab: "head",
			sourceItemId: StorefrontFixtures.headCrownId
		))
		let previewEvent = analytics.events.compactMap { $0 as? CPYAnalyticsEventStorefrontItemPreviewed }.last
		#expect(previewEvent?.tab == "head")
		#expect(previewEvent?.itemId == StorefrontFixtures.headCrownId)
		#expect(previewEvent?.requiredTier == .pro)
	}

	@Test func givenStampPricedItem_whenSelected_thenAnalyticsEmittedAndRedemptionHookInvoked() {
		let analytics = SpyStorefrontAnalytics()
		var capturedRequest: CPYStorefrontStampRedemptionRequest?
		let controller = CPYStorefrontSceneFactory.makeViewController(
			catalogItems: StorefrontFixtures.catalog,
			itemNames: StorefrontFixtures.itemNames,
			equippedItemIds: StorefrontFixtures.defaultEquipped,
			stampBalance: 10,
			analytics: analytics,
			callbacks: CPYStorefrontRouterCallbacks(
				onRequestStampRedemption: { capturedRequest = $0 }
			),
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadStorefront()

		controller.interactor?.selectItem(itemId: StorefrontFixtures.sceneOnsenId)

		#expect(capturedRequest == CPYStorefrontStampRedemptionRequest(
			itemId: StorefrontFixtures.sceneOnsenId,
			tab: .scene,
			stampCost: 5
		))
		let previewEvent = analytics.events.compactMap { $0 as? CPYAnalyticsEventStorefrontItemPreviewed }.last
		#expect(previewEvent?.tab == "scene")
		#expect(previewEvent?.itemId == StorefrontFixtures.sceneOnsenId)
		#expect(previewEvent?.requiredTier == nil)
	}

	@Test func givenOwnedUnequippedItem_whenEquipped_thenEquippedSlotUpdatesAndCallbackFires() {
		var equippedUpdate: (CPYCosmeticCategory, String)?
		let controller = CPYStorefrontSceneFactory.makeViewController(
			catalogItems: StorefrontFixtures.catalog,
			itemNames: StorefrontFixtures.itemNames,
			unlockedItemIds: [StorefrontFixtures.headSweatbandId],
			equippedItemIds: StorefrontFixtures.defaultEquipped,
			stampBalance: 2,
			onEquipItem: { category, itemId in equippedUpdate = (category, itemId) },
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadStorefront()

		controller.interactor?.selectItem(itemId: StorefrontFixtures.headSweatbandId)
		#expect(controller.currentViewModel?.isEquipButtonVisible == true)
		#expect(controller.currentViewModel?.isEquipButtonEnabled == true)

		controller.interactor?.equipSelectedItem()

		#expect(equippedUpdate?.0 == .head)
		#expect(equippedUpdate?.1 == StorefrontFixtures.headSweatbandId)
		#expect(controller.currentViewModel?.isEquipButtonEnabled == false)
		let sweatbandModel = controller.currentViewModel?.items.first { $0.id == StorefrontFixtures.headSweatbandId }
		#expect(sweatbandModel?.isEquipped == true)
		#expect(sweatbandModel?.badgeKind == .equipped)
	}

	@Test func givenLockedItem_whenEquipAttempted_thenEquippedStateRemainsUnchanged() {
		var callbackFired = false
		let controller = CPYStorefrontSceneFactory.makeViewController(
			catalogItems: StorefrontFixtures.catalog,
			itemNames: StorefrontFixtures.itemNames,
			equippedItemIds: StorefrontFixtures.defaultEquipped,
			hasProAccess: false,
			onEquipItem: { _, _ in callbackFired = true },
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadStorefront()

		controller.interactor?.equipItem(itemId: StorefrontFixtures.headCrownId)

		#expect(!callbackFired)
		let yuzuModel = controller.currentViewModel?.items.first { $0.id == StorefrontFixtures.headYuzuId }
		#expect(yuzuModel?.isEquipped == true)
	}

	@Test func givenProExpiredBannerHook_whenSet_thenBannerMessageDisplaysAndClears() {
		let controller = CPYStorefrontSceneFactory.makeViewController(
			catalogItems: StorefrontFixtures.catalog,
			itemNames: StorefrontFixtures.itemNames,
			equippedItemIds: StorefrontFixtures.defaultEquipped,
			locale: Locale(identifier: "en"),
			autoLoad: false
		)
		controller.loadViewIfNeeded()
		controller.interactor?.loadStorefront()

		#expect(controller.currentViewModel?.banner == CPYStorefrontBanner.none)
		#expect(controller.currentViewModel?.bannerMessage == nil)

		controller.interactor?.setBanner(.proExpired, message: nil)
		#expect(controller.currentViewModel?.banner == .proExpired)
		#expect(controller.currentViewModel?.bannerMessage == CPYL10n.tr(
			CPYL10n.Key.storefrontBannerProExpired,
			locale: Locale(identifier: "en")
		))

		controller.interactor?.setBanner(.none, message: nil)
		#expect(controller.currentViewModel?.banner == CPYStorefrontBanner.none)
		#expect(controller.currentViewModel?.bannerMessage == nil)
	}
}
