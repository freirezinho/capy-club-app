import UIKit

public protocol CPYModel: Sendable {}

public protocol CPYBusinessLogic: AnyObject {}

public protocol CPYPresentationLogic: AnyObject {}

@MainActor
public protocol CPYDisplayLogic: AnyObject {}

@MainActor
public protocol CPYRoutingLogic: AnyObject {}

@MainActor
public protocol CPYRouting: CPYRoutingLogic {
	associatedtype Controller: UIViewController
	var viewController: Controller? { get }
}
