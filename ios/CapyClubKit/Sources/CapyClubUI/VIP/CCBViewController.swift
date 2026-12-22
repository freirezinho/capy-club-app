import UIKit

/// Base scene view controller wiring Interactor and Router.
open class CCBViewController<Interactor, Router>: UIViewController {
	public var interactor: Interactor?
	public var router: Router?

	public init() {
		super.init(nibName: nil, bundle: nil)
	}

	@available(*, unavailable)
	public required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build scenes in code")
	}

	open override func viewDidLoad() {
		super.viewDidLoad()
		view.backgroundColor = UIColor.ccb.background
	}
}
