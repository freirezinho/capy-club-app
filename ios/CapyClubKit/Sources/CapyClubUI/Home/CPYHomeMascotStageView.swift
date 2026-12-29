import UIKit

/// Pure UIKit mascot stage canvas supporting StageAnchor cosmetic layering,
/// mood state display, 2-hour post-workout glow indicator, and Rested Rhythm Bonus badge.
final class CPYHomeMascotStageView: UIView {
	private enum PaletteHex {
		static let glowOuter: UInt32 = 0xF5B335
		static let restedBgLight: UInt32 = 0xE7F3E8
		static let restedBgDark: UInt32 = 0x243B28
		static let restedTextLight: UInt32 = 0x2F6638
		static let restedTextDark: UInt32 = 0xA8DFB0
		static let cardLight: UInt32 = 0xFFFFFF
		static let cardDark: UInt32 = 0x2B201B
		static let badgeGlowLight: UInt32 = 0xFFF0D6
		static let badgeGlowDark: UInt32 = 0x453118
		static let badgeGlowTextLight: UInt32 = 0x8A5200
		static let badgeGlowTextDark: UInt32 = 0xFFD280
	}

	private let haloView = UIView()
	private let glowRingView = UIView()
	private let stageContainer = UIView()
	private let badgesStack = UIStackView()
	private let moodPill = CPYHomeBadgePill()
	private let glowPill = CPYHomeBadgePill()
	private let restedPill = CPYHomeBadgePill()

	private var currentStageId: String?
	private var currentLayers: [CPYShareCardRenderLayer] = []
	private var lastStyle: UIUserInterfaceStyle?

	override init(frame: CGRect) {
		super.init(frame: frame)
		configureLayout()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
		super.traitCollectionDidChange(previousTraitCollection)
		if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
			rebuildStageLayers(force: true)
			applyGlowStyling()
		}
	}

	func apply(viewModel: CPYHomeViewModel) {
		let needsRebuild = currentStageId != viewModel.stageId
			|| currentLayers != viewModel.renderLayers
			|| lastStyle != traitCollection.userInterfaceStyle
		currentStageId = viewModel.stageId
		currentLayers = viewModel.renderLayers
		if needsRebuild {
			rebuildStageLayers(force: true)
		}

		glowRingView.isHidden = !viewModel.isGlowActive
		glowPill.isHidden = !viewModel.isGlowActive
		glowPill.configure(
			text: viewModel.glowBadgeText,
			symbolName: "sparkles",
			backgroundColor: dynamicColor(light: PaletteHex.badgeGlowLight, dark: PaletteHex.badgeGlowDark),
			foregroundColor: dynamicColor(light: PaletteHex.badgeGlowTextLight, dark: PaletteHex.badgeGlowTextDark)
		)

		restedPill.isHidden = !viewModel.showsRestedBonusBadge
		restedPill.configure(
			text: viewModel.restedBonusBadgeText,
			symbolName: "leaf.fill",
			backgroundColor: dynamicColor(light: PaletteHex.restedBgLight, dark: PaletteHex.restedBgDark),
			foregroundColor: dynamicColor(light: PaletteHex.restedTextLight, dark: PaletteHex.restedTextDark)
		)

		moodPill.configure(
			text: viewModel.moodText,
			symbolName: symbolName(for: viewModel.moodKind),
			backgroundColor: dynamicColor(light: PaletteHex.cardLight, dark: PaletteHex.cardDark),
			foregroundColor: CPYColor.textPrimary
		)
		applyGlowStyling()
		accessibilityLabel = "\(viewModel.mascotName), \(viewModel.moodText)"
	}

	private func configureLayout() {
		backgroundColor = .clear
		isAccessibilityElement = false

		haloView.translatesAutoresizingMaskIntoConstraints = false
		haloView.layer.cornerRadius = 112
		haloView.backgroundColor = CPYColor.activeFill.withAlphaComponent(0.10)

		glowRingView.translatesAutoresizingMaskIntoConstraints = false
		glowRingView.layer.cornerRadius = 122
		glowRingView.layer.borderWidth = 4
		glowRingView.backgroundColor = UIColor.cpy.color(hex: PaletteHex.glowOuter, alpha: 0.14)
		glowRingView.isHidden = true

		stageContainer.translatesAutoresizingMaskIntoConstraints = false
		stageContainer.clipsToBounds = false

		badgesStack.translatesAutoresizingMaskIntoConstraints = false
		badgesStack.axis = .horizontal
		badgesStack.spacing = CPYSpacing.xs
		badgesStack.alignment = .center
		badgesStack.distribution = .equalCentering
		badgesStack.addArrangedSubview(moodPill)
		badgesStack.addArrangedSubview(glowPill)
		badgesStack.addArrangedSubview(restedPill)

		addSubview(glowRingView)
		addSubview(haloView)
		addSubview(stageContainer)
		addSubview(badgesStack)

		NSLayoutConstraint.activate([
			heightAnchor.constraint(greaterThanOrEqualToConstant: 268),

			glowRingView.centerXAnchor.constraint(equalTo: stageContainer.centerXAnchor),
			glowRingView.centerYAnchor.constraint(equalTo: stageContainer.centerYAnchor),
			glowRingView.widthAnchor.constraint(equalToConstant: 244),
			glowRingView.heightAnchor.constraint(equalToConstant: 244),

			haloView.centerXAnchor.constraint(equalTo: stageContainer.centerXAnchor),
			haloView.centerYAnchor.constraint(equalTo: stageContainer.centerYAnchor),
			haloView.widthAnchor.constraint(equalToConstant: 224),
			haloView.heightAnchor.constraint(equalToConstant: 224),

			stageContainer.topAnchor.constraint(equalTo: topAnchor, constant: CPYSpacing.xs),
			stageContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
			stageContainer.widthAnchor.constraint(equalToConstant: 212),
			stageContainer.heightAnchor.constraint(equalToConstant: 212),

			badgesStack.topAnchor.constraint(equalTo: stageContainer.bottomAnchor, constant: CPYSpacing.sm),
			badgesStack.centerXAnchor.constraint(equalTo: centerXAnchor),
			badgesStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor),
			badgesStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
			badgesStack.bottomAnchor.constraint(equalTo: bottomAnchor)
		])
	}

	private func rebuildStageLayers(force: Bool) {
		guard force, let stageId = currentStageId else { return }
		lastStyle = traitCollection.userInterfaceStyle
		stageContainer.subviews.forEach { $0.removeFromSuperview() }

		let palette = resolvedPalette()
		let sortedLayers = currentLayers.sorted {
			$0.zIndex != $1.zIndex ? $0.zIndex < $1.zIndex : $0.itemId < $1.itemId
		}
		let backgroundLayers = sortedLayers.filter { $0.zIndex < CPYShareCardMetrics.mascotZIndex }
		let foregroundLayers = sortedLayers.filter { $0.zIndex >= CPYShareCardMetrics.mascotZIndex }

		backgroundLayers.forEach { addCosmeticView(for: $0, palette: palette) }
		let mascotView = CPYMascotSilhouetteView(stageId: stageId, palette: palette)
		mascotView.translatesAutoresizingMaskIntoConstraints = false
		stageContainer.addSubview(mascotView)
		NSLayoutConstraint.activate([
			mascotView.leadingAnchor.constraint(equalTo: stageContainer.leadingAnchor),
			mascotView.trailingAnchor.constraint(equalTo: stageContainer.trailingAnchor),
			mascotView.topAnchor.constraint(equalTo: stageContainer.topAnchor),
			mascotView.bottomAnchor.constraint(equalTo: stageContainer.bottomAnchor)
		])
		foregroundLayers.forEach { addCosmeticView(for: $0, palette: palette) }
	}

	private func addCosmeticView(for layer: CPYShareCardRenderLayer, palette: CPYShareCardPalette) {
		let layerView = CPYCosmeticArtworkView(slot: layer.slot, assetName: layer.assetName, palette: palette)
		layerView.translatesAutoresizingMaskIntoConstraints = false
		stageContainer.addSubview(layerView)
		let size: CGFloat = layer.slot == .scene ? 212 : 96
		NSLayoutConstraint.activate([
			layerView.centerXAnchor.constraint(equalTo: stageContainer.centerXAnchor),
			layerView.centerYAnchor.constraint(equalTo: stageContainer.centerYAnchor),
			layerView.widthAnchor.constraint(equalToConstant: size),
			layerView.heightAnchor.constraint(equalToConstant: size)
		])
		layerView.transform = layer.transform
	}

	private func applyGlowStyling() {
		glowRingView.layer.borderColor = UIColor.cpy.color(hex: PaletteHex.glowOuter, alpha: 0.72).cgColor
	}

	private func resolvedPalette() -> CPYShareCardPalette {
		let isDark = traitCollection.userInterfaceStyle == .dark
		return CPYShareCardPalette(
			backgroundHex: isDark ? CPYColor.Hex.backgroundDark : CPYColor.Hex.background,
			surfaceHex: isDark ? PaletteHex.cardDark : PaletteHex.cardLight,
			foregroundHex: isDark ? CPYColor.Hex.textPrimaryDark : CPYColor.Hex.textPrimary,
			secondaryForegroundHex: isDark ? CPYColor.Hex.textSecondaryDark : CPYColor.Hex.textSecondary,
			accentHex: isDark ? CPYColor.Hex.activeFillOnDark : CPYColor.Hex.activeFill,
			onAccentHex: CPYColor.Hex.onActiveFill,
			watermarkHex: isDark ? CPYColor.Hex.textSecondaryDark : CPYColor.Hex.textSecondary,
			stageHaloHex: isDark ? 0x3A2A22 : 0xF5E6D8,
			mascotBodyHex: isDark ? 0xB8825E : 0xA86E4A,
			mascotDetailHex: isDark ? 0x3B2518 : 0x3B2518
		)
	}

	private func symbolName(for mood: CPYHomeMoodKind) -> String {
		switch mood {
		case .vibrant: return "sun.max.fill"
		case .chilling: return "cloud.sun.fill"
		case .cozy: return "moon.stars.fill"
		}
	}

	private func dynamicColor(light: UInt32, dark: UInt32) -> UIColor {
		UIColor { traits in
			UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? dark : light)
		}
	}
}

private final class CPYHomeBadgePill: UIView {
	private let stack = UIStackView()
	private let iconView = UIImageView()
	private let label = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		layer.cornerRadius = 12
		stack.translatesAutoresizingMaskIntoConstraints = false
		stack.axis = .horizontal
		stack.spacing = CPYSpacing.xs
		stack.alignment = .center

		iconView.contentMode = .scaleAspectFit
		iconView.setContentHuggingPriority(.required, for: .horizontal)
		label.font = CPYFont.scaled(.caption1, weight: .semibold)
		label.adjustsFontForContentSizeCategory = true
		label.numberOfLines = 1

		stack.addArrangedSubview(iconView)
		stack.addArrangedSubview(label)
		addSubview(stack)
		NSLayoutConstraint.activate([
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CPYSpacing.sm),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CPYSpacing.sm),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: CPYSpacing.xs),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CPYSpacing.xs),
			iconView.widthAnchor.constraint(equalToConstant: 13),
			iconView.heightAnchor.constraint(equalToConstant: 13)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	func configure(text: String, symbolName: String, backgroundColor: UIColor, foregroundColor: UIColor) {
		self.backgroundColor = backgroundColor
		iconView.image = UIImage(systemName: symbolName)
		iconView.tintColor = foregroundColor
		label.text = text
		label.textColor = foregroundColor
	}
}
