import UIKit

enum CPYOnboardingPalette {
	static let cardBackground = dynamic(light: 0xFFFFFF, dark: 0x2B211C)
	static let cardSelectedBackground = dynamic(light: 0xFDF0E8, dark: 0x38241C)
	static let cardBorder = dynamic(light: 0xE6D8C8, dark: 0x4A3A31)
	static let cardSelectedBorder = dynamic(light: 0xC4522E, dark: 0xF08A68)
	static let pillBackground = dynamic(light: 0xF5E3D8, dark: 0x3D2920)
	static let trackBackground = dynamic(light: 0xEADCD0, dark: 0x3A2C25)
	static let backButtonBackground = dynamic(light: 0xEFE4D8, dark: 0x342822)
	static let noticeBackground = dynamic(light: 0xFBF0E6, dark: 0x34251E)

	private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in
			UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? dark : light)
		}
	}
}

final class CPYOnboardingStepProgressView: UIView {
	private let stepLabel = UILabel()
	private var segmentViews: [UIView] = []

	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build onboarding progress view in code")
	}

	func apply(step: CPYOnboardingStep, indicatorText: String) {
		stepLabel.text = indicatorText
		for (index, segment) in segmentViews.enumerated() {
			segment.backgroundColor = index < step.stepNumber
				? UIColor.cpy.activeFill
				: CPYOnboardingPalette.trackBackground
		}
		isAccessibilityElement = true
		accessibilityLabel = indicatorText
	}

	private func setupView() {
		stepLabel.font = CPYFont.scaled(.footnote, weight: .semibold)
		stepLabel.textColor = UIColor.cpy.textSecondary
		stepLabel.adjustsFontForContentSizeCategory = true
		stepLabel.textAlignment = .center

		let barStack = UIStackView()
		barStack.axis = .horizontal
		barStack.spacing = CPYSpacing.sm
		barStack.distribution = .fillEqually

		segmentViews = (0..<CPYOnboardingStep.totalSteps).map { _ in
			let segment = UIView()
			segment.layer.cornerRadius = 3
			segment.translatesAutoresizingMaskIntoConstraints = false
			segment.heightAnchor.constraint(equalToConstant: 6).isActive = true
			barStack.addArrangedSubview(segment)
			return segment
		}

		let stack = UIStackView(arrangedSubviews: [barStack, stepLabel])
		stack.axis = .vertical
		stack.spacing = CPYSpacing.xs
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.topAnchor.constraint(equalTo: topAnchor),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor)
		])
	}
}

final class CPYOnboardingEmblemView: UIView {
	private let iconView = UIImageView()

	init(systemName: String) {
		super.init(frame: .zero)
		setupView(systemName: systemName)
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build onboarding emblem view in code")
	}

	private func setupView(systemName: String) {
		backgroundColor = CPYOnboardingPalette.pillBackground
		layer.cornerRadius = 40
		translatesAutoresizingMaskIntoConstraints = false

		let config = UIImage.SymbolConfiguration(pointSize: 34, weight: .semibold)
		iconView.image = UIImage(systemName: systemName, withConfiguration: config)
		iconView.tintColor = UIColor.cpy.accentText
		iconView.contentMode = .scaleAspectFit
		iconView.translatesAutoresizingMaskIntoConstraints = false
		addSubview(iconView)

		NSLayoutConstraint.activate([
			widthAnchor.constraint(equalToConstant: 80),
			heightAnchor.constraint(equalToConstant: 80),
			iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
			iconView.centerYAnchor.constraint(equalTo: centerYAnchor)
		])
	}
}

final class CPYOnboardingNameStepView: UIView {
	let textField = UITextField()
	var onNameChanged: ((String) -> Void)?

	private let emblemView = CPYOnboardingEmblemView(systemName: "pawprint.fill")
	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let helperLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build onboarding name step in code")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		textField.layer.borderColor = CPYOnboardingPalette.cardBorder.cgColor
	}

	func apply(_ model: CPYOnboardingViewModel) {
		titleLabel.text = model.nameTitle
		subtitleLabel.text = model.nameSubtitle
		helperLabel.text = model.nameHelperText
		textField.placeholder = model.namePlaceholder
		textField.accessibilityLabel = model.nameInputAccessibilityLabel
		textField.isEnabled = !model.isSubmitting
		if textField.text != model.mascotNameInput {
			textField.text = model.mascotNameInput
		}
	}

	private func setupView() {
		let emblemRow = UIStackView(arrangedSubviews: [emblemView])
		emblemRow.alignment = .center

		titleLabel.font = CPYFont.scaled(.title2, weight: .bold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		titleLabel.numberOfLines = 0
		titleLabel.adjustsFontForContentSizeCategory = true

		subtitleLabel.font = CPYFont.scaled(.subheadline)
		subtitleLabel.textColor = UIColor.cpy.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.adjustsFontForContentSizeCategory = true

		textField.font = CPYFont.scaled(.body, weight: .medium)
		textField.textColor = UIColor.cpy.textPrimary
		textField.backgroundColor = CPYOnboardingPalette.cardBackground
		textField.layer.cornerRadius = 14
		textField.layer.borderWidth = 1
		textField.layer.borderColor = CPYOnboardingPalette.cardBorder.cgColor
		textField.autocapitalizationType = .words
		textField.autocorrectionType = .no
		textField.returnKeyType = .done
		textField.clearButtonMode = .whileEditing
		textField.adjustsFontForContentSizeCategory = true
		textField.accessibilityIdentifier = "onboarding.nameTextField"
		textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: CPYSpacing.md, height: 1))
		textField.leftViewMode = .always
		textField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: CPYSpacing.sm, height: 1))
		textField.rightViewMode = .unlessEditing
		textField.addAction(
			UIAction { [weak self] _ in
				guard let self else { return }
				self.onNameChanged?(self.textField.text ?? "")
			},
			for: .editingChanged
		)
		textField.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true

		helperLabel.font = CPYFont.scaled(.footnote)
		helperLabel.textColor = UIColor.cpy.textSecondary
		helperLabel.numberOfLines = 0
		helperLabel.adjustsFontForContentSizeCategory = true

		let stack = UIStackView(arrangedSubviews: [
			emblemRow,
			titleLabel,
			subtitleLabel,
			textField,
			helperLabel
		])
		stack.axis = .vertical
		stack.spacing = 14
		stack.setCustomSpacing(CPYSpacing.lg, after: emblemRow)
		stack.setCustomSpacing(CPYSpacing.sm, after: titleLabel)
		stack.setCustomSpacing(CPYSpacing.sm, after: textField)
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.topAnchor.constraint(equalTo: topAnchor),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor)
		])
	}
}

final class CPYOnboardingGoalOptionButton: UIControl {
	let value: Int
	private var isOptionSelected = false
	private let onSelect: (Int) -> Void
	private let valueLabel = UILabel()

	init(value: Int, onSelect: @escaping (Int) -> Void) {
		self.value = value
		self.onSelect = onSelect
		super.init(frame: .zero)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build onboarding goal pill in code")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		updateAppearance()
	}

	func apply(_ option: CPYOnboardingGoalOption, isEnabled: Bool) {
		isOptionSelected = option.isSelected
		self.isEnabled = isEnabled
		valueLabel.text = option.title
		isAccessibilityElement = true
		accessibilityIdentifier = "onboarding.goal.\(option.value)"
		accessibilityLabel = option.accessibilityLabel
		accessibilityTraits = option.isSelected ? [.button, .selected] : [.button]
		updateAppearance()
	}

	private func setupView() {
		layer.cornerRadius = 14
		layer.borderWidth = 1

		valueLabel.font = CPYFont.scaled(.headline, weight: .bold)
		valueLabel.textAlignment = .center
		valueLabel.adjustsFontForContentSizeCategory = true
		valueLabel.translatesAutoresizingMaskIntoConstraints = false
		addSubview(valueLabel)

		addAction(UIAction { [weak self] _ in
			guard let self else { return }
			self.onSelect(self.value)
		}, for: .primaryActionTriggered)

		NSLayoutConstraint.activate([
			heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
			valueLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
			valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
			valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: CPYSpacing.xs),
			valueLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -CPYSpacing.xs)
		])
	}

	private func updateAppearance() {
		backgroundColor = isOptionSelected
			? CPYOnboardingPalette.cardSelectedBackground
			: CPYOnboardingPalette.cardBackground
		layer.borderColor = (isOptionSelected
			? CPYOnboardingPalette.cardSelectedBorder
			: CPYOnboardingPalette.cardBorder).cgColor
		layer.borderWidth = isOptionSelected ? 2 : 1
		valueLabel.textColor = isOptionSelected ? UIColor.cpy.accentText : UIColor.cpy.textPrimary
	}
}

final class CPYOnboardingGoalStepView: UIView {
	var onSelectGoal: ((Int) -> Void)?

	private let emblemView = CPYOnboardingEmblemView(systemName: "calendar.circle.fill")
	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let summaryLabel = UILabel()
	private let reassuranceLabel = UILabel()
	private var optionButtons: [CPYOnboardingGoalOptionButton] = []

	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build onboarding goal step in code")
	}

	func apply(_ model: CPYOnboardingViewModel) {
		titleLabel.text = model.goalTitle
		subtitleLabel.text = model.goalSubtitle
		summaryLabel.text = model.goalSelectedSummary
		reassuranceLabel.text = model.goalReassuranceText
		for (button, option) in zip(optionButtons, model.goalOptions) {
			button.apply(option, isEnabled: !model.isSubmitting)
		}
	}

	private func setupView() {
		let emblemRow = UIStackView(arrangedSubviews: [emblemView])
		emblemRow.alignment = .center

		titleLabel.font = CPYFont.scaled(.title2, weight: .bold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		titleLabel.numberOfLines = 0
		titleLabel.adjustsFontForContentSizeCategory = true

		subtitleLabel.font = CPYFont.scaled(.subheadline)
		subtitleLabel.textColor = UIColor.cpy.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.adjustsFontForContentSizeCategory = true

		optionButtons = CPYOnboardingDefaults.weeklyGoalRange.map { value in
			CPYOnboardingGoalOptionButton(value: value) { [weak self] selected in
				self?.onSelectGoal?(selected)
			}
		}

		let firstRow = UIStackView(arrangedSubviews: Array(optionButtons.prefix(4)))
		firstRow.axis = .horizontal
		firstRow.spacing = CPYSpacing.sm
		firstRow.distribution = .fillEqually

		let secondRow = UIStackView(arrangedSubviews: Array(optionButtons.dropFirst(4)))
		secondRow.axis = .horizontal
		secondRow.spacing = CPYSpacing.sm
		secondRow.distribution = .fillEqually

		let gridStack = UIStackView(arrangedSubviews: [firstRow, secondRow])
		gridStack.axis = .vertical
		gridStack.spacing = CPYSpacing.sm

		summaryLabel.font = CPYFont.scaled(.headline, weight: .semibold)
		summaryLabel.textColor = UIColor.cpy.accentText
		summaryLabel.textAlignment = .center
		summaryLabel.numberOfLines = 0
		summaryLabel.adjustsFontForContentSizeCategory = true

		reassuranceLabel.font = CPYFont.scaled(.footnote)
		reassuranceLabel.textColor = UIColor.cpy.textSecondary
		reassuranceLabel.textAlignment = .center
		reassuranceLabel.numberOfLines = 0
		reassuranceLabel.adjustsFontForContentSizeCategory = true

		let stack = UIStackView(arrangedSubviews: [
			emblemRow,
			titleLabel,
			subtitleLabel,
			gridStack,
			summaryLabel,
			reassuranceLabel
		])
		stack.axis = .vertical
		stack.spacing = 14
		stack.setCustomSpacing(CPYSpacing.lg, after: emblemRow)
		stack.setCustomSpacing(CPYSpacing.sm, after: titleLabel)
		stack.setCustomSpacing(CPYSpacing.md, after: gridStack)
		stack.setCustomSpacing(CPYSpacing.xs, after: summaryLabel)
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.topAnchor.constraint(equalTo: topAnchor),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor)
		])
	}
}

final class CPYOnboardingHealthStepView: UIView {
	private let emblemView = CPYOnboardingEmblemView(systemName: "heart.text.square.fill")
	private let titleLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let privacyCard = UIView()
	private let privacyLabel = UILabel()
	private let noticeCard = UIView()
	private let noticeLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		setupView()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported; build onboarding health step in code")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		privacyCard.layer.borderColor = CPYOnboardingPalette.cardBorder.cgColor
	}

	func apply(_ model: CPYOnboardingViewModel) {
		titleLabel.text = model.healthTitle
		subtitleLabel.text = model.healthSubtitle
		privacyLabel.text = model.healthPrivacyNote
		if let notice = model.healthNoticeText {
			noticeLabel.text = notice
			noticeCard.isHidden = false
		} else {
			noticeCard.isHidden = true
		}
	}

	private func setupView() {
		let emblemRow = UIStackView(arrangedSubviews: [emblemView])
		emblemRow.alignment = .center

		titleLabel.font = CPYFont.scaled(.title2, weight: .bold)
		titleLabel.textColor = UIColor.cpy.textPrimary
		titleLabel.numberOfLines = 0
		titleLabel.adjustsFontForContentSizeCategory = true

		subtitleLabel.font = CPYFont.scaled(.subheadline)
		subtitleLabel.textColor = UIColor.cpy.textSecondary
		subtitleLabel.numberOfLines = 0
		subtitleLabel.adjustsFontForContentSizeCategory = true

		privacyCard.backgroundColor = CPYOnboardingPalette.cardBackground
		privacyCard.layer.cornerRadius = 14
		privacyCard.layer.borderWidth = 1
		privacyCard.layer.borderColor = CPYOnboardingPalette.cardBorder.cgColor

		privacyLabel.font = CPYFont.scaled(.footnote)
		privacyLabel.textColor = UIColor.cpy.textSecondary
		privacyLabel.numberOfLines = 0
		privacyLabel.adjustsFontForContentSizeCategory = true
		privacyLabel.translatesAutoresizingMaskIntoConstraints = false
		privacyCard.addSubview(privacyLabel)

		noticeCard.backgroundColor = CPYOnboardingPalette.noticeBackground
		noticeCard.layer.cornerRadius = 12
		noticeCard.isHidden = true

		noticeLabel.font = CPYFont.scaled(.footnote, weight: .medium)
		noticeLabel.textColor = UIColor.cpy.accentText
		noticeLabel.numberOfLines = 0
		noticeLabel.adjustsFontForContentSizeCategory = true
		noticeLabel.translatesAutoresizingMaskIntoConstraints = false
		noticeCard.addSubview(noticeLabel)

		NSLayoutConstraint.activate([
			privacyLabel.topAnchor.constraint(equalTo: privacyCard.topAnchor, constant: 12),
			privacyLabel.bottomAnchor.constraint(equalTo: privacyCard.bottomAnchor, constant: -12),
			privacyLabel.leadingAnchor.constraint(equalTo: privacyCard.leadingAnchor, constant: 14),
			privacyLabel.trailingAnchor.constraint(equalTo: privacyCard.trailingAnchor, constant: -14),

			noticeLabel.topAnchor.constraint(equalTo: noticeCard.topAnchor, constant: 10),
			noticeLabel.bottomAnchor.constraint(equalTo: noticeCard.bottomAnchor, constant: -10),
			noticeLabel.leadingAnchor.constraint(equalTo: noticeCard.leadingAnchor, constant: 12),
			noticeLabel.trailingAnchor.constraint(equalTo: noticeCard.trailingAnchor, constant: -12)
		])

		let stack = UIStackView(arrangedSubviews: [
			emblemRow,
			titleLabel,
			subtitleLabel,
			privacyCard,
			noticeCard
		])
		stack.axis = .vertical
		stack.spacing = 14
		stack.setCustomSpacing(CPYSpacing.lg, after: emblemRow)
		stack.setCustomSpacing(CPYSpacing.sm, after: titleLabel)
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			stack.topAnchor.constraint(equalTo: topAnchor),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor)
		])
	}
}
