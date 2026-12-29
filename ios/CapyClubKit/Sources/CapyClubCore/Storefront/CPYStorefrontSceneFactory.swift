import CapyClubShared
import CapyClubUI
import Foundation

/// Assembles the complete storefront VIP scene connecting ``CapyClubCore`` logic to ``CapyClubUI`` views.
@MainActor
public enum CPYStorefrontSceneFactory {
	/// Builds a ``CPYStorefrontViewController`` wired with ``CPYStorefrontInteractor``,
	/// ``CPYStorefrontPresenter``, and ``CPYStorefrontRouter``.
	public static func makeViewController(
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
		callbacks: CPYStorefrontRouterCallbacks = CPYStorefrontRouterCallbacks(),
		onEquipItem: (@MainActor (CPYCosmeticCategory, String) -> Void)? = nil,
		locale: Locale? = nil,
		autoLoad: Bool = true
	) -> CPYStorefrontViewController {
		let controller = CPYStorefrontViewController(autoLoadOnViewDidLoad: autoLoad)
		let presenter = CPYStorefrontPresenter(locale: locale)
		let interactor = CPYStorefrontInteractor(
			catalogItems: catalogItems,
			itemNames: itemNames,
			unlockedItemIds: unlockedItemIds,
			equippedItemIds: equippedItemIds,
			stampBalance: stampBalance,
			stageId: stageId,
			hasProAccess: hasProAccess,
			initialTab: initialTab,
			subscriptionProvider: subscriptionProvider,
			analytics: analytics,
			onEquipItem: onEquipItem,
			presenter: presenter
		)
		let router = CPYStorefrontRouter(callbacks: callbacks)

		presenter.viewController = controller
		router.attach(to: controller)
		controller.interactor = interactor
		controller.router = router
		return controller
	}
}
