import UIKit

/// Header displaying mascot name, weekly rhythm progress pill, and Club Stamp balance.
final class CPYHomeHeaderView: UIView {
	private enum PaletteHex {
		static let pillLight: UInt32 = 0xFFFFFF
		static let pillDark: UInt32 = 0x2B201B
		static let borderLight: UInt32 = 0xEADCD0
		static let borderDark: UInt32 = 0x45352C
	}

	private let titleLabel = UILabel()
	private let weeklyPillLabel = UILabel()
	private let stampContainer = UIView()
	private let stampIcon = UIImageView()
	private let stampLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		configure()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
			applyBorder()
		}
	}

	func apply(viewModel: CPYHomeViewModel) {
		titleLabel.text = viewModel.mascotName
		weeklyPillLabel.text = viewModel.weeklyProgressText
		stampLabel.text = viewModel.stampBalanceText
		stampContainer.accessibilityLabel = viewModel.stampBalanceAccessibilityLabel
	}

	private func configure() {
		titleLabel.font = CPYFont.scaled(.title2, weight: .bold)
		titleLabel.textColor = CPYColor.textPrimary
		titleLabel.adjustsFontForContentSizeCategory = true

		weeklyPillLabel.font = CPYFont.scaled(.caption1, weight: .medium)
		weeklyPillLabel.textColor = CPYColor.textSecondary
		weeklyPillLabel.adjustsFontForContentSizeCategory = true

		let leftStack = UIStackView(arrangedSubviews: [titleLabel, weeklyPillLabel])
		leftStack.axis = .vertical
		leftStack.spacing = 2

		stampContainer.backgroundColor = dynamicColor(light: PaletteHex.pillLight, dark: PaletteHex.pillDark)
		stampContainer.layer.cornerRadius = 16
		stampContainer.layer.borderWidth = 1
		stampContainer.isAccessibilityElement = true
		applyBorder()

		stampIcon.image = UIImage(systemName: "seal.fill")
		stampIcon.tintColor = CPYColor.activeFill
		stampIcon.contentMode = .scaleAspectFit

		stampLabel.font = CPYFont.scaled(.subheadline, weight: .bold)
		stampLabel.textColor = CPYColor.textPrimary
		stampLabel.adjustsFontForContentSizeCategory = true

		let stampStack = UIStackView(arrangedSubviews: [stampIcon, stampLabel])
		stampStack.translatesAutoresizingMaskIntoConstraints = false
		stampStack.axis = .horizontal
		stampStack.spacing = CPYSpacing.xs
		stampStack.alignment = .center
		stampContainer.addSubview(stampStack)

		let row = UIStackView(arrangedSubviews: [leftStack, stampContainer])
		row.translatesAutoresizingMaskIntoConstraints = false
		row.axis = .horizontal
		row.alignment = .center
		row.distribution = .equalSpacing
		addSubview(row)

		NSLayoutConstraint.activate([
			row.leadingAnchor.constraint(equalTo: leadingAnchor),
			row.trailingAnchor.constraint(equalTo: trailingAnchor),
			row.topAnchor.constraint(equalTo: topAnchor),
			row.bottomAnchor.constraint(equalTo: bottomAnchor),
			stampIcon.widthAnchor.constraint(equalToConstant: 16),
			stampIcon.heightAnchor.constraint(equalToConstant: 16),
			stampStack.leadingAnchor.constraint(equalTo: stampContainer.leadingAnchor, constant: CPYSpacing.sm),
			stampStack.trailingAnchor.constraint(equalTo: stampContainer.trailingAnchor, constant: -CPYSpacing.sm),
			stampStack.topAnchor.constraint(equalTo: stampContainer.topAnchor, constant: CPYSpacing.xs + 2),
			stampStack.bottomAnchor.constraint(equalTo: stampContainer.bottomAnchor, constant: -(CPYSpacing.xs + 2))
		])
	}

	private func applyBorder() {
		stampContainer.layer.borderColor = dynamicColor(light: PaletteHex.borderLight, dark: PaletteHex.borderDark).cgColor
	}

	private func dynamicColor(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? dark : light) }
	}
}

/// Single deterministic Home priority slot rendering Steps Tier 2b, batch claims, or notices.
final class CPYHomePriorityCardView: UIView {
	private enum PaletteHex {
		static let cardLight: UInt32 = 0xFFFFFF
		static let cardDark: UInt32 = 0x2B201B
		static let borderLight: UInt32 = 0xEADCD0
		static let borderDark: UInt32 = 0x45352C
	}

	var onAction: ((CPYHomePriorityCardAction) -> Void)?

	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let progressView = UIProgressView(progressViewStyle: .default)
	private let statusLabel = UILabel()
	private let actionButton = UIButton(type: .system)
	private var currentAction: CPYHomePriorityCardAction?

	override init(frame: CGRect) {
		super.init(frame: frame)
		configure()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
			applyBorder()
		}
	}

	func apply(model: CPYHomePriorityCardViewModel?) {
		guard let model else {
			isHidden = true
			currentAction = nil
			return
		}
		isHidden = false
		titleLabel.text = model.title
		subtitleLabel.text = model.subtitle
		if let progress = model.progress {
			progressView.isHidden = false
			progressView.setProgress(progress, animated: false)
		} else {
			progressView.isHidden = true
		}
		statusLabel.isHidden = model.statusBadgeText == nil
		statusLabel.text = model.statusBadgeText
		currentAction = model.action
		actionButton.isHidden = model.actionTitle == nil || model.action == nil
		actionButton.setTitle(model.actionTitle, for: .normal)
	}

	private func configure() {
		backgroundColor = dynamicColor(light: PaletteHex.cardLight, dark: PaletteHex.cardDark)
		layer.cornerRadius = 18
		layer.borderWidth = 1
		applyBorder()

		titleLabel.font = CPYFont.scaled(.headline, weight: .semibold)
		titleLabel.textColor = CPYColor.textPrimary
		titleLabel.adjustsFontForContentSizeCategory = true

		subtitleLabel.font = CPYFont.scaled(.subheadline)
		subtitleLabel.textColor = CPYColor.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.adjustsFontForContentSizeCategory = true

		progressView.trackTintColor = CPYColor.minimumDayRing.withAlphaComponent(0.22)
		progressView.progressTintColor = CPYColor.minimumDayRing

		statusLabel.font = CPYFont.scaled(.caption1, weight: .semibold)
		statusLabel.textColor = CPYColor.accentText
		statusLabel.adjustsFontForContentSizeCategory = true

		var config = UIButton.Configuration.filled()
		config.baseBackgroundColor = CPYColor.activeFill
		config.baseForegroundColor = CPYColor.onActiveFill
		config.cornerStyle = .medium
		actionButton.configuration = config
		actionButton.addTarget(self, action: #selector(handleTap), for: .touchUpInside)

		let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, progressView, statusLabel, actionButton])
		stack.translatesAutoresizingMaskIntoConstraints = false
		stack.axis = .vertical
		stack.spacing = CPYSpacing.sm
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CPYSpacing.md),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CPYSpacing.md),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: CPYSpacing.md),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CPYSpacing.md),
			actionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget)
		])
	}

	@objc private func handleTap() {
		if let currentAction { onAction?(currentAction) }
	}

	private func applyBorder() {
		layer.borderColor = dynamicColor(light: PaletteHex.borderLight, dark: PaletteHex.borderDark).cgColor
	}

	private func dynamicColor(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? dark : light) }
	}
}

/// Non-blocking 5-second undo toast displayed after a 2-tap today-only workout log.
final class CPYHomeUndoBannerView: UIView {
	private enum PaletteHex {
		static let bgLight: UInt32 = 0x2B1D16
		static let bgDark: UInt32 = 0x3A2A22
		static let action: UInt32 = 0xF08A68
	}

	var onUndo: (() -> Void)?
	private let messageLabel = UILabel()
	let undoButton = UIButton(type: .system)

	override init(frame: CGRect) {
		super.init(frame: frame)
		isHidden = true
		layer.cornerRadius = 14
		backgroundColor = UIColor { traits in
			UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? PaletteHex.bgDark : PaletteHex.bgLight)
		}

		messageLabel.font = CPYFont.scaled(.subheadline, weight: .medium)
		messageLabel.textColor = CPYColor.onActiveFill
		messageLabel.numberOfLines = 2
		messageLabel.adjustsFontForContentSizeCategory = true

		undoButton.titleLabel?.font = CPYFont.scaled(.subheadline, weight: .bold)
		undoButton.setTitleColor(UIColor.cpy.color(hex: PaletteHex.action), for: .normal)
		undoButton.setContentHuggingPriority(.required, for: .horizontal)
		undoButton.accessibilityIdentifier = "home.undo.button"
		undoButton.addTarget(self, action: #selector(handleUndo), for: .touchUpInside)

		let stack = UIStackView(arrangedSubviews: [messageLabel, undoButton])
		stack.translatesAutoresizingMaskIntoConstraints = false
		stack.axis = .horizontal
		stack.spacing = CPYSpacing.sm
		stack.alignment = .center
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CPYSpacing.md),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CPYSpacing.md),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: CPYSpacing.sm),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CPYSpacing.sm),
			undoButton.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	func apply(message: String?, actionTitle: String) {
		guard let message else {
			isHidden = true
			return
		}
		isHidden = false
		messageLabel.text = message
		undoButton.setTitle(actionTitle, for: .normal)
		accessibilityLabel = message
	}

	@objc private func handleUndo() {
		onUndo?()
	}
}

/// Adaptive dock exposing secondary Home navigation destinations.
final class CPYHomeDockView: UIView {
	private enum PaletteHex {
		static let bgLight: UInt32 = 0xFFFFFF
		static let bgDark: UInt32 = 0x2B201B
		static let borderLight: UInt32 = 0xEADCD0
		static let borderDark: UInt32 = 0x45352C
	}

	var onSelectDestination: ((CPYHomeDockDestination) -> Void)?
	private let stack = UIStackView()
	private var destinations: [CPYHomeDockDestination] = []

	override init(frame: CGRect) {
		super.init(frame: frame)
		backgroundColor = dynamicColor(light: PaletteHex.bgLight, dark: PaletteHex.bgDark)
		layer.cornerRadius = 20
		layer.borderWidth = 1
		applyBorder()

		stack.translatesAutoresizingMaskIntoConstraints = false
		stack.axis = .horizontal
		stack.distribution = .fillEqually
		stack.spacing = 2
		addSubview(stack)
		NSLayoutConstraint.activate([
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CPYSpacing.xs),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CPYSpacing.xs),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: CPYSpacing.xs),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CPYSpacing.xs)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
			applyBorder()
		}
	}

	func apply(items: [CPYHomeDockItemViewModel]) {
		destinations = items.map(\.destination)
		stack.arrangedSubviews.forEach {
			stack.removeArrangedSubview($0)
			$0.removeFromSuperview()
		}
		for (index, item) in items.enumerated() {
			let button = UIButton(type: .system)
			var config = UIButton.Configuration.plain()
			config.image = UIImage(systemName: item.symbolName)
			config.title = item.title
			config.imagePlacement = .top
			config.imagePadding = 2
			config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 2, bottom: 6, trailing: 2)
			config.baseForegroundColor = item.isHighlighted ? CPYColor.accentText : CPYColor.textPrimary
			config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
				var updated = incoming
				updated.font = CPYFont.scaled(.caption2, weight: item.isHighlighted ? .semibold : .medium)
				return updated
			}
			button.configuration = config
			button.tag = index
			button.accessibilityIdentifier = "home.dock.\(item.destination.rawValue)"
			button.addTarget(self, action: #selector(handleTap(_:)), for: .touchUpInside)
			button.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget).isActive = true
			stack.addArrangedSubview(button)
		}
	}

	@objc private func handleTap(_ sender: UIButton) {
		guard destinations.indices.contains(sender.tag) else { return }
		onSelectDestination?(destinations[sender.tag])
	}

	private func applyBorder() {
		layer.borderColor = dynamicColor(light: PaletteHex.borderLight, dark: PaletteHex.borderDark).cgColor
	}

	private func dynamicColor(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? dark : light) }
	}
}

/// Modal sheet allowing 2-tap today-only retroactive workout logging.
public final class CPYHomeModalityPickerViewController: UIViewController {
	private let options: [CPYHomeModalityOptionViewModel]
	private let pickerTitle: String
	private let pickerSubtitle: String
	private let cancelTitle: String
	private let onSelect: (CPYHomeWorkoutModality) -> Void

	/// Creates a modality picker sheet configured with localized options.
	public init(
		title: String,
		subtitle: String,
		cancelTitle: String,
		options: [CPYHomeModalityOptionViewModel],
		onSelect: @escaping (CPYHomeWorkoutModality) -> Void
	) {
		self.pickerTitle = title
		self.pickerSubtitle = subtitle
		self.cancelTitle = cancelTitle
		self.options = options
		self.onSelect = onSelect
		super.init(nibName: nil, bundle: nil)
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override public func viewDidLoad() {
		super.viewDidLoad()
		view.backgroundColor = CPYColor.background

		let titleLabel = UILabel()
		titleLabel.font = CPYFont.scaled(.title3, weight: .bold)
		titleLabel.textColor = CPYColor.textPrimary
		titleLabel.text = pickerTitle

		let subtitleLabel = UILabel()
		subtitleLabel.font = CPYFont.scaled(.subheadline)
		subtitleLabel.textColor = CPYColor.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.text = pickerSubtitle

		let grid = UIStackView()
		grid.axis = .vertical
		grid.spacing = CPYSpacing.sm

		for chunkStart in stride(from: 0, to: options.count, by: 2) {
			let row = UIStackView()
			row.axis = .horizontal
			row.spacing = CPYSpacing.sm
			row.distribution = .fillEqually
			for offset in 0..<2 {
				let index = chunkStart + offset
				if options.indices.contains(index) {
					row.addArrangedSubview(makeOptionButton(option: options[index], tag: index))
				} else {
					row.addArrangedSubview(UIView())
				}
			}
			grid.addArrangedSubview(row)
		}

		let cancelButton = UIButton(type: .system)
		cancelButton.setTitle(cancelTitle, for: .normal)
		cancelButton.setTitleColor(CPYColor.textSecondary, for: .normal)
		cancelButton.addTarget(self, action: #selector(handleCancel), for: .touchUpInside)
		cancelButton.heightAnchor.constraint(greaterThanOrEqualToConstant: CPYSpacing.minTouchTarget).isActive = true

		let scroll = UIScrollView()
		scroll.translatesAutoresizingMaskIntoConstraints = false
		let content = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, grid, cancelButton])
		content.translatesAutoresizingMaskIntoConstraints = false
		content.axis = .vertical
		content.spacing = CPYSpacing.md
		scroll.addSubview(content)
		view.addSubview(scroll)

		NSLayoutConstraint.activate([
			scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
			scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
			scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
			scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
			content.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: CPYSpacing.md),
			content.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -CPYSpacing.md),
			content.topAnchor.constraint(equalTo: scroll.topAnchor, constant: CPYSpacing.lg),
			content.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -CPYSpacing.lg),
			content.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -(CPYSpacing.md * 2))
		])
	}

	private func makeOptionButton(option: CPYHomeModalityOptionViewModel, tag: Int) -> UIButton {
		let button = UIButton(type: .system)
		var config = UIButton.Configuration.tinted()
		config.title = option.title
		config.image = UIImage(systemName: option.symbolName)
		config.imagePadding = CPYSpacing.xs
		config.baseBackgroundColor = CPYColor.activeFill.withAlphaComponent(0.14)
		config.baseForegroundColor = CPYColor.textPrimary
		config.cornerStyle = .medium
		button.configuration = config
		button.tag = tag
		button.accessibilityIdentifier = "home.picker.\(option.modality.rawValue)"
		button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
		button.addTarget(self, action: #selector(handleOptionTap(_:)), for: .touchUpInside)
		return button
	}

	@objc private func handleOptionTap(_ sender: UIButton) {
		guard options.indices.contains(sender.tag) else { return }
		let modality = options[sender.tag].modality
		dismiss(animated: !CPYMotion.isReduceMotionEnabled) { [onSelect] in
			onSelect(modality)
		}
	}

	@objc private func handleCancel() {
		dismiss(animated: !CPYMotion.isReduceMotionEnabled)
	}
}
