import UIKit

/// Marker for plain value types crossing VIP boundaries.
public protocol CPYModel {}

/// View -> Interactor.
public protocol CPYBusinessLogic: AnyObject {}

/// Interactor -> Presenter.
public protocol CPYPresentationLogic: AnyObject {}

/// Presenter -> View.
public protocol CPYDisplayLogic: AnyObject {}

/// View -> Router.
public protocol CPYRoutingLogic: AnyObject {}

/// Scene navigation contract; implemented by `CPYRouter`.
public protocol CPYRouting: CPYRoutingLogic {
	associatedtype Controller: UIViewController
	var viewController: Controller? { get }
}
