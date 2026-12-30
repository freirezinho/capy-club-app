import Foundation

/// VIP presenter formatting localized storefront tabs, badges, stamp balance, and live preview state.
@MainActor
public final class CPYStorefrontPresenter:
	CPYPresenter<CPYStorefrontDisplayLogic>,
	CPYStorefrontPresentationLogic {
	/// Optional locale override used for deterministic localization in snapshots and tests.
	public let locale: Locale?

	/// Creates a storefront presenter with an optional explicit `locale`.
	public init(locale: Locale? = nil) {
		self.locale = locale
		super.init()
	}

	/// Formats `state` into a localized ``CPYStorefrontViewModel`` and forwards it to the view controller.
	public func present(state: CPYStorefrontState) {
		viewController?.display(makeViewModel(from: state))
	}

	/// Forwards a Pro-locked item paywall trigger to the view controller.
	public func presentPaywall(_ trigger: CPYStorefrontPaywallTrigger) {
		viewController?.displayPaywall(trigger)
	}

	/// Forwards a stamp redemption request to the view controller.
	public func presentStampRedemption(_ request: CPYStorefrontStampRedemptionRequest) {
		viewController?.displayStampRedemption(request)
	}

	/// Pure formatting helper converting `state` into a ``CPYStorefrontViewModel``.
	public func makeViewModel(from state: CPYStorefrontState) -> CPYStorefrontViewModel {
		let tabs = CPYStorefrontTab.allCases.map { tab in
			CPYStorefrontTabDisplayModel(tab: tab, title: tr(tab.titleKey))
		}
		let filteredItems = state.items.filter { $0.tab == state.selectedTab }
		let selectedItem = resolveSelectedItem(from: state)
		let itemModels = filteredItems.map { item in
			makeItemDisplayModel(item, isSelected: item.id == selectedItem?.id)
		}

		let previewLayers = resolvePreviewLayers(from: state, selectedItem: selectedItem)
		let previewTheme = resolvePreviewTheme(from: state, selectedItem: selectedItem)
		let showsWidgetHighlight = state.selectedTab == .widget && selectedItem != nil
		let previewCaption: String
		if let selectedItem {
			previewCaption = tr(CPYL10n.Key.storefrontPreviewCaptionFormat, selectedItem.displayName)
		} else {
			previewCaption = tr(CPYL10n.Key.storefrontPreviewDefaultCaption)
		}

		let equipState = resolveEquipButtonState(for: selectedItem)
		let bannerMessage = resolveBannerMessage(for: state.banner, customMessage: state.bannerMessage)

		return CPYStorefrontViewModel(
			title: tr(CPYL10n.Key.storefrontTitle),
			stampBalanceText: tr(CPYL10n.Key.storefrontStampBalanceFormat, state.stampBalance),
			stampBalanceAccessibilityLabel: tr(CPYL10n.Key.storefrontStampBalanceA11yFormat, state.stampBalance),
			tabs: tabs,
			selectedTab: state.selectedTab,
			stageId: state.stageId,
			previewLayers: previewLayers,
			previewCardTheme: previewTheme,
			showsWidgetFrameHighlight: showsWidgetHighlight,
			previewCaption: previewCaption,
			items: itemModels,
			emptyMessage: tr(CPYL10n.Key.storefrontEmptyCategory),
			banner: state.banner,
			bannerMessage: bannerMessage,
			equipButtonTitle: equipState.title,
			isEquipButtonVisible: equipState.isVisible,
			isEquipButtonEnabled: equipState.isEnabled
		)
	}

	private func makeItemDisplayModel(
		_ item: CPYStorefrontItemInput,
		isSelected: Bool
	) -> CPYStorefrontItemDisplayModel {
		let badge = resolveBadge(for: item.status)
		return CPYStorefrontItemDisplayModel(
			id: item.id,
			tab: item.tab,
			title: item.displayName,
			assetName: item.assetName,
			cardTheme: item.cardTheme,
			badgeText: badge.text,
			badgeKind: badge.kind,
			isSelected: isSelected,
			isEquipped: item.status == .equipped,
			isProLocked: badge.isProLocked,
			stampCost: badge.stampCost,
			accessibilityLabel: "\(item.displayName), \(badge.text)"
		)
	}

	private struct BadgeResolution {
		let text: String
		let kind: CPYStorefrontBadgeKind
		let isProLocked: Bool
		let stampCost: Int?
	}

	private struct EquipButtonState {
		let title: String
		let isVisible: Bool
		let isEnabled: Bool
	}

	private func resolveBadge(for status: CPYStorefrontItemStatus) -> BadgeResolution {
		switch status {
		case .equipped:
			return BadgeResolution(
				text: tr(CPYL10n.Key.storefrontBadgeEquipped),
				kind: .equipped,
				isProLocked: false,
				stampCost: nil
			)
		case .owned:
			return BadgeResolution(text: tr(CPYL10n.Key.storefrontBadgeOwned), kind: .owned, isProLocked: false, stampCost: nil)
		case let .stampPriced(cost):
			return BadgeResolution(
				text: tr(CPYL10n.Key.storefrontBadgeStampsFormat, cost),
				kind: .stamps,
				isProLocked: false,
				stampCost: cost
			)
		case .proLocked:
			return BadgeResolution(text: tr(CPYL10n.Key.storefrontBadgePro), kind: .proLocked, isProLocked: true, stampCost: nil)
		case let .proAndStamps(cost):
			return BadgeResolution(
				text: tr(CPYL10n.Key.storefrontBadgePro),
				kind: .proLocked,
				isProLocked: true,
				stampCost: cost
			)
		}
	}

	private func resolveSelectedItem(from state: CPYStorefrontState) -> CPYStorefrontItemInput? {
		guard let selectedId = state.selectedItemId else { return nil }
		return state.items.first { $0.id == selectedId }
	}

	private func resolvePreviewLayers(
		from state: CPYStorefrontState,
		selectedItem: CPYStorefrontItemInput?
	) -> [CPYShareCardRenderLayer] {
		var layersBySlot: [CPYShareCardLayerSlot: CPYShareCardRenderLayer] = [:]
		for item in state.items where item.status == .equipped {
			if let layer = item.previewLayer {
				layersBySlot[layer.slot] = layer
			}
		}
		if let previewLayer = selectedItem?.previewLayer {
			layersBySlot[previewLayer.slot] = previewLayer
		}
		return layersBySlot.values.sorted { lhs, rhs in
			if lhs.zIndex != rhs.zIndex { return lhs.zIndex < rhs.zIndex }
			return lhs.itemId < rhs.itemId
		}
	}

	private func resolvePreviewTheme(
		from state: CPYStorefrontState,
		selectedItem: CPYStorefrontItemInput?
	) -> CPYShareCardTheme {
		if let previewTheme = selectedItem?.cardTheme {
			return previewTheme
		}
		if let equippedTheme = state.items.first(where: { $0.tab == .card && $0.status == .equipped })?.cardTheme {
			return equippedTheme
		}
		return .warmCream
	}

	private func resolveEquipButtonState(for selectedItem: CPYStorefrontItemInput?) -> EquipButtonState {
		guard let selectedItem else {
			return EquipButtonState(title: tr(CPYL10n.Key.storefrontActionEquip), isVisible: false, isEnabled: false)
		}
		switch selectedItem.status {
		case .owned:
			return EquipButtonState(title: tr(CPYL10n.Key.storefrontActionEquip), isVisible: true, isEnabled: true)
		case .equipped:
			return EquipButtonState(title: tr(CPYL10n.Key.storefrontActionEquipped), isVisible: true, isEnabled: false)
		case .stampPriced, .proLocked, .proAndStamps:
			return EquipButtonState(title: tr(CPYL10n.Key.storefrontActionEquip), isVisible: false, isEnabled: false)
		}
	}

	private func resolveBannerMessage(for banner: CPYStorefrontBanner, customMessage: String?) -> String? {
		switch banner {
		case .none:
			return nil
		case .proExpired:
			if let custom = customMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
				return custom
			}
			return tr(CPYL10n.Key.storefrontBannerProExpired)
		}
	}

	private func tr(_ key: String) -> String {
		CPYL10n.tr(key, locale: locale)
	}

	private func tr(_ key: String, _ args: CVarArg...) -> String {
		String(format: CPYL10n.tr(key, locale: locale), locale: locale ?? .current, arguments: args)
	}
}
