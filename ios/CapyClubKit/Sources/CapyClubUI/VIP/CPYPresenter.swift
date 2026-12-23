import UIKit

open class CPYPresenter<Display> {
	private weak var displayObject: AnyObject?

	public var viewController: Display? {
		get { displayObject as? Display }
		set { displayObject = newValue as AnyObject? }
	}

	public init() {}
}
