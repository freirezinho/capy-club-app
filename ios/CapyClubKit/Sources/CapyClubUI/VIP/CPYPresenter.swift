import UIKit

/// Base Presenter. Holds a weak reference to the view to avoid retain cycles
/// (View -> Interactor -> Presenter -> View).
open class CPYPresenter<Display> {
	private weak var displayObject: AnyObject?

	public var viewController: Display? {
		get { displayObject as? Display }
		set { displayObject = newValue as AnyObject? }
	}

	public init() {}
}
