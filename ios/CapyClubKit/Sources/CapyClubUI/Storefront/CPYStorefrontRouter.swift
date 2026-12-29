import Foundation
import UIKit

/// Routing contract for the Vitrine storefront VIP scene.
@MainActor
public protocol CPYStorefrontRoutingLogic: CPYRoutingLogic {
	/// Routes to the Pro paywall with originating storefront tab and item context.
	func routeToPaywall(_ trigger: CPYStorefrontPaywallTrigger)
	/// Routes to the stamp redemption confirmation sheet hook.
	func routeToStampRedemption(_ request: CPYStorefrontStampRedemptionRequest)
	/// Dismisses the storefront scene.
	func routeToDismiss()
}

/// Host callbacks invoked by ``CPYStorefrontRouter`` for paywall, stamp redemption, and dismissal hooks.
public struct CPYStorefrontRouterCallbacks {
	/// Invoked when the user taps a Pro-locked item, carrying a ready-to-use ``CPYPaywallContext``.
	public var onOpenPaywall: (@MainActor (CPYPaywallContext) -> Void)?
	/// Invoked when the user taps a stamp-priced item to trigger the 2-step confirmation sheet.
	public var onRequestStampRedemption: (@MainActor (CPYStorefrontStampRedemptionRequest) -> Void)?
	/// Optional override invoked when dismissing the storefront.
	public var onDismiss: (@MainActor () -> Void)?

	/// Creates a set of storefront router callbacks.
	public init(
		onOpenPaywall: (@MainActor (CPYPaywallContext) -> Void)? = nil,
		onRequestStampRedemption: (@MainActor (CPYStorefrontStampRedemptionRequest) -> Void)? = nil,
		onDismiss: (@MainActor () -> Void)? = nil
	) {
		self.onOpenPaywall = onOpenPaywall
		self.onRequestStampRedemption = onRequestStampRedemption
		self.onDismiss = onDismiss
	}
}

/// Pure UI VIP router coordinating navigation hooks for ``CPYStorefrontViewController``.
@MainActor
public final class CPYStorefrontRouter: CPYRouter<CPYStorefrontViewController>, CPYStorefrontRoutingLogic {
	/// Navigation hooks registered by the host coordinator.
	public var callbacks: CPYStorefrontRouterCallbacks

	/// Creates a storefront router with optional `callbacks`.
	public init(
		viewController: CPYStorefrontViewController? = nil,
		callbacks: CPYStorefrontRouterCallbacks = CPYStorefrontRouterCallbacks()
	) {
		self.callbacks = callbacks
		super.init(viewController: viewController)
	}

	/// Builds a ``CPYPaywallContext`` anchored to the tapped storefront tab and item and invokes `onOpenPaywall`.
	public func routeToPaywall(_ trigger: CPYStorefrontPaywallTrigger) {
		let context = CPYPaywallContext(
			triggerSource: "storefront",
			sourceTab: trigger.sourceTab,
			sourceItemId: trigger.sourceItemId
		)
		callbacks.onOpenPaywall?(context)
	}

	/// Invokes `callbacks.onRequestStampRedemption` with `request`.
	public func routeToStampRedemption(_ request: CPYStorefrontStampRedemptionRequest) {
		callbacks.onRequestStampRedemption?(request)
	}

	/// Dismisses the storefront, preferring `callbacks.onDismiss` when supplied.
	public func routeToDismiss() {
		if let onDismiss = callbacks.onDismiss {
			onDismiss()
		} else {
			dismiss(animated: !CPYMotion.isReduceMotionEnabled)
		}
	}
}
