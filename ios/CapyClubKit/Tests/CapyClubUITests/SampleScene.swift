import CapyClubUI
import UIKit

// Minimal VIP scene used to exercise the base classes and the golden harness.

protocol SampleBusinessLogic: BusinessLogic {
	func load(done: Int, goal: Int)
}

protocol SamplePresentationLogic: PresentationLogic {
	func present(done: Int, goal: Int)
}

struct SampleViewModel: VIPModel, Equatable {
	let title: String
	let subtitle: String
	let progress: String
	let cta: String
}

protocol SampleDisplayLogic: DisplayLogic {
	func display(_ model: SampleViewModel)
}

final class SampleInteractor: BaseInteractor<SamplePresentationLogic>, SampleBusinessLogic {
	func load(done: Int, goal: Int) {
		presenter?.present(done: done, goal: goal)
	}
}

final class SamplePresenter: BasePresenter<SampleDisplayLogic>, SamplePresentationLogic {
	let locale: Locale

	init(locale: Locale) {
		self.locale = locale
		super.init()
	}

	func present(done: Int, goal: Int) {
		viewController?.display(
			SampleViewModel(
				title: L10n.tr(L10n.Key.sceneSampleTitle, locale: locale),
				subtitle: L10n.tr(L10n.Key.sceneSampleSubtitle, locale: locale),
				progress: L10n.tr(L10n.Key.weeklyProgressFormat, done, goal, locale: locale),
				cta: L10n.tr(L10n.Key.sceneSampleCta, locale: locale)
			)
		)
	}
}

final class SampleRouter: BaseRouter<SampleViewController> {}

final class SampleViewController: BaseViewController<SampleBusinessLogic, SampleRouter>, SampleDisplayLogic {
	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let progressLabel = UILabel()
	private let button = UIButton(type: .system)
	private(set) var lastModel: SampleViewModel?

	static func make(locale: Locale, done: Int, goal: Int) -> SampleViewController {
		let controller = SampleViewController()
		let presenter = SamplePresenter(locale: locale)
		let interactor = SampleInteractor(presenter: presenter)
		let router = SampleRouter()
		presenter.viewController = controller
		router.attach(to: controller)
		controller.interactor = interactor
		controller.router = router
		controller.loadViewIfNeeded()
		interactor.load(done: done, goal: goal)
		return controller
	}

	override func viewDidLoad() {
		super.viewDidLoad()
		titleLabel.font = CapyFont.scaled(.title1, weight: .bold)
		titleLabel.textColor = UIColor.capy.textPrimary
		subtitleLabel.font = CapyFont.scaled(.body)
		subtitleLabel.textColor = UIColor.capy.textSecondary
		progressLabel.font = CapyFont.scaled(.callout, weight: .semibold)
		progressLabel.textColor = UIColor.capy.accentText
		for label in [titleLabel, subtitleLabel, progressLabel] {
			label.numberOfLines = 0
			label.adjustsFontForContentSizeCategory = true
		}
		var config = UIButton.Configuration.filled()
		config.baseBackgroundColor = UIColor.capy.activeFill
		config.baseForegroundColor = UIColor.capy.onActiveFill
		button.configuration = config

		let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, progressLabel, button])
		stack.axis = .vertical
		stack.spacing = CapySpacing.md
		stack.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(stack)
		NSLayoutConstraint.activate([
			stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
			stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: CapySpacing.xl),
			button.heightAnchor.constraint(greaterThanOrEqualToConstant: CapySpacing.minTouchTarget)
		])
	}

	func display(_ model: SampleViewModel) {
		lastModel = model
		titleLabel.text = model.title
		subtitleLabel.text = model.subtitle
		progressLabel.text = model.progress
		button.configuration?.title = model.cta
	}
}
