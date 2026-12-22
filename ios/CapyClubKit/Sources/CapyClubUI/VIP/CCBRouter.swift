import UIKit

/// Base Router. Holds a weak reference to the scene's view controller.
open class CCBRouter<Controller: UIViewController>: CCBRouting {
	public private(set) weak var viewController: Controller?

	public init(viewController: Controller? = nil) {
		self.viewController = viewController
	}

	public func attach(to controller: Controller) {
		viewController = controller
	}

	public func push(_ destination: UIViewController, animated: Bool = true) {
		viewController?.navigationController?.pushViewController(destination, animated: animated)
	}

	public func present(_ destination: UIViewController, animated: Bool = true) {
		viewController?.present(destination, animated: animated)
	}

	public func dismiss(animated: Bool = true) {
		viewController?.dismiss(animated: animated)
	}

	public func pop(animated: Bool = true) {
		viewController?.navigationController?.popViewController(animated: animated)
	}
}
