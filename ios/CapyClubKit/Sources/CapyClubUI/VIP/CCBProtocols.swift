import UIKit

/// Marker for plain value types crossing VIP boundaries.
public protocol CCBModel {}

/// View -> Interactor.
public protocol CCBBusinessLogic: AnyObject {}

/// Interactor -> Presenter.
public protocol CCBPresentationLogic: AnyObject {}

/// Presenter -> View.
public protocol CCBDisplayLogic: AnyObject {}

/// View -> Router.
public protocol CCBRoutingLogic: AnyObject {}

/// Scene navigation contract; implemented by `CCBRouter`.
public protocol CCBRouting: CCBRoutingLogic {
	associatedtype Controller: UIViewController
	var viewController: Controller? { get }
}
