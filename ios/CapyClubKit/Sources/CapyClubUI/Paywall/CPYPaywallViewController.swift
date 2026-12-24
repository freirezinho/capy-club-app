import UIKit

/// Guideline 3.1.2-compliant VIP paywall view controller supporting dynamic savings and skeleton loading.
@MainActor
public final class CPYPaywallViewController:
	CPYViewController<CPYPaywallBusinessLogic, CPYPaywallRoutingLogic>,
	CPYPaywallDisplayLogic {
	/// Most recently rendered view model snapshot.
	public private(set) var currentViewModel: CPYPaywallViewModel?

	/// Controls whether `viewDidLoad()` automatically kicks off `interactor?.loadPaywall()`.
	public var autoLoadOnViewDidLoad: Bool

	let closeButton = UIButton(type: .system)
	let primaryCtaButton = UIButton(type: .system)
	let retryButton = UIButton(type: .system)
	let restoreButton = UIButton(type: .system)
	let termsButton = UIButton(type: .system)
	let privacyButton = UIButton(type: .system)
	let trialReminderRow = CPYPaywallTrialReminderRow()
	let bannerView = CPYPaywallBannerView()
	let skeletonView = CPYPaywallSkeletonView()

	private let topBarView = UIView()
	private let badgePillLabel = CPYPaywallPillLabel()
	private let scrollView = UIScrollView()
	private let contentStack = UIStackView()
	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let loadedContainer = UIStackView()
	private let plansStack = UIStackView()
	private let errorContainer = UIStackView()
	private let errorLabel = UILabel()
	private let trialDisclosureLabel = UILabel()
	private let subscriptionTermsLabel = UILabel()
	private let lifetimeAndStorageLabel = UILabel()
	private var planCardViews: [CPYPaywallPlanCardView] = []

	/// Creates a programmatic paywall view controller.
	public init(autoLoadOnViewDidLoad: Bool = true) {
		self.autoLoadOnViewDidLoad = autoLoadOnViewDidLoad
		super.init()
	}

	/// Configures layout hierarchy and triggers initial offerings fetch when ``autoLoadOnViewDidLoad`` is enabled.
	public override func viewDidLoad() {
		super.viewDidLoad()
		configureTopBar()
		configureScrollContent()
		configureConstraints()
		if autoLoadOnViewDidLoad, currentViewModel == nil {
			interactor?.loadPaywall()
		}
	}

	/// Renders `viewModel` into the paywall view hierarchy while honoring Reduce Motion.
	public func display(_ viewModel: CPYPaywallViewModel) {
		let shouldTransition = currentViewModel != nil && currentViewModel?.loadState != viewModel.loadState
		currentViewModel = viewModel

		let applyChanges = {
			self.applyViewModel(viewModel)
		}

		if shouldTransition && view.window != nil {
			CPYMotion.transition(contentStack, changes: applyChanges)
		} else {
			applyChanges()
		}
	}

	/// Routes dismissal through the attached paywall router.
	public func displayDismiss() {
		router?.routeToDismiss()
	}

	/// Routes post-unlock handling through the attached paywall router.
	public func displayProUnlocked(_ entitlement: CPYEntitlementState) {
		router?.routeToProUnlocked(entitlement)
	}

	private func applyViewModel(_ model: CPYPaywallViewModel) {
		badgePillLabel.text = model.badgeText
		titleLabel.text = model.title
		subtitleLabel.text = model.subtitle
		closeButton.isEnabled = model.isCloseEnabled
		closeButton.accessibilityLabel = model.closeAccessibilityLabel

		bannerView.apply(banner: model.statusBanner, message: model.statusBannerMessage)

		skeletonView.isHidden = model.loadState != .loading
		loadedContainer.isHidden = model.loadState != .loaded
		errorContainer.isHidden = model.loadState != .error

		if model.loadState == .loaded {
			renderOfferings(model.offerings)
		}

		trialReminderRow.isHidden = !model.showsTrialReminderToggle
		trialReminderRow.configure(
			title: model.trialReminderTitle,
			subtitle: model.trialReminderSubtitle,
			isOn: model.isTrialReminderEnabled
		)

		var ctaConfig = primaryCtaButton.configuration ?? UIButton.Configuration.filled()
		ctaConfig.title = model.primaryCtaTitle
		ctaConfig.showsActivityIndicator = model.isPurchasing
		primaryCtaButton.configuration = ctaConfig
		primaryCtaButton.isEnabled = model.isPrimaryCtaEnabled

		errorLabel.text = model.errorMessage
		retryButton.configuration?.title = model.retryTitle

		restoreButton.configuration?.title = model.restoreTitle
		restoreButton.isEnabled = model.isRestoreEnabled
		termsButton.configuration?.title = model.termsTitle
		privacyButton.configuration?.title = model.privacyTitle

		trialDisclosureLabel.text = model.trialDisclosureText
		trialDisclosureLabel.isHidden = model.trialDisclosureText == nil
		subscriptionTermsLabel.text = model.subscriptionTermsText
		lifetimeAndStorageLabel.text = model.lifetimeAndStorageNoticeText
	}

	private func renderOfferings(_ offerings: [CPYPaywallOfferingDisplayModel]) {
		let existingIds = planCardViews.map(\.productId)
		let incomingIds = offerings.map(\.productId)

		if existingIds == incomingIds {
			for (card, model) in zip(planCardViews, offerings) {
				card.apply(model)
			}
			return
		}

		for card in planCardViews {
			plansStack.removeArrangedSubview(card)
			card.removeFromSuperview()
		}
		planCardViews = offerings.map { model in
			let card = CPYPaywallPlanCardView(model: model) { [weak self] productId in
				self?.interactor?.selectPlan(productId: productId)
			}
			plansStack.addArrangedSubview(card)
			return card
		}
	}

	private func configureTopBar() {
		topBarView.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(topBarView)

		badgePillLabel.font = CPYFont.scaled(.footnote, weight: .bold)
		badgePillLabel.textColor = UIColor.cpy.accentText
		badgePillLabel.backgroundColor = CPYPaywallPalette.pillBackground
		badgePillLabel.textInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
		badgePillLabel.layer.cornerRadius = 14
		badgePillLabel.layer.masksToBounds = true
		badgePillLabel.adjustsFontForContentSizeCategory = true
		badgePillLabel.translatesAutoresizingMaskIntoConstraints = false

		let symbolConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
		var closeConfig = UIButton.Configuration.filled()
		closeConfig.image = UIImage(systemName: "xmark", withConfiguration: symbolConfig)
		closeConfig.baseBackgroundColor = CPYPaywallPalette.closeButtonBackground
		closeConfig.baseForegroundColor = UIColor.cpy.textPrimary
		closeConfig.cornerStyle = .capsule
		closeButton.configuration = closeConfig
		closeButton.accessibilityIdentifier = "paywall.closeButton"
		closeButton.isEnabled = true
		closeButton.translatesAutoresizingMaskIntoConstraints = false
		closeButton.addAction(UIAction { [weak self] _ in self?.interactor?.dismissPaywall() }, for: .primaryActionTriggered)

		topBarView.addSubview(badgePillLabel)
		topBarView.addSubview(closeButton)
	}

	private func configureScrollContent() {
		scrollView.translatesAutoresizingMaskIntoConstraints = false
		scrollView.alwaysBounceVertical = true
		view.addSubview(scrollView)

		contentStack.axis = .vertical
		contentStack.spacing = 14
		contentStack.translatesAutoresizingMaskIntoConstraints = false
		scrollView.addSubview(contentStack)

		titleLabel.font = CPYFont.scaled(.title2, weight: .bold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		titleLabel.numberOfLines = 0
		titleLabel.adjustsFontForContentSizeCategory = true

		subtitleLabel.font = CPYFont.scaled(.subheadline)
		subtitleLabel.textColor = UIColor.cpy.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.adjustsFontForContentSizeCategory = true

		let headerStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
		headerStack.axis = .vertical
		headerStack.spacing = 6

		plansStack.axis = .vertical
		plansStack.spacing = 10

		trialReminderRow.onToggle = { [weak self] isOn in
			self?.interactor?.setTrialReminderOptedIn(isOn)
		}

		configurePrimaryButton()
		configureErrorState()

		loadedContainer.axis = .vertical
		loadedContainer.spacing = 12
		loadedContainer.addArrangedSubview(plansStack)
		loadedContainer.addArrangedSubview(trialReminderRow)
		loadedContainer.addArrangedSubview(primaryCtaButton)

		let linksRow = makeActionLinksRow()
		let legalStack = makeLegalStack()

		bannerView.isHidden = true
		contentStack.addArrangedSubview(headerStack)
		contentStack.addArrangedSubview(bannerView)
		contentStack.addArrangedSubview(skeletonView)
		contentStack.addArrangedSubview(loadedContainer)
		contentStack.addArrangedSubview(errorContainer)
		contentStack.addArrangedSubview(linksRow)
		contentStack.addArrangedSubview(legalStack)
	}

	private func configureConstraints() {
		NSLayoutConstraint.activate([
			topBarView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: CPYSpacing.sm),
			topBarView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
			topBarView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
			topBarView.heightAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget),

			badgePillLabel.leadingAnchor.constraint(equalTo: topBarView.leadingAnchor),
			badgePillLabel.centerYAnchor.constraint(equalTo: topBarView.centerYAnchor),

			closeButton.trailingAnchor.constraint(equalTo: topBarView.trailingAnchor),
			closeButton.centerYAnchor.constraint(equalTo: topBarView.centerYAnchor),
			closeButton.widthAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget),
			closeButton.heightAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget),

			scrollView.topAnchor.constraint(equalTo: topBarView.bottomAnchor, constant: CPYSpacing.xs),
			scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
			scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
			scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

			contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: CPYSpacing.sm),
			contentStack.bottomAnchor.constraint(
				equalTo: scrollView.contentLayoutGuide.bottomAnchor,
				constant: -CPYSpacing.lg
			),
			contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
			contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
			contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40),

			primaryCtaButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 50),
			retryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget)
		])
	}
}

private extension CPYPaywallViewController {
	func configurePrimaryButton() {
		var config = UIButton.Configuration.filled()
		config.baseBackgroundColor = UIColor.cpy.activeFill
		config.baseForegroundColor = UIColor.cpy.onActiveFill
		config.cornerStyle = .large
		config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)
		config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
			var outgoing = incoming
			outgoing.font = CPYFont.scaled(.headline, weight: .semibold)
			return outgoing
		}
		primaryCtaButton.configuration = config
		primaryCtaButton.accessibilityIdentifier = "paywall.primaryCtaButton"
		primaryCtaButton.addAction(
			UIAction { [weak self] _ in self?.interactor?.purchaseSelectedPlan() },
			for: .primaryActionTriggered
		)
	}

	func configureErrorState() {
		errorLabel.font = CPYFont.scaled(.subheadline)
		errorLabel.textColor = UIColor.cpy.textSecondary
		errorLabel.textAlignment = .center
		errorLabel.numberOfLines = 0
		errorLabel.adjustsFontForContentSizeCategory = true

		var retryConfig = UIButton.Configuration.filled()
		retryConfig.baseBackgroundColor = UIColor.cpy.activeFill
		retryConfig.baseForegroundColor = UIColor.cpy.onActiveFill
		retryConfig.cornerStyle = .large
		retryButton.configuration = retryConfig
		retryButton.accessibilityIdentifier = "paywall.retryButton"
		retryButton.addAction(
			UIAction { [weak self] _ in self?.interactor?.loadPaywall() },
			for: .primaryActionTriggered
		)

		errorContainer.axis = .vertical
		errorContainer.spacing = 12
		errorContainer.alignment = .center
		errorContainer.addArrangedSubview(errorLabel)
		errorContainer.addArrangedSubview(retryButton)
		errorContainer.isHidden = true
	}

	func makeActionLinksRow() -> UIView {
		configureLinkButton(restoreButton, id: "paywall.restoreButton") { [weak self] in
			self?.interactor?.restorePurchases()
		}
		configureLinkButton(termsButton, id: "paywall.termsButton") { [weak self] in
			self?.router?.routeToTerms()
		}
		configureLinkButton(privacyButton, id: "paywall.privacyButton") { [weak self] in
			self?.router?.routeToPrivacy()
		}

		let legalRow = UIStackView(arrangedSubviews: [termsButton, makeDotLabel(), privacyButton])
		legalRow.axis = .horizontal
		legalRow.alignment = .center
		legalRow.spacing = 6

		let container = UIStackView(arrangedSubviews: [restoreButton, legalRow])
		container.axis = .vertical
		container.alignment = .center
		container.spacing = 0
		return container
	}

	func configureLinkButton(_ button: UIButton, id: String, handler: @escaping () -> Void) {
		var config = UIButton.Configuration.plain()
		config.baseForegroundColor = UIColor.cpy.accentText
		config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
		config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
			var outgoing = incoming
			outgoing.font = CPYFont.scaled(.footnote, weight: .medium)
			return outgoing
		}
		button.configuration = config
		button.accessibilityIdentifier = id
		button.addAction(UIAction { _ in handler() }, for: .primaryActionTriggered)
		button.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget).isActive = true
	}

	func makeDotLabel() -> UILabel {
		let label = UILabel()
		label.text = "·"
		label.font = CPYFont.scaled(.footnote, weight: .bold)
		label.textColor = UIColor.cpy.textSecondary
		label.isAccessibilityElement = false
		return label
	}

	func makeLegalStack() -> UIStackView {
		trialDisclosureLabel.font = CPYFont.scaled(.caption1, weight: .semibold)
		trialDisclosureLabel.textColor = UIColor.cpy.textSecondary
		trialDisclosureLabel.numberOfLines = 0
		trialDisclosureLabel.textAlignment = .center
		trialDisclosureLabel.adjustsFontForContentSizeCategory = true

		for label in [subscriptionTermsLabel, lifetimeAndStorageLabel] {
			label.font = CPYFont.scaled(.caption2)
			label.textColor = UIColor.cpy.textSecondary
			label.numberOfLines = 0
			label.textAlignment = .center
			label.adjustsFontForContentSizeCategory = true
		}

		let stack = UIStackView(arrangedSubviews: [
			trialDisclosureLabel,
			subscriptionTermsLabel,
			lifetimeAndStorageLabel
		])
		stack.axis = .vertical
		stack.spacing = 6
		return stack
	}
}
