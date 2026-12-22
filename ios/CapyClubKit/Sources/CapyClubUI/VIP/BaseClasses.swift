import UIKit

/// Base Interactor. Owns its presenter.
open class BaseInteractor<Presenter> {
	public var presenter: Presenter?

	public init(presenter: Presenter? = nil) {
		self.presenter = presenter
	}
}

/// Base Presenter. Holds a weak reference to the view to avoid retain cycles
/// (View -> Interactor -> Presenter -> View).
open class BasePresenter<Display> {
	private weak var displayObject: AnyObject?

	public var viewController: Display? {
		get { displayObject as? Display }
		set { displayObject = newValue as AnyObject? }
	}

	public init() {}
}

/// Base Router. Holds a weak reference to the scene's view controller.
open class BaseRouter<Controller: UIViewController>: Routing {
	public private(set) weak var viewController: Controller?

	public init(viewController: Controller? = nil) {
		self.viewController = viewController
	}

	public func attach(to controller: Controller) {
		viewController = controller
	}

	public func push(_ destination: UIViewController, animated: Bool = true) {
		viewController?.navigationController?.pushViewController(destination, animated: animated)
	}

	public func present(_ destination: UIViewController, animated: Bool = true) {
		viewController?.present(destination, animated: animated)
	}

	public func dismiss(animated: Bool = true) {
		viewController?.dismiss(animated: animated)
	}

	public func pop(animated: Bool = true) {
		viewController?.navigationController?.popViewController(animated: animated)
	}
}

/// Base scene view controller wiring Interactor and Router.
open class BaseViewController<Interactor, Router>: UIViewController {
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
		view.backgroundColor = UIColor.capy.background
	}
}
