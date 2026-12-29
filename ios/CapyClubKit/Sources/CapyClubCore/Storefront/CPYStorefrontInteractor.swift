import CapyClubShared
import CapyClubUI
import Foundation

/// VIP interactor reading KMP ``CPYCosmeticCatalog`` entries, ownership, stamps, and entitlement state.
@MainActor
public final class CPYStorefrontInteractor:
	CPYInteractor<CPYStorefrontPresentationLogic>,
	CPYStorefrontBusinessLogic {
	private let catalogItems: [CPYCosmeticItem]
	private let catalog: CPYCosmeticCatalog
	private let itemNames: [String: String]
	private let subscriptionProvider: CPYSubscriptionProvider?
	private let analytics: CPYAnalyticsProvider
	private let onEquipItem: (@MainActor (CPYCosmeticCategory, String) -> Void)?

	private var unlockedItemIds: Set<String>
	private var equippedItemIds: [CPYCosmeticCategory: String]
	private var hasProAccess: Bool
	private var entitlementTask: Task<Void, Never>?

	/// Latest pure UI storefront state forwarded to the presenter.
	public private(set) var state: CPYStorefrontState

	/// Creates a storefront interactor backed by KMP cosmetic catalog items and optional subscription observation.
	public init(
		catalogItems: [CPYCosmeticItem],
		itemNames: [String: String] = [:],
		unlockedItemIds: Set<String> = [],
		equippedItemIds: [CPYCosmeticCategory: String] = [:],
		stampBalance: Int = 0,
		stageId: String = "1",
		hasProAccess: Bool = false,
		initialTab: CPYStorefrontTab = .head,
		subscriptionProvider: CPYSubscriptionProvider? = nil,
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		onEquipItem: (@MainActor (CPYCosmeticCategory, String) -> Void)? = nil,
		presenter: CPYStorefrontPresentationLogic? = nil
	) {
		self.catalogItems = catalogItems
		self.catalog = CPYInMemoryCosmeticCatalog(items: catalogItems)
		self.itemNames = itemNames
		self.unlockedItemIds = unlockedItemIds
		self.equippedItemIds = equippedItemIds
		self.hasProAccess = hasProAccess
		self.subscriptionProvider = subscriptionProvider
		self.analytics = analytics
		self.onEquipItem = onEquipItem
		self.state = CPYStorefrontState(
			selectedTab: initialTab,
			stampBalance: max(0, stampBalance),
			stageId: stageId
		)
		super.init(presenter: presenter)
		rebuildItems()
	}

	deinit {
		entitlementTask?.cancel()
	}

	/// Presents the initial storefront state and begins observing subscription entitlements when provided.
	public func loadStorefront() {
		rebuildItems()
		presenter?.present(state: state)
		startObservingEntitlementsIfNeeded()
	}

	/// Switches the active storefront category tab and filters the displayed item grid.
	public func selectTab(_ tab: CPYStorefrontTab) {
		guard state.selectedTab != tab else { return }
		state.selectedTab = tab
		presenter?.present(state: state)
	}

	/// Selects an item for live stage preview, emits analytics, and fires paywall or stamp redemption hooks.
	public func selectItem(itemId: String) {
		guard let item = catalog.findById(itemId: itemId) else { return }
		let tab = Self.mapTab(for: item.category)
		let requiredTier = Self.requiredTier(for: item.unlockRequirement)

		state.selectedTab = tab
		state.selectedItemId = item.id
		rebuildItems()
		presenter?.present(state: state)

		analytics.track(
			event: CPYAnalyticsEventStorefrontItemPreviewed(
				tab: tab.analyticsKey,
				itemId: item.id,
				requiredTier: requiredTier
			)
		)

		guard let input = state.items.first(where: { $0.id == item.id }) else { return }
		switch input.status {
		case .proLocked, .proAndStamps:
			presenter?.presentPaywall(CPYStorefrontPaywallTrigger(sourceTab: tab.analyticsKey, sourceItemId: item.id))
		case let .stampPriced(cost):
			presenter?.presentStampRedemption(
				CPYStorefrontStampRedemptionRequest(itemId: item.id, tab: tab, stampCost: cost)
			)
		case .owned, .equipped:
			break
		}
	}

	/// Equips the currently previewed item when owned and not yet equipped.
	public func equipSelectedItem() {
		guard let selectedId = state.selectedItemId else { return }
		equipItem(itemId: selectedId)
	}

	/// Equips `itemId` in its category slot when the user owns it or has an active Pro entitlement for tier items.
	public func equipItem(itemId: String) {
		guard let item = catalog.findById(itemId: itemId), isItemOwned(item) else { return }
		equippedItemIds[item.category] = item.id
		onEquipItem?(item.category, item.id)
		rebuildItems()
		presenter?.present(state: state)
	}

	/// Updates the top banner slot (used for the Pro-expiry banner hook).
	public func setBanner(_ banner: CPYStorefrontBanner, message: String? = nil) {
		state.banner = banner
		state.bannerMessage = message
		presenter?.present(state: state)
	}

	/// Updates the current Pro entitlement flag and refreshes item lock statuses.
	public func updateEntitlement(_ entitlement: CPYEntitlementState) {
		let nextHasPro = entitlement.hasProAccess
		guard nextHasPro != hasProAccess else { return }
		hasProAccess = nextHasPro
		rebuildItems()
		presenter?.present(state: state)
	}

	/// Updates the Club Stamps balance and refreshes the header pill.
	public func updateStampBalance(_ balance: Int) {
		state.stampBalance = max(0, balance)
		presenter?.present(state: state)
	}

	/// Synchronizes the first entitlement emitted by ``CPYSubscriptionProvider`` if available.
	public func syncEntitlementsAsync() async {
		guard let provider = subscriptionProvider else { return }
		for await entitlement in provider.observeEntitlements() {
			updateEntitlement(entitlement)
			break
		}
	}

	private func startObservingEntitlementsIfNeeded() {
		guard entitlementTask == nil, let provider = subscriptionProvider else { return }
		entitlementTask = Task { [weak self] in
			for await entitlement in provider.observeEntitlements() {
				guard !Task.isCancelled else { return }
				self?.updateEntitlement(entitlement)
			}
		}
	}

	private func rebuildItems() {
		state.items = catalogItems.map { item in
			let tab = Self.mapTab(for: item.category)
			let status = resolveStatus(for: item)
			let displayName = itemNames[item.id] ?? Self.humanizedName(for: item.id)
			let assetName = CPYStageAnchorLayout.assetName(for: item.assetRef.source)
			let previewLayer = makePreviewLayer(for: item)
			let cardTheme = item.category == .cardTheme ? Self.mapCardTheme(assetName: assetName, itemId: item.id) : nil

			return CPYStorefrontItemInput(
				id: item.id,
				tab: tab,
				displayName: displayName,
				assetName: assetName,
				status: status,
				previewLayer: previewLayer,
				cardTheme: cardTheme
			)
		}
	}

	private func resolveStatus(for item: CPYCosmeticItem) -> CPYStorefrontItemStatus {
		if equippedItemIds[item.category] == item.id {
			return .equipped
		}
		if item.isDefault || unlockedItemIds.contains(item.id) {
			return .owned
		}
		switch onEnum(of: item.unlockRequirement) {
		case .default:
			return .owned
		case let .stamps(req):
			return .stampPriced(cost: Int(req.cost))
		case .tier:
			return hasProAccess ? .owned : .proLocked
		case let .tierAndStamps(req):
			return hasProAccess ? .stampPriced(cost: Int(req.cost)) : .proAndStamps(cost: Int(req.cost))
		}
	}

	private func isItemOwned(_ item: CPYCosmeticItem) -> Bool {
		let status = resolveStatus(for: item)
		return status == .owned || status == .equipped
	}

	private func makePreviewLayer(for item: CPYCosmeticItem) -> CPYShareCardRenderLayer? {
		let slot: CPYShareCardLayerSlot
		switch item.category {
		case .head:
			slot = .head
		case .scene:
			slot = .scene
		case .widgetFrame, .cardTheme:
			return nil
		}
		let input = CPYCosmeticLayerInput(slot: slot, assetRef: item.assetRef)
		return CPYStageAnchorLayout.renderLayers(stageId: state.stageId, layers: [input]).first
	}

	/// Maps a KMP ``CPYCosmeticCategory`` to its corresponding ``CPYStorefrontTab``.
	public static func mapTab(for category: CPYCosmeticCategory) -> CPYStorefrontTab {
		switch category {
		case .head: return .head
		case .scene: return .scene
		case .widgetFrame: return .widget
		case .cardTheme: return .card
		}
	}

	private static func requiredTier(for requirement: CPYCosmeticUnlockRequirement) -> CPYSubscriptionTier? {
		switch onEnum(of: requirement) {
		case let .tier(req):
			return req.tier
		case let .tierAndStamps(req):
			return req.tier
		case .default, .stamps:
			return nil
		}
	}

	private static func mapCardTheme(assetName: String, itemId: String) -> CPYShareCardTheme {
		let combined = "\(assetName) \(itemId)".lowercased()
		if combined.contains("onsen") { return .onsenNight }
		if combined.contains("sunset") || combined.contains("terracotta") { return .sunsetTerracotta }
		return .warmCream
	}

	private static func humanizedName(for itemId: String) -> String {
		itemId
			.split(whereSeparator: { $0 == "_" || $0 == "-" })
			.map { $0.prefix(1).uppercased() + $0.dropFirst() }
			.joined(separator: " ")
	}
}
