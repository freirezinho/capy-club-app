import UIKit

/// 3-step programmatic VIP onboarding view controller honoring Reduce Motion and Dynamic Type.
@MainActor
public final class CPYOnboardingViewController:
	CPYViewController<CPYOnboardingBusinessLogic, CPYOnboardingRoutingLogic>,
	CPYOnboardingDisplayLogic,
	UITextFieldDelegate {
	/// Most recently rendered view model snapshot.
	public private(set) var currentViewModel: CPYOnboardingViewModel?

	/// Controls whether `viewDidLoad()` automatically triggers `interactor?.startOnboarding()`.
	public var autoStartOnViewDidLoad: Bool

	let backButton = UIButton(type: .system)
	let primaryCtaButton = UIButton(type: .system)
	let skipButton = UIButton(type: .system)
	let progressView = CPYOnboardingStepProgressView()
	let nameStepView = CPYOnboardingNameStepView()
	let goalStepView = CPYOnboardingGoalStepView()
	let healthStepView = CPYOnboardingHealthStepView()

	private let topBarView = UIView()
	private let scrollView = UIScrollView()
	private let stepContainer = UIStackView()
	private let footerStack = UIStackView()

	/// Creates a programmatic onboarding view controller.
	public init(autoStartOnViewDidLoad: Bool = true) {
		self.autoStartOnViewDidLoad = autoStartOnViewDidLoad
		super.init()
	}

	/// Builds the view hierarchy and starts onboarding when ``autoStartOnViewDidLoad`` is enabled.
	public override func viewDidLoad() {
		super.viewDidLoad()
		configureTopBar()
		configureScrollContent()
		configureFooter()
		configureConstraints()
		if autoStartOnViewDidLoad, currentViewModel == nil {
			interactor?.startOnboarding()
		}
	}

	/// Renders `viewModel` while applying a Reduce Motion-aware cross-dissolve on step changes.
	public func display(_ viewModel: CPYOnboardingViewModel) {
		let shouldTransition = currentViewModel != nil && currentViewModel?.currentStep != viewModel.currentStep
		currentViewModel = viewModel

		let applyChanges = {
			self.applyViewModel(viewModel)
		}

		if shouldTransition {
			view.endEditing(true)
			if view.window != nil {
				CPYMotion.transition(stepContainer, changes: applyChanges)
			} else {
				applyChanges()
			}
		} else {
			applyChanges()
		}
	}

	/// Routes terminal onboarding completion through the attached router.
	public func displayCompleted(_ completion: CPYOnboardingCompletion) {
		router?.routeToCompleted(completion)
	}

	/// Dismisses the keyboard when the user taps Done on the mascot name input.
	public func textFieldShouldReturn(_ textField: UITextField) -> Bool {
		textField.resignFirstResponder()
		return true
	}

	private func applyViewModel(_ model: CPYOnboardingViewModel) {
		progressView.apply(step: model.currentStep, indicatorText: model.stepIndicatorText)
		backButton.isHidden = !model.showsBackButton
		backButton.isEnabled = !model.isSubmitting
		backButton.accessibilityLabel = model.backAccessibilityLabel

		nameStepView.isHidden = model.currentStep != .mascotName
		goalStepView.isHidden = model.currentStep != .weeklyGoal
		healthStepView.isHidden = model.currentStep != .healthPermission

		nameStepView.apply(model)
		goalStepView.apply(model)
		healthStepView.apply(model)

		var ctaConfig = primaryCtaButton.configuration ?? UIButton.Configuration.filled()
		ctaConfig.title = model.primaryCtaTitle
		ctaConfig.showsActivityIndicator = model.isSubmitting
		primaryCtaButton.configuration = ctaConfig
		primaryCtaButton.isEnabled = !model.isSubmitting

		skipButton.isHidden = model.currentStep != .healthPermission
		skipButton.isEnabled = !model.isSubmitting
		skipButton.configuration?.title = model.skipCtaTitle
	}

	private func configureTopBar() {
		topBarView.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(topBarView)

		let symbolConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
		var backConfig = UIButton.Configuration.filled()
		backConfig.image = UIImage(systemName: "chevron.left", withConfiguration: symbolConfig)
		backConfig.baseBackgroundColor = CPYOnboardingPalette.backButtonBackground
		backConfig.baseForegroundColor = UIColor.cpy.textPrimary
		backConfig.cornerStyle = .capsule
		backButton.configuration = backConfig
		backButton.accessibilityIdentifier = "onboarding.backButton"
		backButton.translatesAutoresizingMaskIntoConstraints = false
		backButton.addAction(UIAction { [weak self] _ in self?.interactor?.goBack() }, for: .primaryActionTriggered)

		progressView.translatesAutoresizingMaskIntoConstraints = false
		topBarView.addSubview(backButton)
		topBarView.addSubview(progressView)
	}

	private func configureScrollContent() {
		scrollView.translatesAutoresizingMaskIntoConstraints = false
		scrollView.alwaysBounceVertical = true
		scrollView.keyboardDismissMode = .interactive
		view.addSubview(scrollView)

		nameStepView.textField.delegate = self
		nameStepView.onNameChanged = { [weak self] text in
			self?.interactor?.updateMascotName(text)
		}
		goalStepView.onSelectGoal = { [weak self] goal in
			self?.interactor?.selectWeeklyGoal(goal)
		}

		stepContainer.axis = .vertical
		stepContainer.spacing = CPYSpacing.md
		stepContainer.translatesAutoresizingMaskIntoConstraints = false
		stepContainer.addArrangedSubview(nameStepView)
		stepContainer.addArrangedSubview(goalStepView)
		stepContainer.addArrangedSubview(healthStepView)
		scrollView.addSubview(stepContainer)
	}

	private func configureFooter() {
		var ctaConfig = UIButton.Configuration.filled()
		ctaConfig.baseBackgroundColor = UIColor.cpy.activeFill
		ctaConfig.baseForegroundColor = UIColor.cpy.onActiveFill
		ctaConfig.cornerStyle = .large
		ctaConfig.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)
		ctaConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
			var outgoing = incoming
			outgoing.font = CPYFont.scaled(.headline, weight: .semibold)
			return outgoing
		}
		primaryCtaButton.configuration = ctaConfig
		primaryCtaButton.accessibilityIdentifier = "onboarding.primaryCtaButton"
		primaryCtaButton.addAction(
			UIAction { [weak self] _ in self?.interactor?.continueFromCurrentStep() },
			for: .primaryActionTriggered
		)

		var skipConfig = UIButton.Configuration.plain()
		skipConfig.baseForegroundColor = UIColor.cpy.accentText
		skipConfig.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
		skipConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
			var outgoing = incoming
			outgoing.font = CPYFont.scaled(.subheadline, weight: .medium)
			return outgoing
		}
		skipButton.configuration = skipConfig
		skipButton.accessibilityIdentifier = "onboarding.skipButton"
		skipButton.isHidden = true
		skipButton.addAction(
			UIAction { [weak self] _ in self?.interactor?.skipHealthPermission() },
			for: .primaryActionTriggered
		)

		footerStack.axis = .vertical
		footerStack.spacing = CPYSpacing.xs
		footerStack.translatesAutoresizingMaskIntoConstraints = false
		footerStack.addArrangedSubview(primaryCtaButton)
		footerStack.addArrangedSubview(skipButton)
		view.addSubview(footerStack)
	}

	private func configureConstraints() {
		topBarView.setContentHuggingPriority(.required, for: .vertical)
		progressView.setContentHuggingPriority(.required, for: .vertical)
		progressView.setContentCompressionResistancePriority(.required, for: .vertical)

		let topBarPreferredHeight = topBarView.heightAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget)
		topBarPreferredHeight.priority = .defaultHigh

		NSLayoutConstraint.activate([
			topBarView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: CPYSpacing.sm),
			topBarView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
			topBarView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
			topBarView.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget),
			topBarPreferredHeight,

			backButton.leadingAnchor.constraint(equalTo: topBarView.leadingAnchor),
			backButton.centerYAnchor.constraint(equalTo: topBarView.centerYAnchor),
			backButton.topAnchor.constraint(greaterThanOrEqualTo: topBarView.topAnchor),
			backButton.bottomAnchor.constraint(lessThanOrEqualTo: topBarView.bottomAnchor),
			backButton.widthAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget),
			backButton.heightAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget),

			progressView.topAnchor.constraint(greaterThanOrEqualTo: topBarView.topAnchor),
			progressView.bottomAnchor.constraint(lessThanOrEqualTo: topBarView.bottomAnchor),
			progressView.centerYAnchor.constraint(equalTo: topBarView.centerYAnchor),
			progressView.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: CPYSpacing.md),
			progressView.trailingAnchor.constraint(
				equalTo: topBarView.trailingAnchor,
				constant: -(CPYSpacing.minTouchTarget + CPYSpacing.md)
			),

			scrollView.topAnchor.constraint(equalTo: topBarView.bottomAnchor, constant: CPYSpacing.md),
			scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
			scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
			scrollView.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -CPYSpacing.md),

			stepContainer.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: CPYSpacing.md),
			stepContainer.bottomAnchor.constraint(
				equalTo: scrollView.contentLayoutGuide.bottomAnchor,
				constant: -CPYSpacing.lg
			),
			stepContainer.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
			stepContainer.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
			stepContainer.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),

			footerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
			footerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
			footerStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -CPYSpacing.md),

			primaryCtaButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
			skipButton.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget)
		])
	}
}
