import UIKit

/// Base Interactor. Owns its presenter.
open class CPYInteractor<Presenter> {
	public var presenter: Presenter?

	public init(presenter: Presenter? = nil) {
		self.presenter = presenter
	}
}
