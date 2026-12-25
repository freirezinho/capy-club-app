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
	func routeToProUnlocked(_ planKind: CPYPaywallPlanKind)
}

/// Host callbacks invoked by ``CPYPaywallRouter`` for navigation and unlock events.
public struct CPYPaywallRouterCallbacks {
	/// Optional override invoked on dismiss; when `nil`, the router dismisses the hosting view controller.
	public var onDismiss: (@MainActor () -> Void)?
	/// Invoked when the user taps Terms of Use.
	public var onOpenTerms: (@MainActor () -> Void)?
	/// Invoked when the user taps Privacy Policy.
	public var onOpenPrivacy: (@MainActor () -> Void)?
	/// Invoked when a purchase or restoration grants Pro access for a specific plan tier.
	public var onDidUnlockPlan: (@MainActor (CPYPaywallPlanKind) -> Void)?

	/// Creates a set of paywall router callbacks.
	public init(
		onDismiss: (@MainActor () -> Void)? = nil,
		onOpenTerms: (@MainActor () -> Void)? = nil,
		onOpenPrivacy: (@MainActor () -> Void)? = nil,
		onDidUnlockPlan: (@MainActor (CPYPaywallPlanKind) -> Void)? = nil
	) {
		self.onDismiss = onDismiss
		self.onOpenTerms = onOpenTerms
		self.onOpenPrivacy = onOpenPrivacy
		self.onDidUnlockPlan = onDidUnlockPlan
	}
}

/// Pure UI VIP router coordinating navigation for ``CPYPaywallViewController``.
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

	/// Invokes `callbacks.onDidUnlockPlan` with `planKind`.
	public func routeToProUnlocked(_ planKind: CPYPaywallPlanKind) {
		callbacks.onDidUnlockPlan?(planKind)
	}
}
