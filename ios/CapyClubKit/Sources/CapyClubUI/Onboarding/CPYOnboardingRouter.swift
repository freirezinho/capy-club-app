import Foundation
import UIKit

/// Routing contract for the 3-step onboarding VIP scene.
@MainActor
public protocol CPYOnboardingRoutingLogic: CPYRoutingLogic {
	/// Notifies the host that onboarding finished with `completion`.
	func routeToCompleted(_ completion: CPYOnboardingCompletion)
}

/// Host callbacks invoked by ``CPYOnboardingRouter``.
public struct CPYOnboardingRouterCallbacks {
	/// Invoked when onboarding completes with the final mascot name, goal, and Health status.
	public var onCompleted: (@MainActor (CPYOnboardingCompletion) -> Void)?

	/// Creates a set of onboarding router callbacks.
	public init(onCompleted: (@MainActor (CPYOnboardingCompletion) -> Void)? = nil) {
		self.onCompleted = onCompleted
	}
}

/// Pure UI VIP router coordinating exit navigation for ``CPYOnboardingViewController``.
@MainActor
public final class CPYOnboardingRouter: CPYRouter<CPYOnboardingViewController>, CPYOnboardingRoutingLogic {
	/// Navigation and completion callbacks registered by the caller.
	public var callbacks: CPYOnboardingRouterCallbacks

	/// Creates an onboarding router with optional `callbacks`.
	public init(
		viewController: CPYOnboardingViewController? = nil,
		callbacks: CPYOnboardingRouterCallbacks = CPYOnboardingRouterCallbacks()
	) {
		self.callbacks = callbacks
		super.init(viewController: viewController)
	}

	/// Invokes `callbacks.onCompleted`, falling back to dismissing the hosting view controller.
	public func routeToCompleted(_ completion: CPYOnboardingCompletion) {
		if let onCompleted = callbacks.onCompleted {
			onCompleted(completion)
		} else {
			dismiss(animated: !CPYMotion.isReduceMotionEnabled)
		}
	}
}
