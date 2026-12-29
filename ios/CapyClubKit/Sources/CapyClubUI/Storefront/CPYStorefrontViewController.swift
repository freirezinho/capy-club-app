import UIKit

/// VIP view controller for the Vitrine 4-tab cosmetic storefront with live `StageAnchor` preview.
@MainActor
public final class CPYStorefrontViewController:
	CPYViewController<CPYStorefrontBusinessLogic, CPYStorefrontRoutingLogic>,
	CPYStorefrontDisplayLogic {
	/// Most recently rendered storefront view model snapshot.
	public private(set) var currentViewModel: CPYStorefrontViewModel?

	/// Controls whether `viewDidLoad()` automatically invokes `interactor?.loadStorefront()`.
	public var autoLoadOnViewDidLoad: Bool

	let segmentedControl = UISegmentedControl()
	let equipButton = UIButton(type: .system)
	let bannerView = CPYStorefrontBannerView()
	let stampPillView = CPYStorefrontStampPillView()
	let previewStageView = CPYStorefrontStagePreviewView()
	let collectionView: UICollectionView

	private let topStack = UIStackView()
	private let headerRow = UIView()
	private let titleLabel = UILabel()
	private let previewCaptionLabel = UILabel()
	private let previewFooterStack = UIStackView()
	private let emptyStateLabel = UILabel()
	private var displayedItems: [CPYStorefrontItemDisplayModel] = []
	private var lastKnownWidth: CGFloat = 0

	/// Creates a programmatic storefront view controller.
	public init(autoLoadOnViewDidLoad: Bool = true) {
		self.autoLoadOnViewDidLoad = autoLoadOnViewDidLoad
		let layout = UICollectionViewFlowLayout()
		layout.minimumInteritemSpacing = 12
		layout.minimumLineSpacing = 12
		layout.sectionInset = UIEdgeInsets(top: 12, left: 20, bottom: 20, right: 20)
		self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
		super.init()
	}

	/// Configures layout hierarchy and triggers initial load when ``autoLoadOnViewDidLoad`` is enabled.
	public override func viewDidLoad() {
		super.viewDidLoad()
		topStack.axis = .vertical
		topStack.spacing = 10
		topStack.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(topStack)
		configureHeader()
		configurePreview()
		configureSegmentedControl()
		configureCollectionView()
		configureConstraints()
		if autoLoadOnViewDidLoad, currentViewModel == nil {
			interactor?.loadStorefront()
		}
	}

	/// Recomputes 2-column item sizing whenever container width changes.
	public override func viewDidLayoutSubviews() {
		super.viewDidLayoutSubviews()
		let width = collectionView.bounds.width
		guard width > 0, abs(width - lastKnownWidth) > 0.5 else { return }
		lastKnownWidth = width
		updateGridItemSize(for: width)
	}

	/// Renders `viewModel` into the storefront view hierarchy.
	public func display(_ viewModel: CPYStorefrontViewModel) {
		currentViewModel = viewModel
		titleLabel.text = viewModel.title
		stampPillView.configure(
			text: viewModel.stampBalanceText,
			accessibilityLabel: viewModel.stampBalanceAccessibilityLabel
		)
		bannerView.apply(banner: viewModel.banner, message: viewModel.bannerMessage)

		previewStageView.configure(
			stageId: viewModel.stageId,
			layers: viewModel.previewLayers,
			theme: viewModel.previewCardTheme,
			showsWidgetFrameHighlight: viewModel.showsWidgetFrameHighlight
		)
		previewCaptionLabel.text = viewModel.previewCaption

		var equipConfig = equipButton.configuration ?? UIButton.Configuration.filled()
		equipConfig.title = viewModel.equipButtonTitle
		equipButton.configuration = equipConfig
		equipButton.isHidden = !viewModel.isEquipButtonVisible
		equipButton.isEnabled = viewModel.isEquipButtonEnabled

		syncSegmentedControl(tabs: viewModel.tabs, selectedTab: viewModel.selectedTab)

		displayedItems = viewModel.items
		emptyStateLabel.text = viewModel.emptyMessage
		emptyStateLabel.isHidden = !displayedItems.isEmpty
		collectionView.reloadData()
	}

	/// Routes presentation of the Pro paywall for a locked storefront item.
	public func displayPaywall(_ trigger: CPYStorefrontPaywallTrigger) {
		router?.routeToPaywall(trigger)
	}

	/// Routes presentation of the stamp redemption confirmation sheet hook.
	public func displayStampRedemption(_ request: CPYStorefrontStampRedemptionRequest) {
		router?.routeToStampRedemption(request)
	}

	private func syncSegmentedControl(tabs: [CPYStorefrontTabDisplayModel], selectedTab: CPYStorefrontTab) {
		if segmentedControl.numberOfSegments != tabs.count {
			segmentedControl.removeAllSegments()
			for (index, tabModel) in tabs.enumerated() {
				segmentedControl.insertSegment(withTitle: tabModel.title, at: index, animated: false)
			}
		} else {
			for (index, tabModel) in tabs.enumerated() {
				segmentedControl.setTitle(tabModel.title, forSegmentAt: index)
			}
		}
		if let selectedIndex = tabs.firstIndex(where: { $0.tab == selectedTab }) {
			segmentedControl.selectedSegmentIndex = selectedIndex
		}
	}

	private func configureHeader() {
		headerRow.translatesAutoresizingMaskIntoConstraints = false
		headerRow.setContentHuggingPriority(.required, for: .vertical)

		titleLabel.font = CPYFont.scaled(.title2, weight: .bold)
		titleLabel.textColor = CPYColor.textPrimary
		titleLabel.adjustsFontForContentSizeCategory = true
		titleLabel.accessibilityTraits = .header
		titleLabel.translatesAutoresizingMaskIntoConstraints = false

		headerRow.addSubview(titleLabel)
		headerRow.addSubview(stampPillView)

		bannerView.isHidden = true
		topStack.addArrangedSubview(headerRow)
		topStack.addArrangedSubview(bannerView)
	}

	private func configurePreview() {
		topStack.addArrangedSubview(previewStageView)

		previewCaptionLabel.font = CPYFont.scaled(.footnote, weight: .medium)
		previewCaptionLabel.textColor = CPYColor.textSecondary
		previewCaptionLabel.numberOfLines = 1
		previewCaptionLabel.adjustsFontForContentSizeCategory = true
		previewCaptionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

		var equipConfig = UIButton.Configuration.filled()
		equipConfig.baseBackgroundColor = CPYColor.activeFill
		equipConfig.baseForegroundColor = CPYColor.onActiveFill
		equipConfig.cornerStyle = .capsule
		equipConfig.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)
		equipConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
			var outgoing = incoming
			outgoing.font = CPYFont.scaled(.footnote, weight: .semibold)
			return outgoing
		}
		equipButton.configuration = equipConfig
		equipButton.accessibilityIdentifier = "storefront.equipButton"
		equipButton.isHidden = true
		equipButton.setContentHuggingPriority(.required, for: .horizontal)
		equipButton.addAction(
			UIAction { [weak self] _ in self?.interactor?.equipSelectedItem() },
			for: .primaryActionTriggered
		)

		previewFooterStack.axis = .horizontal
		previewFooterStack.alignment = .center
		previewFooterStack.distribution = .equalSpacing
		previewFooterStack.spacing = CPYSpacing.sm
		previewFooterStack.translatesAutoresizingMaskIntoConstraints = false
		previewFooterStack.addArrangedSubview(previewCaptionLabel)
		previewFooterStack.addArrangedSubview(equipButton)
		topStack.addArrangedSubview(previewFooterStack)
	}

	private func configureSegmentedControl() {
		segmentedControl.translatesAutoresizingMaskIntoConstraints = false
		segmentedControl.accessibilityIdentifier = "storefront.categoryTabs"
		segmentedControl.selectedSegmentTintColor = CPYStorefrontPalette.cardSurface
		segmentedControl.setTitleTextAttributes(
			[.foregroundColor: CPYColor.textPrimary],
			for: .selected
		)
		segmentedControl.setTitleTextAttributes(
			[.foregroundColor: CPYColor.textSecondary],
			for: .normal
		)
		for (index, tab) in CPYStorefrontTab.allCases.enumerated() {
			segmentedControl.insertSegment(withTitle: CPYL10n.tr(tab.titleKey), at: index, animated: false)
		}
		segmentedControl.selectedSegmentIndex = 0
		segmentedControl.addAction(
			UIAction { [weak self] _ in
				guard let self,
					let tab = CPYStorefrontTab(rawValue: self.segmentedControl.selectedSegmentIndex) else {
					return
				}
				self.interactor?.selectTab(tab)
			},
			for: .valueChanged
		)
		topStack.addArrangedSubview(segmentedControl)
	}

	private func configureCollectionView() {
		collectionView.translatesAutoresizingMaskIntoConstraints = false
		collectionView.backgroundColor = .clear
		collectionView.alwaysBounceVertical = true
		collectionView.dataSource = self
		collectionView.delegate = self
		collectionView.register(
			CPYStorefrontItemCell.self,
			forCellWithReuseIdentifier: CPYStorefrontItemCell.reuseIdentifier
		)
		collectionView.accessibilityIdentifier = "storefront.itemGrid"
		view.addSubview(collectionView)

		emptyStateLabel.font = CPYFont.scaled(.subheadline)
		emptyStateLabel.textColor = CPYColor.textSecondary
		emptyStateLabel.textAlignment = .center
		emptyStateLabel.numberOfLines = 0
		emptyStateLabel.isHidden = true
		emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(emptyStateLabel)
	}

	private func configureConstraints() {
		NSLayoutConstraint.activate([
			topStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: CPYSpacing.sm),
			topStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
			topStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

			headerRow.heightAnchor.constraint(equalToConstant: CPYSpacing.minTouchTarget),
			titleLabel.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
			titleLabel.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
			stampPillView.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor),
			stampPillView.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),

			previewFooterStack.heightAnchor.constraint(greaterThanOrEqualToConstant: 34),

			collectionView.topAnchor.constraint(equalTo: topStack.bottomAnchor, constant: CPYSpacing.xs),
			collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
			collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
			collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

			emptyStateLabel.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
			emptyStateLabel.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor),
			emptyStateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
			emptyStateLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32)
		])
	}

	private func updateGridItemSize(for width: CGFloat) {
		guard let layout = collectionView.collectionViewLayout as? UICollectionViewFlowLayout else { return }
		let horizontalInset = layout.sectionInset.left + layout.sectionInset.right
		let itemWidth = floor((width - horizontalInset - layout.minimumInteritemSpacing) / 2)
		layout.itemSize = CGSize(width: max(120, itemWidth), height: 150)
		layout.invalidateLayout()
	}
}

extension CPYStorefrontViewController: UICollectionViewDataSource, UICollectionViewDelegate {
	/// Returns the number of cosmetic item tiles in the active tab.
	public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
		displayedItems.count
	}

	/// Configures a grid cell for the cosmetic item at `indexPath`.
	public func collectionView(
		_ collectionView: UICollectionView,
		cellForItemAt indexPath: IndexPath
	) -> UICollectionViewCell {
		guard let cell = collectionView.dequeueReusableCell(
			withReuseIdentifier: CPYStorefrontItemCell.reuseIdentifier,
			for: indexPath
		) as? CPYStorefrontItemCell else {
			return UICollectionViewCell()
		}
		cell.configure(with: displayedItems[indexPath.item])
		return cell
	}

	/// Forwards grid tile taps to `interactor?.selectItem(itemId:)`.
	public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
		let item = displayedItems[indexPath.item]
		interactor?.selectItem(itemId: item.id)
	}
}
