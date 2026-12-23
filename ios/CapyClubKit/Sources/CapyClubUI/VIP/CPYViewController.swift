import UIKit

/// Base view controller for programmatic VIP scenes with interactor and router slots.
open class CPYViewController<Interactor, Router>: UIViewController {
	/// Scene interactor handling user actions and business logic.
	public var interactor: Interactor?
	/// Scene router performing navigation transitions.
	public var router: Router?

	/// Creates a programmatic view controller without a nib or storyboard.
	public init() {
		super.init(nibName: nil, bundle: nil)
	}

	/// Unavailable because VIP scenes are constructed in code.
	@available(*, unavailable)
	public required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build scenes in code")
	}

	/// Sets the root view background to `UIColor.cpy.background`.
	open override func viewDidLoad() {
		super.viewDidLoad()
		view.backgroundColor = UIColor.cpy.background
	}
}
