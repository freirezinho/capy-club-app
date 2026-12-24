import UIKit

/// Offline-renderable 9:16 shareable card view sized to `360×640 pt` (`1080×1920 px` at `@3x`).
public final class CPYShareCardView: UIView {
	/// Payload rendered by this card view.
	public let payload: CPYShareCardPayload
	/// Resolved cosmetic layers ordered deterministically by `StageAnchor.zIndex`.
	public let resolvedLayers: [CPYResolvedCosmeticLayer]

	private let frameContainer = UIView()
	private let clubKickerLabel = UILabel()
	private let stageBadgeContainer = UIView()
	private let stageBadgeLabel = UILabel()
	private let stageCanvas = UIView()
	private let stageHaloView = UIView()
	private let mascotNameLabel = UILabel()
	private let workoutPillContainer = UIView()
	private let workoutPillLabel = UILabel()
	private let subtitleLabel = UILabel()
	private let watermarkDivider = UIView()
	private let watermarkLabel = UILabel()

	/// Creates a 9:16 shareable card view configured with `payload`.
	public init(payload: CPYShareCardPayload) {
		self.payload = payload
		var inputs: [CPYCosmeticLayerInput] = []
		if let scene = payload.equippedScene {
			inputs.append(CPYCosmeticLayerInput(slot: .scene, layer: scene))
		}
		if let head = payload.equippedHead {
			inputs.append(CPYCosmeticLayerInput(slot: .head, layer: head))
		}
		self.resolvedLayers = CPYStageAnchorLayout.resolvedLayers(
			stageId: payload.stageId,
			layers: inputs,
			stageSize: CPYShareCardRenderer.stageSize
		)
		super.init(frame: CGRect(origin: .zero, size: CPYShareCardRenderer.canvasSize))
		configureAppearance()
		configureHierarchy()
		configureConstraints()
	}

	@available(*, unavailable)
	required init?(coder: NSCoder) {
		fatalError("init(coder:) is not supported")
	}

	private func configureAppearance() {
		let palette = payload.theme.palette
		backgroundColor = palette.background

		frameContainer.backgroundColor = palette.surface
		frameContainer.layer.cornerRadius = 28
		frameContainer.layer.borderWidth = 1.5
		frameContainer.layer.borderColor = palette.foreground.withAlphaComponent(0.1).cgColor

		clubKickerLabel.attributedText = NSAttributedString(
			string: CPYL10n.tr(CPYL10n.Key.appName, locale: payload.locale).uppercased(),
			attributes: [
				.font: UIFont.systemFont(ofSize: 12, weight: .bold),
				.foregroundColor: palette.secondaryForeground,
				.kern: 2.4
			]
		)
		clubKickerLabel.textAlignment = .center

		stageBadgeContainer.backgroundColor = palette.background
		stageBadgeContainer.layer.cornerRadius = 15
		stageBadgeLabel.text = payload.stageTitle
		stageBadgeLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
		stageBadgeLabel.textColor = palette.foreground
		stageBadgeLabel.textAlignment = .center

		stageHaloView.backgroundColor = palette.stageHalo
		stageHaloView.layer.cornerRadius = 112

		mascotNameLabel.text = payload.mascotName
		mascotNameLabel.font = UIFont.systemFont(ofSize: 34, weight: .bold)
		mascotNameLabel.textColor = palette.foreground
		mascotNameLabel.textAlignment = .center
		mascotNameLabel.adjustsFontSizeToFitWidth = true
		mascotNameLabel.minimumScaleFactor = 0.72

		workoutPillContainer.backgroundColor = palette.accent
		workoutPillContainer.layer.cornerRadius = 18
		workoutPillLabel.text = formattedWorkoutCount()
		workoutPillLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
		workoutPillLabel.textColor = palette.onAccent
		workoutPillLabel.textAlignment = .center

		subtitleLabel.text = payload.subtitle
		subtitleLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
		subtitleLabel.textColor = palette.secondaryForeground
		subtitleLabel.textAlignment = .center
		subtitleLabel.numberOfLines = 2
		subtitleLabel.isHidden = (payload.subtitle ?? "").isEmpty

		watermarkDivider.backgroundColor = palette.foreground.withAlphaComponent(0.12)

		watermarkLabel.attributedText = NSAttributedString(
			string: CPYL10n.tr(CPYL10n.Key.shareCardWatermark, locale: payload.locale),
			attributes: [
				.font: UIFont.systemFont(ofSize: 12, weight: .medium),
				.foregroundColor: palette.watermark,
				.kern: 0.6
			]
		)
		watermarkLabel.textAlignment = .center
	}

	private func configureHierarchy() {
		[
			frameContainer, clubKickerLabel, stageBadgeContainer, stageBadgeLabel,
			stageCanvas, stageHaloView, mascotNameLabel, workoutPillContainer,
			workoutPillLabel, subtitleLabel, watermarkDivider, watermarkLabel
		].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

		addSubview(frameContainer)
		stageBadgeContainer.addSubview(stageBadgeLabel)
		workoutPillContainer.addSubview(workoutPillLabel)

		[
			clubKickerLabel, stageBadgeContainer, stageCanvas,
			mascotNameLabel, workoutPillContainer, subtitleLabel,
			watermarkDivider, watermarkLabel
		].forEach { frameContainer.addSubview($0) }

		stageCanvas.addSubview(stageHaloView)
		composeStageLayers()
	}

	private func composeStageLayers() {
		let palette = payload.theme.palette
		let backgroundLayers = resolvedLayers.filter { $0.anchor.zIndex < CPYStageAnchorLayout.mascotZIndex }
		let foregroundLayers = resolvedLayers.filter { $0.anchor.zIndex >= CPYStageAnchorLayout.mascotZIndex }

		for layer in backgroundLayers {
			addCosmeticView(for: layer, palette: palette)
		}

		let mascotView = CPYMascotSilhouetteView(stageId: payload.stageId, palette: palette)
		mascotView.frame = CGRect(origin: .zero, size: CPYShareCardRenderer.stageSize)
		stageCanvas.addSubview(mascotView)

		for layer in foregroundLayers {
			addCosmeticView(for: layer, palette: palette)
		}
	}

	private func addCosmeticView(for resolved: CPYResolvedCosmeticLayer, palette: CPYShareCardPalette) {
		let stageSize = CPYShareCardRenderer.stageSize
		let artSize: CGSize = resolved.slot == .scene ? stageSize : CGSize(width: 96, height: 96)
		let artView = CPYCosmeticArtworkView(slot: resolved.slot, assetName: resolved.assetName, palette: palette)
		artView.bounds = CGRect(origin: .zero, size: artSize)
		artView.center = CGPoint(x: stageSize.width / 2, y: stageSize.height / 2)
		artView.transform = resolved.transform
		artView.accessibilityIdentifier = "shareCard.cosmetic.\(resolved.itemId)"
		stageCanvas.addSubview(artView)
	}

	private func configureConstraints() {
		let stageSize = CPYShareCardRenderer.stageSize
		NSLayoutConstraint.activate([
			frameContainer.topAnchor.constraint(equalTo: topAnchor, constant: CPYSpacing.md),
			frameContainer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CPYSpacing.md),
			frameContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CPYSpacing.md),
			frameContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CPYSpacing.md),

			clubKickerLabel.topAnchor.constraint(equalTo: frameContainer.topAnchor, constant: CPYSpacing.lg),
			clubKickerLabel.centerXAnchor.constraint(equalTo: frameContainer.centerXAnchor),

			stageBadgeContainer.topAnchor.constraint(equalTo: clubKickerLabel.bottomAnchor, constant: CPYSpacing.sm),
			stageBadgeContainer.centerXAnchor.constraint(equalTo: frameContainer.centerXAnchor),
			stageBadgeContainer.heightAnchor.constraint(equalToConstant: 30),

			stageBadgeLabel.topAnchor.constraint(equalTo: stageBadgeContainer.topAnchor, constant: 6),
			stageBadgeLabel.bottomAnchor.constraint(equalTo: stageBadgeContainer.bottomAnchor, constant: -6),
			stageBadgeLabel.leadingAnchor.constraint(equalTo: stageBadgeContainer.leadingAnchor, constant: 14),
			stageBadgeLabel.trailingAnchor.constraint(equalTo: stageBadgeContainer.trailingAnchor, constant: -14),

			stageCanvas.topAnchor.constraint(equalTo: stageBadgeContainer.bottomAnchor, constant: 22),
			stageCanvas.centerXAnchor.constraint(equalTo: frameContainer.centerXAnchor),
			stageCanvas.widthAnchor.constraint(equalToConstant: stageSize.width),
			stageCanvas.heightAnchor.constraint(equalToConstant: stageSize.height),

			stageHaloView.centerXAnchor.constraint(equalTo: stageCanvas.centerXAnchor),
			stageHaloView.centerYAnchor.constraint(equalTo: stageCanvas.centerYAnchor),
			stageHaloView.widthAnchor.constraint(equalToConstant: 224),
			stageHaloView.heightAnchor.constraint(equalToConstant: 224),

			mascotNameLabel.topAnchor.constraint(equalTo: stageCanvas.bottomAnchor, constant: 18),
			mascotNameLabel.leadingAnchor.constraint(equalTo: frameContainer.leadingAnchor, constant: CPYSpacing.lg),
			mascotNameLabel.trailingAnchor.constraint(equalTo: frameContainer.trailingAnchor, constant: -CPYSpacing.lg),

			workoutPillContainer.topAnchor.constraint(equalTo: mascotNameLabel.bottomAnchor, constant: 14),
			workoutPillContainer.centerXAnchor.constraint(equalTo: frameContainer.centerXAnchor),
			workoutPillContainer.heightAnchor.constraint(equalToConstant: 36),

			workoutPillLabel.topAnchor.constraint(equalTo: workoutPillContainer.topAnchor, constant: 8),
			workoutPillLabel.bottomAnchor.constraint(equalTo: workoutPillContainer.bottomAnchor, constant: -8),
			workoutPillLabel.leadingAnchor.constraint(equalTo: workoutPillContainer.leadingAnchor, constant: 18),
			workoutPillLabel.trailingAnchor.constraint(equalTo: workoutPillContainer.trailingAnchor, constant: -18),

			subtitleLabel.topAnchor.constraint(equalTo: workoutPillContainer.bottomAnchor, constant: 14),
			subtitleLabel.leadingAnchor.constraint(equalTo: frameContainer.leadingAnchor, constant: CPYSpacing.lg),
			subtitleLabel.trailingAnchor.constraint(equalTo: frameContainer.trailingAnchor, constant: -CPYSpacing.lg),

			watermarkDivider.leadingAnchor.constraint(equalTo: frameContainer.leadingAnchor, constant: CPYSpacing.xl),
			watermarkDivider.trailingAnchor.constraint(equalTo: frameContainer.trailingAnchor, constant: -CPYSpacing.xl),
			watermarkDivider.bottomAnchor.constraint(equalTo: watermarkLabel.topAnchor, constant: -14),
			watermarkDivider.heightAnchor.constraint(equalToConstant: 1),

			watermarkLabel.leadingAnchor.constraint(equalTo: frameContainer.leadingAnchor, constant: CPYSpacing.md),
			watermarkLabel.trailingAnchor.constraint(equalTo: frameContainer.trailingAnchor, constant: -CPYSpacing.md),
			watermarkLabel.bottomAnchor.constraint(equalTo: frameContainer.bottomAnchor, constant: -20)
		])
	}

	private func formattedWorkoutCount() -> String {
		if payload.workoutCount == 1 {
			return CPYL10n.tr(CPYL10n.Key.shareCardSingleWorkout, locale: payload.locale)
		}
		return CPYL10n.tr(CPYL10n.Key.shareCardWorkoutsCountFormat, payload.workoutCount, locale: payload.locale)
	}
}
