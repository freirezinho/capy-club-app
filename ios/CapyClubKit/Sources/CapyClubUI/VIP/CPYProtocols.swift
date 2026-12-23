import UIKit

/// Immutable data payload passed between VIP scene layers.
public protocol CPYModel: Sendable {}

/// Scene interactor contract handling domain work and forwarding results to a presenter.
public protocol CPYBusinessLogic: AnyObject {}

/// Scene presenter contract transforming responses into display view models.
public protocol CPYPresentationLogic: AnyObject {}

/// Main-actor display contract implemented by a scene's view controller.
@MainActor
public protocol CPYDisplayLogic: AnyObject {}

/// Main-actor navigation contract implemented by a scene's router.
@MainActor
public protocol CPYRoutingLogic: AnyObject {}

/// Router bound to a specific `UIViewController` subtype.
@MainActor
public protocol CPYRouting: CPYRoutingLogic {
	/// Concrete view controller type managed by this router.
	associatedtype Controller: UIViewController
	/// Weak reference to the hosting view controller driving navigation.
	var viewController: Controller? { get }
}
