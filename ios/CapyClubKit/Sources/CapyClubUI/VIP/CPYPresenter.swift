import UIKit

/// Base class for VIP presenters holding a weak reference to the display object.
open class CPYPresenter<Display> {
	private weak var displayObject: AnyObject?

	/// Weakly retained display object receiving view models to render.
	public var viewController: Display? {
		get { displayObject as? Display }
		set { displayObject = newValue as AnyObject? }
	}

	/// Creates an unbound presenter.
	public init() {}
}
