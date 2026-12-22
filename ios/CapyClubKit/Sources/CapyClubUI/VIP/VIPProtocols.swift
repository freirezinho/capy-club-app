import UIKit

/// Marker for plain value types crossing VIP boundaries.
public protocol VIPModel {}

/// View -> Interactor.
public protocol BusinessLogic: AnyObject {}

/// Interactor -> Presenter.
public protocol PresentationLogic: AnyObject {}

/// Presenter -> View.
public protocol DisplayLogic: AnyObject {}

/// View -> Router.
public protocol RoutingLogic: AnyObject {}

/// Scene navigation contract; implemented by `BaseRouter`.
public protocol Routing: RoutingLogic {
	associatedtype Controller: UIViewController
	var viewController: Controller? { get }
}
