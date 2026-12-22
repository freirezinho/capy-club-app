import UIKit

/// Base Interactor. Owns its presenter.
open class CCBInteractor<Presenter> {
	public var presenter: Presenter?

	public init(presenter: Presenter? = nil) {
		self.presenter = presenter
	}
}
