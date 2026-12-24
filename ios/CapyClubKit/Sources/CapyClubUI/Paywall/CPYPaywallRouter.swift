import Foundation
import UIKit

/// Routing contract for the paywall VIP scene.
@MainActor
public protocol CPYPaywallRoutingLogic: CPYRoutingLogic {
	/// Dismisses the paywall scene.
	func routeToDismiss()
	/// Opens the Terms of Use destination.
	func routeToTerms()
	/// Opens the Privacy Policy destination.
	func routeToPrivacy()
	/// Notifies the host that Pro access was unlocked via purchase or restoration.
	func routeToProUnlocked(_ entitlement: CPYEntitlementState)
}

/// Host callbacks invoked by ``CPYPaywallRouter`` for navigation and unlock events.
public struct CPYPaywallRouterCallbacks {
	/// Optional override invoked on dismiss; when `nil`, the router dismisses the hosting view controller.
	public var onDismiss: (@MainActor () -> Void)?
	/// Invoked when the user taps Terms of Use.
	public var onOpenTerms: (@MainActor () -> Void)?
	/// Invoked when the user taps Privacy Policy.
	public var onOpenPrivacy: (@MainActor () -> Void)?
	/// Invoked when a purchase or restoration grants Pro access.
	public var onDidUnlockPro: (@MainActor (CPYEntitlementState) -> Void)?

	/// Creates a set of paywall router callbacks.
	public init(
		onDismiss: (@MainActor () -> Void)? = nil,
		onOpenTerms: (@MainActor () -> Void)? = nil,
		onOpenPrivacy: (@MainActor () -> Void)? = nil,
		onDidUnlockPro: (@MainActor (CPYEntitlementState) -> Void)? = nil
	) {
		self.onDismiss = onDismiss
		self.onOpenTerms = onOpenTerms
		self.onOpenPrivacy = onOpenPrivacy
		self.onDidUnlockPro = onDidUnlockPro
	}
}

/// VIP router assembling and coordinating navigation for ``CPYPaywallViewController``.
@MainActor
public final class CPYPaywallRouter: CPYRouter<CPYPaywallViewController>, CPYPaywallRoutingLogic {
	/// Navigation and completion callbacks registered by the caller.
	public var callbacks: CPYPaywallRouterCallbacks

	/// Creates a paywall router with optional `callbacks`.
	public init(
		viewController: CPYPaywallViewController? = nil,
		callbacks: CPYPaywallRouterCallbacks = CPYPaywallRouterCallbacks()
	) {
		self.callbacks = callbacks
		super.init(viewController: viewController)
	}

	/// Assembles a complete paywall VIP scene wired with its interactor, presenter, and router.
	public static func build(
		context: CPYPaywallContext,
		subscriptionProvider: CPYSubscriptionProvider,
		notificationScheduler: CPYNotificationScheduling = CPYNotificationScheduler(),
		analytics: CPYPaywallAnalyticsTracking = CPYNoOpPaywallAnalytics(),
		callbacks: CPYPaywallRouterCallbacks = CPYPaywallRouterCallbacks(),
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

	/// Dismisses the paywall, preferring `callbacks.onDismiss` when supplied.
	public func routeToDismiss() {
		if let onDismiss = callbacks.onDismiss {
			onDismiss()
		} else {
			dismiss(animated: !CPYMotion.isReduceMotionEnabled)
		}
	}

	/// Invokes `callbacks.onOpenTerms`.
	public func routeToTerms() {
		callbacks.onOpenTerms?()
	}

	/// Invokes `callbacks.onOpenPrivacy`.
	public func routeToPrivacy() {
		callbacks.onOpenPrivacy?()
	}

	/// Invokes `callbacks.onDidUnlockPro` with `entitlement`.
	public func routeToProUnlocked(_ entitlement: CPYEntitlementState) {
		callbacks.onDidUnlockPro?(entitlement)
	}
}
