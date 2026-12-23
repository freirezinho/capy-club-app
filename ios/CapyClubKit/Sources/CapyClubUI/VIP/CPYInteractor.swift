import UIKit

open class CPYInteractor<Presenter> {
	public var presenter: Presenter?

	public init(presenter: Presenter? = nil) {
		self.presenter = presenter
	}
}
