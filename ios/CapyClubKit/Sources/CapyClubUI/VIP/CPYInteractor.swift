import UIKit

/// Base class for VIP interactors wired to a presenter reference.
open class CPYInteractor<Presenter> {
	/// Presenter receiving formatted responses from this interactor.
	public var presenter: Presenter?

	/// Creates an interactor optionally wired to `presenter`.
	public init(presenter: Presenter? = nil) {
		self.presenter = presenter
	}
}
