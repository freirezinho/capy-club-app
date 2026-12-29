import UIKit

/// Pure UIKit Home VIP view controller rendering the mascot stage, priority slot,
/// 2-tap today-only logging controls, 5-second undo banner, and adaptive dock.
@MainActor
public final class CPYHomeViewController: CPYViewController<CPYHomeBusinessLogic, CPYHomeRoutingLogic>,
	CPYHomeDisplayLogic {
	/// Primary button opening the 2-tap today-only workout logger sheet.
	public let logTodayButton = UIButton(type: .system)
	/// Secondary button launching the live Train Together workout flow.
	public let trainTogetherButton = UIButton(type: .system)

	private let scrollView = UIScrollView()
	private let contentStack = UIStackView()
	private let headerView = CPYHomeHeaderView()
	private let mascotStageView = CPYHomeMascotStageView()
	private let priorityCardView = CPYHomePriorityCardView()
	private let errorLabel = UILabel()
	private let undoBannerView = CPYHomeUndoBannerView()
	private let dockView = CPYHomeDockView()
	private let autoLoadOnViewDidLoad: Bool
	private var currentViewModel: CPYHomeViewModel?

	/// Creates a Home view controller. Set `autoLoadOnViewDidLoad` to `false` in snapshot tests.
	public init(autoLoadOnViewDidLoad: Bool = true) {
		self.autoLoadOnViewDidLoad = autoLoadOnViewDidLoad
		super.init(nibName: nil, bundle: nil)
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override public func viewDidLoad() {
		super.viewDidLoad()
		view.backgroundColor = CPYColor.background
		configureViews()
		configureLayout()
		if autoLoadOnViewDidLoad {
			interactor?.loadHome()
		}
	}

	/// Renders the formatted ``CPYHomeViewModel`` across all Home subviews.
	public func display(_ viewModel: CPYHomeViewModel) {
		currentViewModel = viewModel
		headerView.apply(viewModel: viewModel)
		mascotStageView.apply(viewModel: viewModel)
		priorityCardView.apply(model: viewModel.priorityCard)

		logTodayButton.setTitle(viewModel.primaryLogTitle, for: .normal)
		logTodayButton.isEnabled = viewModel.isPrimaryLogEnabled
		trainTogetherButton.setTitle(viewModel.trainTogetherTitle, for: .normal)

		errorLabel.isHidden = viewModel.errorMessage == nil
		errorLabel.text = viewModel.errorMessage

		undoBannerView.apply(message: viewModel.undoMessage, actionTitle: viewModel.undoActionTitle)
		dockView.apply(items: viewModel.dockItems)
	}

	private func configureViews() {
		scrollView.translatesAutoresizingMaskIntoConstraints = false
		scrollView.showsVerticalScrollIndicator = false

		contentStack.translatesAutoresizingMaskIntoConstraints = false
		contentStack.axis = .vertical
		contentStack.spacing = CPYSpacing.md

		var primaryConfig = UIButton.Configuration.filled()
		primaryConfig.baseBackgroundColor = CPYColor.activeFill
		primaryConfig.baseForegroundColor = CPYColor.onActiveFill
		primaryConfig.cornerStyle = .large
		primaryConfig.image = UIImage(systemName: "plus.circle.fill")
		primaryConfig.imagePadding = CPYSpacing.xs
		logTodayButton.configuration = primaryConfig
		logTodayButton.accessibilityIdentifier = "home.cta.logToday"
		logTodayButton.addTarget(self, action: #selector(handleLogTodayTap), for: .touchUpInside)

		var secondaryConfig = UIButton.Configuration.tinted()
		secondaryConfig.baseBackgroundColor = CPYColor.activeFill.withAlphaComponent(0.14)
		secondaryConfig.baseForegroundColor = CPYColor.accentText
		secondaryConfig.cornerStyle = .large
		secondaryConfig.image = UIImage(systemName: "timer")
		secondaryConfig.imagePadding = CPYSpacing.xs
		trainTogetherButton.configuration = secondaryConfig
		trainTogetherButton.accessibilityIdentifier = "home.cta.trainTogether"
		trainTogetherButton.addTarget(self, action: #selector(handleTrainTogetherTap), for: .touchUpInside)

		errorLabel.font = CPYFont.scaled(.caption1, weight: .medium)
		errorLabel.textColor = CPYColor.accentText
		errorLabel.numberOfLines = 0
		errorLabel.textAlignment = .center
		errorLabel.isHidden = true

		priorityCardView.onAction = { [weak self] action in
			self?.interactor?.handlePriorityCardAction(action)
		}

		undoBannerView.translatesAutoresizingMaskIntoConstraints = false
		undoBannerView.onUndo = { [weak self] in
			self?.interactor?.undoLastWorkout()
		}

		dockView.translatesAutoresizingMaskIntoConstraints = false
		dockView.onSelectDestination = { [weak self] destination in
			self?.router?.route(to: destination)
		}
	}

	private func configureLayout() {
		let actionRow = UIStackView(arrangedSubviews: [logTodayButton, trainTogetherButton])
		actionRow.axis = .horizontal
		actionRow.spacing = CPYSpacing.sm
		actionRow.distribution = .fillEqually

		contentStack.addArrangedSubview(headerView)
		contentStack.addArrangedSubview(mascotStageView)
		contentStack.addArrangedSubview(actionRow)
		contentStack.addArrangedSubview(errorLabel)
		contentStack.addArrangedSubview(priorityCardView)

		scrollView.addSubview(contentStack)
		view.addSubview(scrollView)
		view.addSubview(undoBannerView)
		view.addSubview(dockView)

		NSLayoutConstraint.activate([
			scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
			scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
			scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
			scrollView.bottomAnchor.constraint(equalTo: dockView.topAnchor, constant: -CPYSpacing.sm),

			contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: CPYSpacing.md),
			contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -CPYSpacing.md),
			contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: CPYSpacing.md),
			contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -CPYSpacing.lg),
			contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -(CPYSpacing.md * 2)),

			logTodayButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
			trainTogetherButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),

			undoBannerView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: CPYSpacing.md),
			undoBannerView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -CPYSpacing.md),
			undoBannerView.bottomAnchor.constraint(equalTo: dockView.topAnchor, constant: -CPYSpacing.sm),

			dockView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: CPYSpacing.md),
			dockView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -CPYSpacing.md),
			dockView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -CPYSpacing.sm)
		])
	}

	@objc private func handleLogTodayTap() {
		guard let viewModel = currentViewModel else { return }
		router?.routeToModalityPicker(
			title: viewModel.pickerTitle,
			subtitle: viewModel.pickerSubtitle,
			cancelTitle: viewModel.pickerCancelTitle,
			options: viewModel.modalityOptions
		) { [weak self] modality in
			self?.interactor?.logTodayWorkout(modality: modality)
		}
	}

	@objc private func handleTrainTogetherTap() {
		router?.route(to: .trainTogether)
	}
}
