import UIKit

/// Base main-actor router providing standard UIKit navigation helpers.
@MainActor
open class CPYRouter<Controller: UIViewController>: CPYRouting {
	/// Weak reference to the hosting view controller performing navigation.
	public private(set) weak var viewController: Controller?

	/// Creates a router optionally attached to `viewController`.
	public init(viewController: Controller? = nil) {
		self.viewController = viewController
	}

	/// Binds this router weakly to `controller`.
	public func attach(to controller: Controller) {
		viewController = controller
	}

	/// Pushes `destination` onto the hosting view controller's navigation stack.
	public func push(_ destination: UIViewController, animated: Bool = true) {
		viewController?.navigationController?.pushViewController(destination, animated: animated)
	}

	/// Modally presents `destination` from the hosting view controller.
	public func present(_ destination: UIViewController, animated: Bool = true) {
		viewController?.present(destination, animated: animated)
	}

	/// Dismisses the currently presented view controller from the hosting view controller.
	public func dismiss(animated: Bool = true) {
		viewController?.dismiss(animated: animated)
	}

	/// Pops the top view controller from the hosting view controller's navigation stack.
	public func pop(animated: Bool = true) {
		viewController?.navigationController?.popViewController(animated: animated)
	}
}
