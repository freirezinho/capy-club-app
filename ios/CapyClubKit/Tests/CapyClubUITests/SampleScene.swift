import CapyClubUI
import UIKit

// Minimal VIP scene used to exercise the base classes and the golden harness.

protocol SampleBusinessLogic: CPYBusinessLogic {
	func load(done: Int, goal: Int)
}

protocol SamplePresentationLogic: CPYPresentationLogic {
	func present(done: Int, goal: Int)
}

struct SampleViewModel: CPYModel, Equatable {
	let title: String
	let subtitle: String
	let progress: String
	let cta: String
}

protocol SampleDisplayLogic: CPYDisplayLogic {
	func display(_ model: SampleViewModel)
}

final class SampleInteractor: CPYInteractor<SamplePresentationLogic>, SampleBusinessLogic {
	func load(done: Int, goal: Int) {
		presenter?.present(done: done, goal: goal)
	}
}

final class SamplePresenter: CPYPresenter<SampleDisplayLogic>, SamplePresentationLogic {
	let locale: Locale

	init(locale: Locale) {
		self.locale = locale
		super.init()
	}

	func present(done: Int, goal: Int) {
		viewController?.display(
			SampleViewModel(
				title: CPYL10n.tr(CPYL10n.Key.sceneSampleTitle, locale: locale),
				subtitle: CPYL10n.tr(CPYL10n.Key.sceneSampleSubtitle, locale: locale),
				progress: CPYL10n.tr(CPYL10n.Key.weeklyProgressFormat, done, goal, locale: locale),
				cta: CPYL10n.tr(CPYL10n.Key.sceneSampleCta, locale: locale)
			)
		)
	}
}

final class SampleRouter: CPYRouter<SampleViewController> {}

final class SampleViewController: CPYViewController<SampleBusinessLogic, SampleRouter>, SampleDisplayLogic {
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
		titleLabel.font = CPYFont.scaled(.title1, weight: .bold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		subtitleLabel.font = CPYFont.scaled(.body)
		subtitleLabel.textColor = UIColor.cpy.textSecondary
		progressLabel.font = CPYFont.scaled(.callout, weight: .semibold)
		progressLabel.textColor = UIColor.cpy.accentText
		for label in [titleLabel, subtitleLabel, progressLabel] {
			label.numberOfLines = 0
			label.adjustsFontForContentSizeCategory = true
		}
		var config = UIButton.Configuration.filled()
		config.baseBackgroundColor = UIColor.cpy.activeFill
		config.baseForegroundColor = UIColor.cpy.onActiveFill
		button.configuration = config

		let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, progressLabel, button])
		stack.axis = .vertical
		stack.spacing = CPYSpacing.md
		stack.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(stack)
		NSLayoutConstraint.activate([
			stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
			stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: CPYSpacing.xl),
			button.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget)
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
