import Foundation

/// Storefront category tab displayed in the 4-tab segmented control.
public enum CPYStorefrontTab: Int, CaseIterable, Equatable, Sendable {
	/// Headwear and face accessories worn by the capybara.
	case head = 0
	/// Background scene environments rendered behind the capybara.
	case scene = 1
	/// Home-screen widget frame styles.
	case widget = 2
	/// Shareable 9:16 card visual themes.
	case card = 3

	/// Stable lowercase identifier emitted in analytics and paywall routing context.
	public var analyticsKey: String {
		switch self {
		case .head: return "head"
		case .scene: return "scene"
		case .widget: return "widget"
		case .card: return "card"
		}
	}

	/// Localization key for this tab's display title.
	public var titleKey: String {
		switch self {
		case .head: return CPYL10n.Key.storefrontTabHead
		case .scene: return CPYL10n.Key.storefrontTabScene
		case .widget: return CPYL10n.Key.storefrontTabWidget
		case .card: return CPYL10n.Key.storefrontTabCard
		}
	}
}

/// Availability and pricing status for a single storefront item.
public enum CPYStorefrontItemStatus: Equatable, Sendable {
	/// Owned and currently equipped in its category slot.
	case equipped
	/// Owned by the user and available to equip immediately.
	case owned
	/// Locked behind a Club Stamps redemption cost.
	case stampPriced(cost: Int)
	/// Locked behind an active Pro Pass subscription.
	case proLocked
	/// Locked behind both an active Pro Pass subscription and a Club Stamps cost.
	case proAndStamps(cost: Int)
}

/// Badge style category rendered inside a storefront grid cell.
public enum CPYStorefrontBadgeKind: Equatable, Sendable {
	/// Solid accent pill indicating the item is currently equipped.
	case equipped
	/// Neutral subtle pill indicating the user owns the item.
	case owned
	/// Club Stamps cost pill indicating stamp redemption is available.
	case stamps
	/// Locked Pro Pass pill routing to the paywall on tap.
	case proLocked
}

/// Banner slot displayed at the top of the storefront (reserved for Pro-expiry notifications).
public enum CPYStorefrontBanner: Equatable, Sendable {
	/// No banner is currently displayed.
	case none
	/// The user's Pro Pass subscription has expired.
	case proExpired
}

/// Context passed when routing from a Pro-locked storefront item to the paywall.
public struct CPYStorefrontPaywallTrigger: CPYModel, Equatable {
	/// Analytics identifier of the originating storefront tab.
	public let sourceTab: String
	/// Stable catalog identifier of the Pro-locked item that was tapped.
	public let sourceItemId: String

	/// Creates a storefront paywall trigger payload.
	public init(sourceTab: String, sourceItemId: String) {
		self.sourceTab = sourceTab
		self.sourceItemId = sourceItemId
	}
}

/// Request payload forwarded when a user taps a stamp-priced item to begin redemption confirmation.
public struct CPYStorefrontStampRedemptionRequest: CPYModel, Equatable {
	/// Stable catalog identifier of the item requested for redemption.
	public let itemId: String
	/// Storefront tab containing the requested item.
	public let tab: CPYStorefrontTab
	/// Number of Club Stamps required to redeem the item.
	public let stampCost: Int

	/// Creates a stamp redemption request payload.
	public init(itemId: String, tab: CPYStorefrontTab, stampCost: Int) {
		self.itemId = itemId
		self.tab = tab
		self.stampCost = stampCost
	}
}

/// Pure UI input describing a single cosmetic item in the storefront catalog.
public struct CPYStorefrontItemInput: CPYModel, Equatable {
	/// Stable catalog identifier of the cosmetic item.
	public let id: String
	/// Storefront tab category to which this item belongs.
	public let tab: CPYStorefrontTab
	/// Human-readable item title displayed inside the grid cell and preview caption.
	public let displayName: String
	/// Bundled or procedural vector asset identifier for preview rendering.
	public let assetName: String
	/// Ownership, equipped, or lock status derived from user state and entitlements.
	public let status: CPYStorefrontItemStatus
	/// Optional pre-resolved `StageAnchor` render layer for head or scene items.
	public let previewLayer: CPYShareCardRenderLayer?
	/// Optional share card theme applied when previewing a Card tab item.
	public let cardTheme: CPYShareCardTheme?

	/// Creates a pure UI storefront item input.
	public init(
		id: String,
		tab: CPYStorefrontTab,
		displayName: String,
		assetName: String,
		status: CPYStorefrontItemStatus,
		previewLayer: CPYShareCardRenderLayer? = nil,
		cardTheme: CPYShareCardTheme? = nil
	) {
		self.id = id
		self.tab = tab
		self.displayName = displayName
		self.assetName = assetName
		self.status = status
		self.previewLayer = previewLayer
		self.cardTheme = cardTheme
	}
}

/// Unformatted pure UI state forwarded from the interactor to ``CPYStorefrontPresenter``.
public struct CPYStorefrontState: CPYModel, Equatable {
	/// Currently active storefront category tab.
	public var selectedTab: CPYStorefrontTab
	/// Catalog identifier of the item currently previewed on the live stage, if any.
	public var selectedItemId: String?
	/// User's current Club Stamps balance.
	public var stampBalance: Int
	/// Current capybara evolution stage identifier (`"1"`, `"2"`, `"3A"`, or `"3B"`).
	public var stageId: String
	/// All storefront catalog items with resolved availability statuses.
	public var items: [CPYStorefrontItemInput]
	/// Active top banner state (hook for Pro-expiry banner).
	public var banner: CPYStorefrontBanner
	/// Optional custom banner message overriding the localized default.
	public var bannerMessage: String?

	/// Creates a storefront state snapshot.
	public init(
		selectedTab: CPYStorefrontTab = .head,
		selectedItemId: String? = nil,
		stampBalance: Int = 0,
		stageId: String = "1",
		items: [CPYStorefrontItemInput] = [],
		banner: CPYStorefrontBanner = .none,
		bannerMessage: String? = nil
	) {
		self.selectedTab = selectedTab
		self.selectedItemId = selectedItemId
		self.stampBalance = stampBalance
		self.stageId = stageId
		self.items = items
		self.banner = banner
		self.bannerMessage = bannerMessage
	}
}

/// Display model for a single category segment in the 4-tab control.
public struct CPYStorefrontTabDisplayModel: CPYModel, Equatable {
	/// Category tab represented by this segment.
	public let tab: CPYStorefrontTab
	/// Localized segment title.
	public let title: String

	/// Creates a tab display model.
	public init(tab: CPYStorefrontTab, title: String) {
		self.tab = tab
		self.title = title
	}
}

/// Display model for a single cosmetic item tile in the storefront grid.
public struct CPYStorefrontItemDisplayModel: CPYModel, Equatable {
	/// Stable catalog identifier of the item.
	public let id: String
	/// Category tab containing this item.
	public let tab: CPYStorefrontTab
	/// Display title shown below the item thumbnail.
	public let title: String
	/// Asset identifier routed to procedural artwork rendering.
	public let assetName: String
	/// Optional share card theme preview swatch for Card tab tiles.
	public let cardTheme: CPYShareCardTheme?
	/// Localized status badge text.
	public let badgeText: String
	/// Visual badge category styling.
	public let badgeKind: CPYStorefrontBadgeKind
	/// Whether this item is currently selected for live preview.
	public let isSelected: Bool
	/// Whether this item is currently equipped.
	public let isEquipped: Bool
	/// Whether this item requires Pro Pass to unlock.
	public let isProLocked: Bool
	/// Optional stamp redemption cost when priced in Club Stamps.
	public let stampCost: Int?
	/// VoiceOver accessibility label combining item title and status.
	public let accessibilityLabel: String

	/// Creates a display model for a storefront grid cell.
	public init(
		id: String,
		tab: CPYStorefrontTab,
		title: String,
		assetName: String,
		cardTheme: CPYShareCardTheme? = nil,
		badgeText: String,
		badgeKind: CPYStorefrontBadgeKind,
		isSelected: Bool,
		isEquipped: Bool,
		isProLocked: Bool,
		stampCost: Int? = nil,
		accessibilityLabel: String
	) {
		self.id = id
		self.tab = tab
		self.title = title
		self.assetName = assetName
		self.cardTheme = cardTheme
		self.badgeText = badgeText
		self.badgeKind = badgeKind
		self.isSelected = isSelected
		self.isEquipped = isEquipped
		self.isProLocked = isProLocked
		self.stampCost = stampCost
		self.accessibilityLabel = accessibilityLabel
	}
}

/// Complete display view model rendered by ``CPYStorefrontViewController``.
public struct CPYStorefrontViewModel: CPYModel, Equatable {
	/// Localized navigation header title.
	public let title: String
	/// Formatted Club Stamps balance string displayed in the top pill.
	public let stampBalanceText: String
	/// VoiceOver accessibility label for the Club Stamps balance pill.
	public let stampBalanceAccessibilityLabel: String
	/// Ordered list of the 4 category tab display models.
	public let tabs: [CPYStorefrontTabDisplayModel]
	/// Currently active category tab.
	public let selectedTab: CPYStorefrontTab
	/// Evolution stage identifier rendered by the live preview silhouette.
	public let stageId: String
	/// Resolved `StageAnchor` render layers composited onto the live preview stage.
	public let previewLayers: [CPYShareCardRenderLayer]
	/// Card color theme driving the live preview stage palette.
	public let previewCardTheme: CPYShareCardTheme
	/// Whether the live preview stage renders an accented widget frame border.
	public let showsWidgetFrameHighlight: Bool
	/// Localized caption describing the currently previewed item.
	public let previewCaption: String
	/// Filtered grid item display models for ``selectedTab``.
	public let items: [CPYStorefrontItemDisplayModel]
	/// Localized empty state message displayed when ``items`` is empty.
	public let emptyMessage: String
	/// Active banner kind displayed above the live preview stage.
	public let banner: CPYStorefrontBanner
	/// Localized banner message corresponding to ``banner``, or `nil` when hidden.
	public let bannerMessage: String?
	/// Title for the equip button beneath the live preview stage.
	public let equipButtonTitle: String
	/// Whether the equip button should be visible for the currently previewed item.
	public let isEquipButtonVisible: Bool
	/// Whether the equip button is currently interactive.
	public let isEquipButtonEnabled: Bool

	/// Creates a complete storefront view model.
	public init(
		title: String,
		stampBalanceText: String,
		stampBalanceAccessibilityLabel: String,
		tabs: [CPYStorefrontTabDisplayModel],
		selectedTab: CPYStorefrontTab,
		stageId: String,
		previewLayers: [CPYShareCardRenderLayer],
		previewCardTheme: CPYShareCardTheme,
		showsWidgetFrameHighlight: Bool,
		previewCaption: String,
		items: [CPYStorefrontItemDisplayModel],
		emptyMessage: String,
		banner: CPYStorefrontBanner,
		bannerMessage: String?,
		equipButtonTitle: String,
		isEquipButtonVisible: Bool,
		isEquipButtonEnabled: Bool
	) {
		self.title = title
		self.stampBalanceText = stampBalanceText
		self.stampBalanceAccessibilityLabel = stampBalanceAccessibilityLabel
		self.tabs = tabs
		self.selectedTab = selectedTab
		self.stageId = stageId
		self.previewLayers = previewLayers
		self.previewCardTheme = previewCardTheme
		self.showsWidgetFrameHighlight = showsWidgetFrameHighlight
		self.previewCaption = previewCaption
		self.items = items
		self.emptyMessage = emptyMessage
		self.banner = banner
		self.bannerMessage = bannerMessage
		self.equipButtonTitle = equipButtonTitle
		self.isEquipButtonVisible = isEquipButtonVisible
		self.isEquipButtonEnabled = isEquipButtonEnabled
	}
}

/// Business logic contract consumed by ``CPYStorefrontViewController``.
@MainActor
public protocol CPYStorefrontBusinessLogic: CPYBusinessLogic {
	/// Loads the initial storefront state and renders the default category tab.
	func loadStorefront()
	/// Switches the active storefront category tab and filters the item grid.
	func selectTab(_ tab: CPYStorefrontTab)
	/// Previews `itemId` live on the stage, emits analytics, and triggers lock or redemption hooks when needed.
	func selectItem(itemId: String)
	/// Equips the currently previewed item when owned and not yet equipped.
	func equipSelectedItem()
	/// Directly equips `itemId` when owned by the user.
	func equipItem(itemId: String)
	/// Updates the top banner slot (used by the Pro-expiry banner integration).
	func setBanner(_ banner: CPYStorefrontBanner, message: String?)
}

/// Presentation contract transforming storefront state into localized view models and routing signals.
@MainActor
public protocol CPYStorefrontPresentationLogic: CPYPresentationLogic {
	/// Formats and delivers `state` to the display view controller.
	func present(state: CPYStorefrontState)
	/// Requests navigation to the Pro paywall with originating storefront context.
	func presentPaywall(_ trigger: CPYStorefrontPaywallTrigger)
	/// Requests presentation of the stamp redemption confirmation sheet.
	func presentStampRedemption(_ request: CPYStorefrontStampRedemptionRequest)
}

/// Main-actor display contract implemented by ``CPYStorefrontViewController``.
@MainActor
public protocol CPYStorefrontDisplayLogic: CPYDisplayLogic {
	/// Renders `viewModel` on screen.
	func display(_ viewModel: CPYStorefrontViewModel)
	/// Routes presentation of the Pro paywall for a locked item.
	func displayPaywall(_ trigger: CPYStorefrontPaywallTrigger)
	/// Routes presentation of the stamp redemption confirmation sheet.
	func displayStampRedemption(_ request: CPYStorefrontStampRedemptionRequest)
}
