import UIKit

enum CPYStorefrontPalette {
	static let cardSurface = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x2B211B : 0xFFFFFF)
	}
	static let cardBorder = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x4B3A30 : 0xE6D8CB)
	}
	static let selectedBorder = CPYColor.activeFill
	static let stampPillBackground = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x3D2C1E : 0xFCECD9)
	}
	static let stampPillForeground = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0xF5C26B : 0x8A4E0B)
	}
	static let ownedPillBackground = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x2D3831 : 0xE8F2EA)
	}
	static let ownedPillForeground = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x9BD1A9 : 0x2F5E3B)
	}
	static let proPillBackground = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x3E2620 : 0xFBE8E2)
	}
	static let proPillForeground = CPYColor.accentText
	static let bannerBackground = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x3C251C : 0xFFF0E6)
	}
	static let bannerBorder = UIColor { traits in
		UIColor.cpy.color(hex: traits.userInterfaceStyle == .dark ? 0x7A422E : 0xE8B9A3)
	}
}

final class CPYStorefrontStampPillView: UIView {
	private let iconView = UIImageView()
	private let countLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		translatesAutoresizingMaskIntoConstraints = false
		backgroundColor = CPYStorefrontPalette.stampPillBackground
		layer.cornerRadius = 16
		layer.borderWidth = 1
		layer.borderColor = CPYStorefrontPalette.cardBorder.cgColor
		isAccessibilityElement = true
		accessibilityIdentifier = "storefront.stampBalancePill"

		iconView.image = UIImage(systemName: "seal.fill")
		iconView.tintColor = CPYStorefrontPalette.stampPillForeground
		iconView.contentMode = .scaleAspectFit
		iconView.translatesAutoresizingMaskIntoConstraints = false

		countLabel.font = CPYFont.scaled(.subheadline, weight: .bold)
		countLabel.textColor = CPYStorefrontPalette.stampPillForeground
		countLabel.adjustsFontForContentSizeCategory = true
		countLabel.translatesAutoresizingMaskIntoConstraints = false

		let stack = UIStackView(arrangedSubviews: [iconView, countLabel])
		stack.axis = .horizontal
		stack.alignment = .center
		stack.spacing = 6
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			iconView.widthAnchor.constraint(equalToConstant: 16),
			iconView.heightAnchor.constraint(equalToConstant: 16),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: 6),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	func configure(text: String, accessibilityLabel: String) {
		countLabel.text = text
		self.accessibilityLabel = accessibilityLabel
	}
}

final class CPYStorefrontBannerView: UIView {
	private let iconView = UIImageView()
	private let messageLabel = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		translatesAutoresizingMaskIntoConstraints = false
		backgroundColor = CPYStorefrontPalette.bannerBackground
		layer.cornerRadius = 12
		layer.borderWidth = 1
		layer.borderColor = CPYStorefrontPalette.bannerBorder.cgColor
		accessibilityIdentifier = "storefront.proExpiryBanner"

		iconView.image = UIImage(systemName: "clock.badge.exclamationmark")
		iconView.tintColor = CPYColor.accentText
		iconView.contentMode = .scaleAspectFit
		iconView.translatesAutoresizingMaskIntoConstraints = false

		messageLabel.font = CPYFont.scaled(.footnote, weight: .medium)
		messageLabel.textColor = CPYColor.textPrimary
		messageLabel.numberOfLines = 0
		messageLabel.adjustsFontForContentSizeCategory = true
		messageLabel.translatesAutoresizingMaskIntoConstraints = false

		let stack = UIStackView(arrangedSubviews: [iconView, messageLabel])
		stack.axis = .horizontal
		stack.alignment = .center
		stack.spacing = CPYSpacing.sm
		stack.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stack)

		NSLayoutConstraint.activate([
			iconView.widthAnchor.constraint(equalToConstant: 20),
			iconView.heightAnchor.constraint(equalToConstant: 20),
			stack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
			stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
			stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
			stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	func apply(banner: CPYStorefrontBanner, message: String?) {
		guard banner != .none, let message, !message.isEmpty else {
			isHidden = true
			messageLabel.text = nil
			return
		}
		isHidden = false
		messageLabel.text = message
	}
}

final class CPYStorefrontStagePreviewView: UIView {
	private let stageContainer = UIView()
	private let haloView = UIView()
	private let layerHost = UIView()
	private let widgetFrameOverlay = UIView()

	override init(frame: CGRect) {
		super.init(frame: frame)
		translatesAutoresizingMaskIntoConstraints = false
		layer.cornerRadius = 20
		layer.borderWidth = 1
		layer.borderColor = CPYStorefrontPalette.cardBorder.cgColor
		clipsToBounds = true
		accessibilityIdentifier = "storefront.livePreviewStage"

		stageContainer.translatesAutoresizingMaskIntoConstraints = false
		addSubview(stageContainer)

		haloView.layer.cornerRadius = 86
		haloView.translatesAutoresizingMaskIntoConstraints = false
		stageContainer.addSubview(haloView)

		layerHost.translatesAutoresizingMaskIntoConstraints = false
		stageContainer.addSubview(layerHost)

		widgetFrameOverlay.translatesAutoresizingMaskIntoConstraints = false
		widgetFrameOverlay.layer.cornerRadius = 22
		widgetFrameOverlay.layer.borderWidth = 4
		widgetFrameOverlay.layer.borderColor = CPYColor.activeFill.cgColor
		widgetFrameOverlay.isHidden = true
		widgetFrameOverlay.isUserInteractionEnabled = false
		addSubview(widgetFrameOverlay)

		NSLayoutConstraint.activate([
			heightAnchor.constraint(equalToConstant: 210),
			stageContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
			stageContainer.centerYAnchor.constraint(equalTo: centerYAnchor),
			stageContainer.widthAnchor.constraint(equalToConstant: 210),
			stageContainer.heightAnchor.constraint(equalToConstant: 210),

			haloView.centerXAnchor.constraint(equalTo: stageContainer.centerXAnchor),
			haloView.centerYAnchor.constraint(equalTo: stageContainer.centerYAnchor),
			haloView.widthAnchor.constraint(equalToConstant: 172),
			haloView.heightAnchor.constraint(equalToConstant: 172),

			layerHost.topAnchor.constraint(equalTo: stageContainer.topAnchor),
			layerHost.bottomAnchor.constraint(equalTo: stageContainer.bottomAnchor),
			layerHost.leadingAnchor.constraint(equalTo: stageContainer.leadingAnchor),
			layerHost.trailingAnchor.constraint(equalTo: stageContainer.trailingAnchor),

			widgetFrameOverlay.topAnchor.constraint(equalTo: topAnchor, constant: 10),
			widgetFrameOverlay.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
			widgetFrameOverlay.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
			widgetFrameOverlay.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	func configure(
		stageId: String,
		layers: [CPYShareCardRenderLayer],
		theme: CPYShareCardTheme,
		showsWidgetFrameHighlight: Bool
	) {
		let palette = theme.palette
		backgroundColor = palette.surface
		haloView.backgroundColor = palette.stageHalo
		widgetFrameOverlay.isHidden = !showsWidgetFrameHighlight
		widgetFrameOverlay.layer.borderColor = palette.accent.cgColor

		for subview in layerHost.subviews {
			subview.removeFromSuperview()
		}

		let orderedBack = layers.filter { $0.zIndex < CPYShareCardMetrics.mascotZIndex }
		let orderedFront = layers.filter { $0.zIndex >= CPYShareCardMetrics.mascotZIndex }
		let scaleFactor: CGFloat = 210.0 / CPYShareCardMetrics.stageSize.width

		for layer in orderedBack {
			addCosmeticLayer(layer, palette: palette, scaleFactor: scaleFactor)
		}

		let mascotView = CPYMascotSilhouetteView(stageId: stageId, palette: palette)
		mascotView.translatesAutoresizingMaskIntoConstraints = false
		layerHost.addSubview(mascotView)
		NSLayoutConstraint.activate([
			mascotView.centerXAnchor.constraint(equalTo: layerHost.centerXAnchor),
			mascotView.centerYAnchor.constraint(equalTo: layerHost.centerYAnchor),
			mascotView.widthAnchor.constraint(equalTo: layerHost.widthAnchor),
			mascotView.heightAnchor.constraint(equalTo: layerHost.heightAnchor)
		])

		for layer in orderedFront {
			addCosmeticLayer(layer, palette: palette, scaleFactor: scaleFactor)
		}
	}

	private func addCosmeticLayer(
		_ layer: CPYShareCardRenderLayer,
		palette: CPYShareCardPalette,
		scaleFactor: CGFloat
	) {
		let artwork = CPYCosmeticArtworkView(slot: layer.slot, assetName: layer.assetName, palette: palette)
		artwork.translatesAutoresizingMaskIntoConstraints = false
		var scaledTransform = layer.transform
		scaledTransform.tx *= scaleFactor
		scaledTransform.ty *= scaleFactor
		artwork.transform = scaledTransform
		layerHost.addSubview(artwork)
		NSLayoutConstraint.activate([
			artwork.centerXAnchor.constraint(equalTo: layerHost.centerXAnchor),
			artwork.centerYAnchor.constraint(equalTo: layerHost.centerYAnchor),
			artwork.widthAnchor.constraint(equalTo: layerHost.widthAnchor),
			artwork.heightAnchor.constraint(equalTo: layerHost.heightAnchor)
		])
	}
}

final class CPYStorefrontItemCell: UICollectionViewCell {
	static let reuseIdentifier = "CPYStorefrontItemCell"

	private let thumbnailContainer = UIView()
	private let titleLabel = UILabel()
	private let badgeLabel = CPYStorefrontPillLabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		contentView.backgroundColor = CPYStorefrontPalette.cardSurface
		contentView.layer.cornerRadius = 16
		contentView.layer.borderWidth = 1.5
		contentView.layer.borderColor = CPYStorefrontPalette.cardBorder.cgColor
		isAccessibilityElement = true
		accessibilityTraits = .button

		thumbnailContainer.layer.cornerRadius = 12
		thumbnailContainer.clipsToBounds = true
		thumbnailContainer.translatesAutoresizingMaskIntoConstraints = false

		titleLabel.font = CPYFont.scaled(.subheadline, weight: .semibold)
		titleLabel.textColor = CPYColor.textPrimary
		titleLabel.textAlignment = .center
		titleLabel.numberOfLines = 1
		titleLabel.adjustsFontForContentSizeCategory = true
		titleLabel.translatesAutoresizingMaskIntoConstraints = false

		badgeLabel.font = CPYFont.scaled(.caption2, weight: .bold)
		badgeLabel.textInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
		badgeLabel.layer.cornerRadius = 10
		badgeLabel.layer.masksToBounds = true
		badgeLabel.adjustsFontForContentSizeCategory = true
		badgeLabel.setContentHuggingPriority(.required, for: .horizontal)
		badgeLabel.translatesAutoresizingMaskIntoConstraints = false

		let stack = UIStackView(arrangedSubviews: [thumbnailContainer, titleLabel, badgeLabel])
		stack.axis = .vertical
		stack.alignment = .center
		stack.spacing = 6
		stack.translatesAutoresizingMaskIntoConstraints = false
		contentView.addSubview(stack)

		NSLayoutConstraint.activate([
			thumbnailContainer.widthAnchor.constraint(equalTo: stack.widthAnchor),
			thumbnailContainer.heightAnchor.constraint(equalToConstant: 72),
			stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
			stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
			stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
			stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10)
		])
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	func configure(with model: CPYStorefrontItemDisplayModel) {
		titleLabel.text = model.title
		badgeLabel.text = model.badgeText
		accessibilityLabel = model.accessibilityLabel
		accessibilityIdentifier = "storefront.item.\(model.id)"

		contentView.layer.borderColor = model.isSelected
			? CPYStorefrontPalette.selectedBorder.cgColor
			: CPYStorefrontPalette.cardBorder.cgColor
		contentView.layer.borderWidth = model.isSelected ? 2.5 : 1.5

		applyBadgeColors(for: model.badgeKind)
		renderThumbnail(for: model)
	}

	private func applyBadgeColors(for kind: CPYStorefrontBadgeKind) {
		switch kind {
		case .equipped:
			badgeLabel.backgroundColor = CPYColor.activeFill
			badgeLabel.textColor = CPYColor.onActiveFill
		case .owned:
			badgeLabel.backgroundColor = CPYStorefrontPalette.ownedPillBackground
			badgeLabel.textColor = CPYStorefrontPalette.ownedPillForeground
		case .stamps:
			badgeLabel.backgroundColor = CPYStorefrontPalette.stampPillBackground
			badgeLabel.textColor = CPYStorefrontPalette.stampPillForeground
		case .proLocked:
			badgeLabel.backgroundColor = CPYStorefrontPalette.proPillBackground
			badgeLabel.textColor = CPYStorefrontPalette.proPillForeground
		}
	}

	private func renderThumbnail(for model: CPYStorefrontItemDisplayModel) {
		for subview in thumbnailContainer.subviews {
			subview.removeFromSuperview()
		}
		let theme = model.cardTheme ?? .warmCream
		thumbnailContainer.backgroundColor = theme.palette.surface

		switch model.tab {
		case .head:
			let art = CPYCosmeticArtworkView(slot: .head, assetName: model.assetName, palette: theme.palette)
			art.translatesAutoresizingMaskIntoConstraints = false
			thumbnailContainer.addSubview(art)
			pinFill(art, in: thumbnailContainer)
		case .scene:
			let art = CPYCosmeticArtworkView(slot: .scene, assetName: model.assetName, palette: theme.palette)
			art.translatesAutoresizingMaskIntoConstraints = false
			thumbnailContainer.addSubview(art)
			pinFill(art, in: thumbnailContainer)
		case .widget:
			let icon = UIImageView(image: UIImage(systemName: "rectangle.roundedtop.fill"))
			icon.tintColor = theme.palette.accent
			icon.contentMode = .scaleAspectFit
			icon.translatesAutoresizingMaskIntoConstraints = false
			thumbnailContainer.addSubview(icon)
			NSLayoutConstraint.activate([
				icon.centerXAnchor.constraint(equalTo: thumbnailContainer.centerXAnchor),
				icon.centerYAnchor.constraint(equalTo: thumbnailContainer.centerYAnchor),
				icon.widthAnchor.constraint(equalToConstant: 42),
				icon.heightAnchor.constraint(equalToConstant: 42)
			])
		case .card:
			let swatch = UIView()
			swatch.backgroundColor = theme.palette.background
			swatch.layer.cornerRadius = 8
			swatch.layer.borderWidth = 2
			swatch.layer.borderColor = theme.palette.accent.cgColor
			swatch.translatesAutoresizingMaskIntoConstraints = false
			thumbnailContainer.addSubview(swatch)
			NSLayoutConstraint.activate([
				swatch.centerXAnchor.constraint(equalTo: thumbnailContainer.centerXAnchor),
				swatch.centerYAnchor.constraint(equalTo: thumbnailContainer.centerYAnchor),
				swatch.widthAnchor.constraint(equalToConstant: 36),
				swatch.heightAnchor.constraint(equalToConstant: 52)
			])
		}
	}

	private func pinFill(_ child: UIView, in parent: UIView) {
		NSLayoutConstraint.activate([
			child.topAnchor.constraint(equalTo: parent.topAnchor),
			child.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
			child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
			child.trailingAnchor.constraint(equalTo: parent.trailingAnchor)
		])
	}
}

final class CPYStorefrontPillLabel: UILabel {
	var textInsets = UIEdgeInsets.zero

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
