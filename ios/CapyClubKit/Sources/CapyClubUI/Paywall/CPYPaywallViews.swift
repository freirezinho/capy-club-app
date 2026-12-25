import UIKit

enum CPYPaywallPalette {
	static let cardBackground = dynamic(light: 0xFFFFFF, dark: 0x2B211C)
	static let cardSelectedBackground = dynamic(light: 0xFDF0E8, dark: 0x38241C)
	static let cardBorder = dynamic(light: 0xE6D8C8, dark: 0x4A3A31)
	static let cardSelectedBorder = dynamic(light: 0xC4522E, dark: 0xF08A68)
	static let pillBackground = dynamic(light: 0xF5E3D8, dark: 0x3D2920)
	static let closeButtonBackground = dynamic(light: 0xEFE4D8, dark: 0x342822)
	static let skeletonFill = dynamic(light: 0xEAE0D5, dark: 0x332721)
	static let skeletonBar = dynamic(light: 0xDDD0C2, dark: 0x45352D)
	static let bannerBackground = dynamic(light: 0xFBF0E6, dark: 0x34251E)

	private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in
			UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? dark : light)
		}
	}
}

final class CPYPaywallPlanCardView: UIControl {
	let productId: String
	private var isSelectedPlan = false
	private let onSelect: (String) -> Void

	private let radioView = UIImageView()
	private let titleLabel = UILabel()
	private let savingsBadgeRow = UIStackView()
	private let savingsBadgeLabel = CPYPaywallPillLabel()
	private let trialLabel = UILabel()
	private let priceLabel = UILabel()
	private let periodLabel = UILabel()

	init(model: CPYPaywallOfferingDisplayModel, onSelect: @escaping (String) -> Void) {
		self.productId = model.productId
		self.onSelect = onSelect
		super.init(frame: .zero)
		setupView()
		apply(model)
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build paywall cards in code")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		updateAppearance()
	}

	func apply(_ model: CPYPaywallOfferingDisplayModel) {
		isSelectedPlan = model.isSelected
		titleLabel.text = model.title
		priceLabel.text = model.priceText
		periodLabel.text = model.periodText

		if let savings = model.savingsBadgeText {
			savingsBadgeLabel.text = savings
			savingsBadgeRow.isHidden = false
		} else {
			savingsBadgeRow.isHidden = true
		}

		if let trial = model.trialBadgeText {
			trialLabel.text = trial
			trialLabel.isHidden = false
		} else {
			trialLabel.isHidden = true
		}

		let symbolName = model.isSelected ? "checkmark.circle.fill" : "circle"
		radioView.image = UIImage(systemName: symbolName)
		radioView.tintColor = model.isSelected ? CPYPaywallPalette.cardSelectedBorder : UIColor.cpy.textSecondary

		isAccessibilityElement = true
		accessibilityIdentifier = "paywall.plan.\(model.planKind.accessibilityKey)"
		accessibilityTraits = model.isSelected ? [.button, .selected] : [.button]
		accessibilityLabel = [model.title, model.priceText, model.periodText, model.savingsBadgeText, model.trialBadgeText]
			.compactMap { $0 }
			.joined(separator: ", ")

		updateAppearance()
	}

	private func setupView() {
		layer.cornerRadius = 16
		layer.borderWidth = 1
		configureLabels()

		savingsBadgeRow.axis = .horizontal
		savingsBadgeRow.alignment = .center
		savingsBadgeRow.addArrangedSubview(savingsBadgeLabel)
		savingsBadgeRow.addArrangedSubview(UIView())

		let leftStack = UIStackView(arrangedSubviews: [titleLabel, savingsBadgeRow, trialLabel])
		leftStack.axis = .vertical
		leftStack.spacing = CPYSpacing.xs

		let priceStack = UIStackView(arrangedSubviews: [priceLabel, periodLabel])
		priceStack.axis = .vertical
		priceStack.alignment = .trailing
		priceStack.spacing = 2

		let rootStack = UIStackView(arrangedSubviews: [radioView, leftStack, priceStack])
		rootStack.axis = .horizontal
		rootStack.alignment = .center
		rootStack.spacing = 12
		rootStack.isUserInteractionEnabled = false
		rootStack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(rootStack)

		NSLayoutConstraint.activate([
			radioView.widthAnchor.constraint(equalToConstant: 24),
			radioView.heightAnchor.constraint(equalToConstant: 24),
			rootStack.topAnchor.constraint(equalTo: topAnchor, constant: 14),
			rootStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
			rootStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
			rootStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
			heightAnchor.constraint(greaterThanOrEqualToConstant: 64)
		])

		addTarget(self, action: #selector(handleTap), for: .touchUpInside)
	}

	private func configureLabels() {
		radioView.contentMode = .scaleAspectFit
		radioView.setContentHuggingPriority(.required, for: .horizontal)
		radioView.setContentCompressionResistancePriority(.required, for: .horizontal)

		titleLabel.font = CPYFont.scaled(.headline, weight: .semibold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		titleLabel.adjustsFontForContentSizeCategory = true
		titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

		savingsBadgeLabel.font = CPYFont.scaled(.caption2, weight: .bold)
		savingsBadgeLabel.textColor = UIColor.cpy.onActiveFill
		savingsBadgeLabel.backgroundColor = UIColor.cpy.activeFill
		savingsBadgeLabel.layer.cornerRadius = 8
		savingsBadgeLabel.layer.masksToBounds = true
		savingsBadgeLabel.adjustsFontForContentSizeCategory = true
		savingsBadgeLabel.setContentHuggingPriority(.required, for: .horizontal)
		savingsBadgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

		trialLabel.font = CPYFont.scaled(.caption1, weight: .semibold)
		trialLabel.textColor = UIColor.cpy.accentText
		trialLabel.numberOfLines = 0
		trialLabel.adjustsFontForContentSizeCategory = true

		priceLabel.font = CPYFont.scaled(.headline, weight: .bold)
		priceLabel.textColor = UIColor.cpy.textPrimary
		priceLabel.textAlignment = .right
		priceLabel.adjustsFontForContentSizeCategory = true
		priceLabel.setContentHuggingPriority(.required, for: .horizontal)
		priceLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

		periodLabel.font = CPYFont.scaled(.caption1)
		periodLabel.textColor = UIColor.cpy.textSecondary
		periodLabel.textAlignment = .right
		periodLabel.adjustsFontForContentSizeCategory = true
		periodLabel.setContentHuggingPriority(.required, for: .horizontal)
		periodLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
	}

	private func updateAppearance() {
		backgroundColor = isSelectedPlan ? CPYPaywallPalette.cardSelectedBackground : CPYPaywallPalette.cardBackground
		let border = isSelectedPlan ? CPYPaywallPalette.cardSelectedBorder : CPYPaywallPalette.cardBorder
		layer.borderColor = border.resolvedColor(with: traitCollection).cgColor
		layer.borderWidth = isSelectedPlan ? 2 : 1
	}

	@objc private func handleTap() {
		onSelect(productId)
	}
}

final class CPYPaywallPillLabel: UILabel {
	var textInsets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)

	override func drawText(in rect: CGRect) {
		super.drawText(in: rect.inset(by: textInsets))
	}

	override var intrinsicContentSize: CGSize {
		let size = super.intrinsicContentSize
		return CGSize(
			width: size.width + textInsets.left + textInsets.right,
			height: size.height + textInsets.top + textInsets.bottom
		)
	}
}

final class CPYPaywallTrialReminderRow: UIView {
	let toggleSwitch = UISwitch()
	var onToggle: ((Bool) -> Void)?

	private let iconView = UIImageView(image: UIImage(systemName: "bell.badge"))
	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build trial reminder row in code")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		updateBorder()
	}

	func configure(title: String, subtitle: String, isOn: Bool) {
		titleLabel.text = title
		subtitleLabel.text = subtitle
		if toggleSwitch.isOn != isOn {
			toggleSwitch.isOn = isOn
		}
		toggleSwitch.accessibilityLabel = title
	}

	private func setupView() {
		backgroundColor = CPYPaywallPalette.cardBackground
		layer.cornerRadius = 14
		layer.borderWidth = 1
		updateBorder()

		iconView.tintColor = UIColor.cpy.accentText
		iconView.contentMode = .scaleAspectFit
		iconView.setContentHuggingPriority(.required, for: .horizontal)

		titleLabel.font = CPYFont.scaled(.subheadline, weight: .semibold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		titleLabel.numberOfLines = 0
		titleLabel.adjustsFontForContentSizeCategory = true

		subtitleLabel.font = CPYFont.scaled(.caption1)
		subtitleLabel.textColor = UIColor.cpy.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.adjustsFontForContentSizeCategory = true

		toggleSwitch.onTintColor = UIColor.cpy.activeFill
		toggleSwitch.accessibilityIdentifier = "paywall.trialReminderSwitch"
		toggleSwitch.addTarget(self, action: #selector(handleSwitchChanged), for: .valueChanged)
		toggleSwitch.setContentHuggingPriority(.required, for: .horizontal)
		toggleSwitch.setContentCompressionResistancePriority(.required, for: .horizontal)

		let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
		textStack.axis = .vertical
		textStack.spacing = 2

		let rowStack = UIStackView(arrangedSubviews: [iconView, textStack, toggleSwitch])
		rowStack.axis = .horizontal
		rowStack.alignment = .center
		rowStack.spacing = 12
		rowStack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(rowStack)

		NSLayoutConstraint.activate([
			iconView.widthAnchor.constraint(equalToConstant: 22),
			iconView.heightAnchor.constraint(equalToConstant: 22),
			rowStack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
			rowStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
			rowStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
			rowStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
		])
	}

	private func updateBorder() {
		layer.borderColor = CPYPaywallPalette.cardBorder.resolvedColor(with: traitCollection).cgColor
	}

	@objc private func handleSwitchChanged() {
		onToggle?(toggleSwitch.isOn)
	}
}

final class CPYPaywallBannerView: UIView {
	private let iconView = UIImageView()
	private let messageLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build paywall banner in code")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		updateBorder()
	}

	func apply(banner: CPYPaywallStatusBanner, message: String?) {
		guard let message, banner != .none else {
			isHidden = true
			return
		}
		isHidden = false
		messageLabel.text = message
		iconView.image = UIImage(systemName: symbolName(for: banner))
		accessibilityLabel = message
	}

	private func symbolName(for banner: CPYPaywallStatusBanner) -> String {
		switch banner {
		case .none: return "info.circle"
		case .pendingApproval: return "clock.badge.questionmark"
		case .restoreSuccess: return "checkmark.circle.fill"
		case .restoreEmpty: return "info.circle"
		case .error: return "exclamationmark.triangle.fill"
		}
	}

	private func setupView() {
		backgroundColor = CPYPaywallPalette.bannerBackground
		layer.cornerRadius = 12
		layer.borderWidth = 1
		updateBorder()

		iconView.tintColor = UIColor.cpy.accentText
		iconView.contentMode = .scaleAspectFit
		iconView.setContentHuggingPriority(.required, for: .horizontal)

		messageLabel.font = CPYFont.scaled(.footnote, weight: .medium)
		messageLabel.textColor = UIColor.cpy.textPrimary
		messageLabel.numberOfLines = 0
		messageLabel.adjustsFontForContentSizeCategory = true

		let stack = UIStackView(arrangedSubviews: [iconView, messageLabel])
		stack.axis = .horizontal
		stack.alignment = .top
		stack.spacing = 10
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			iconView.widthAnchor.constraint(equalToConstant: 20),
			iconView.heightAnchor.constraint(equalToConstant: 20),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
		])
	}

	private func updateBorder() {
		layer.borderColor = CPYPaywallPalette.cardSelectedBorder.resolvedColor(with: traitCollection).cgColor
	}
}

final class CPYPaywallSkeletonView: UIView {
	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build skeleton view in code")
	}

	private func setupView() {
		let stack = UIStackView(arrangedSubviews: [
			makeCardPlaceholder(),
			makeCardPlaceholder(),
			makeCardPlaceholder(),
			makeCtaPlaceholder()
		])
		stack.axis = .vertical
		stack.spacing = 12
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.topAnchor.constraint(equalTo: topAnchor),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor)
		])
	}

	private func makeCardPlaceholder() -> UIView {
		let container = UIView()
		container.backgroundColor = CPYPaywallPalette.skeletonFill
		container.layer.cornerRadius = 16
		container.translatesAutoresizingMaskIntoConstraints = false

		let leftTop = makeBar(width: 110, height: 14)
		let leftBottom = makeBar(width: 82, height: 10)
		let rightBar = makeBar(width: 68, height: 16)

		let leftStack = UIStackView(arrangedSubviews: [leftTop, leftBottom])
		leftStack.axis = .vertical
		leftStack.alignment = .leading
		leftStack.spacing = 8
		leftStack.translatesAutoresizingMaskIntoConstraints = false

		container.addSubview(leftStack)
		container.addSubview(rightBar)

		NSLayoutConstraint.activate([
			container.heightAnchor.constraint(equalToConstant: 70),
			leftStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
			leftStack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
			rightBar.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
			rightBar.centerYAnchor.constraint(equalTo: container.centerYAnchor)
		])
		return container
	}

	private func makeCtaPlaceholder() -> UIView {
		let cta = UIView()
		cta.backgroundColor = CPYPaywallPalette.skeletonFill
		cta.layer.cornerRadius = 14
		cta.translatesAutoresizingMaskIntoConstraints = false
		cta.heightAnchor.constraint(equalToConstant: 52).isActive = true
		return cta
	}

	private func makeBar(width: CGFloat, height: CGFloat) -> UIView {
		let bar = UIView()
		bar.backgroundColor = CPYPaywallPalette.skeletonBar
		bar.layer.cornerRadius = height / 2
		bar.translatesAutoresizingMaskIntoConstraints = false
		NSLayoutConstraint.activate([
			bar.widthAnchor.constraint(equalToConstant: width),
			bar.heightAnchor.constraint(equalToConstant: height)
		])
		return bar
	}
}
