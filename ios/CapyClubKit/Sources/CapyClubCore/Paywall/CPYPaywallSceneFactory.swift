import CapyClubShared
import CapyClubUI
import Foundation

/// Assembles the complete paywall VIP scene connecting ``CapyClubCore`` logic to ``CapyClubUI`` views.
@MainActor
public enum CPYPaywallSceneFactory {
	/// Builds a ``CPYPaywallViewController`` wired with ``CPYPaywallInteractor``,
	/// ``CPYPaywallPresenter``, and ``CPYPaywallRouter``.
	public static func makeViewController(
		context: CPYPaywallContext,
		subscriptionProvider: CPYSubscriptionProvider,
		notificationScheduler: CPYNotificationScheduler = CPYNotificationScheduler(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		callbacks: CPYPaywallRouterCallbacks = CPYPaywallRouterCallbacks(),
		onDidUnlockPro: (@MainActor (CPYEntitlementState) -> Void)? = nil,
		locale: Locale? = nil,
		now: @escaping @Sendable () -> Date = { Date() },
		autoLoad: Bool = true
	) -> CPYPaywallViewController {
		let controller = CPYPaywallViewController(autoLoadOnViewDidLoad: autoLoad)
		let presenter = CPYPaywallPresenter(locale: locale)
		let interactor = CPYPaywallInteractor(
			context: context,
			subscriptionProvider: subscriptionProvider,
			notificationScheduler: notificationScheduler,
			analytics: analytics,
			onDidUnlockPro: onDidUnlockPro,
			locale: locale,
			now: now,
			presenter: presenter
		)
		let router = CPYPaywallRouter(callbacks: callbacks)

		presenter.viewController = controller
		router.attach(to: controller)
		controller.interactor = interactor
		controller.router = router
		return controller
	}
}
