import CoreGraphics
import Foundation
import UIKit

/// Cosmetic slot determining default fallback anchor placement when no stage override is supplied.
public enum CPYShareCardLayerSlot: String, Equatable, Sendable {
	/// Background scene layer composited behind the mascot silhouette by default.
	case scene
	/// Head accessory layer composited in front of the mascot silhouette by default.
	case head
}

/// Input pairing a cosmetic slot with its layer descriptor for layout resolution.
public struct CPYCosmeticLayerInput: Equatable, Sendable {
	/// Slot kind used for fallback anchor defaults and procedural art routing.
	public let slot: CPYShareCardLayerSlot
	/// Cosmetic layer carrying item identity, asset name, and stage anchors.
	public let layer: CPYCosmeticLayer

	/// Creates a cosmetic layer layout input.
	public init(slot: CPYShareCardLayerSlot, layer: CPYCosmeticLayer) {
		self.slot = slot
		self.layer = layer
	}
}

/// Deterministic compositing parameters resolved for a single cosmetic layer on a given stage.
public struct CPYResolvedCosmeticLayer: Equatable, Sendable {
	/// Slot kind of the resolved cosmetic layer.
	public let slot: CPYShareCardLayerSlot
	/// Stable cosmetic item identifier.
	public let itemId: String
	/// Asset identifier resolved for vector or bundled image rendering.
	public let assetName: String
	/// Stage anchor applied to this layer (either stage-matched or slot fallback).
	public let anchor: CPYStageAnchor
	/// Translation offset in points relative to the stage center.
	public let translation: CGPoint
	/// Affine transform combining translation, clockwise rotation, and uniform scale.
	public let transform: CGAffineTransform

	/// Creates a resolved cosmetic layer.
	public init(
		slot: CPYShareCardLayerSlot,
		itemId: String,
		assetName: String,
		anchor: CPYStageAnchor,
		translation: CGPoint,
		transform: CGAffineTransform
	) {
		self.slot = slot
		self.itemId = itemId
		self.assetName = assetName
		self.anchor = anchor
		self.translation = translation
		self.transform = transform
	}
}

/// Pure `StageAnchor` layout math shared across the 9:16 card view and tests.
public enum CPYStageAnchorLayout {
	/// Reference draw order of the mascot silhouette; lower `zIndex` draws behind and higher draws above.
	public static let mascotZIndex = 0

	/// Returns the fallback anchor used when a cosmetic layer defines no override for `stageId`.
	public static func defaultAnchor(for slot: CPYShareCardLayerSlot, stageId: String) -> CPYStageAnchor {
		switch slot {
		case .scene:
			return CPYStageAnchor(stageId: stageId, offsetX: 0, offsetY: 0, scale: 1.0, rotationDeg: 0, zIndex: -1)
		case .head:
			return CPYStageAnchor(stageId: stageId, offsetX: 0, offsetY: -0.26, scale: 1.0, rotationDeg: 0, zIndex: 1)
		}
	}

	/// Computes point translation relative to stage center from normalized anchor offsets.
	public static func translation(for anchor: CPYStageAnchor, in stageSize: CGSize) -> CGPoint {
		CGPoint(
			x: CGFloat(anchor.offsetX) * stageSize.width,
			y: CGFloat(anchor.offsetY) * stageSize.height
		)
	}

	/// Computes the combined translation, rotation, and scale transform for `anchor` in `stageSize`.
	public static func transform(for anchor: CPYStageAnchor, in stageSize: CGSize) -> CGAffineTransform {
		let offset = translation(for: anchor, in: stageSize)
		let radians = CGFloat(anchor.rotationDeg) * .pi / 180
		let scale = CGFloat(anchor.scale)
		return CGAffineTransform(translationX: offset.x, y: offset.y)
			.rotated(by: radians)
			.scaledBy(x: scale, y: scale)
	}

	/// Resolves stage anchors and sorts layers deterministically by `zIndex`, tie-breaking by `itemId`.
	public static func resolvedLayers(
		stageId: String,
		layers: [CPYCosmeticLayerInput],
		stageSize: CGSize = CPYShareCardRenderer.stageSize
	) -> [CPYResolvedCosmeticLayer] {
		layers
			.map { input in
				let anchor = input.layer.anchor(forStageId: stageId) ?? defaultAnchor(for: input.slot, stageId: stageId)
				return CPYResolvedCosmeticLayer(
					slot: input.slot,
					itemId: input.layer.itemId,
					assetName: input.layer.assetName,
					anchor: anchor,
					translation: translation(for: anchor, in: stageSize),
					transform: transform(for: anchor, in: stageSize)
				)
			}
			.sorted { lhs, rhs in
				if lhs.anchor.zIndex != rhs.anchor.zIndex {
					return lhs.anchor.zIndex < rhs.anchor.zIndex
				}
				return lhs.itemId < rhs.itemId
			}
	}
}

/// Offline renderer that produces exact `1080×1920` pixel 9:16 shareable card images.
public struct CPYShareCardRenderer: Sendable {
	/// Logical point dimensions for the 9:16 card view (`360×640 pt`).
	public static let canvasSize = CGSize(width: 360, height: 640)
	/// Backing pixel scale factor (`@3x`), yielding `1080×1920` output pixels.
	public static let renderScale: CGFloat = 3.0
	/// Canonical exported pixel dimensions (`1080×1920 px`).
	public static let exportPixelSize = CGSize(width: 1080, height: 1920)
	/// Logical point dimensions of the centered mascot compositing stage (`260×260 pt`).
	public static let stageSize = CGSize(width: 260, height: 260)

	/// Creates an offline shareable card renderer.
	public init() {}

	/// Renders `payload` offscreen into a `1080×1920` pixel `UIImage`.
	@MainActor
	public func renderImage(for payload: CPYShareCardPayload) -> UIImage {
		let cardView = CPYShareCardView(payload: payload)
		cardView.frame = CGRect(origin: .zero, size: Self.canvasSize)
		cardView.setNeedsLayout()
		cardView.layoutIfNeeded()

		let format = UIGraphicsImageRendererFormat()
		format.scale = Self.renderScale
		format.opaque = true

		let renderer = UIGraphicsImageRenderer(size: Self.canvasSize, format: format)
		return renderer.image { context in
			cardView.layer.render(in: context.cgContext)
		}
	}

	/// Renders `payload` offscreen and encodes the resulting `1080×1920` image as PNG data.
	@MainActor
	public func renderPNGData(for payload: CPYShareCardPayload) -> Data? {
		renderImage(for: payload).pngData()
	}
}
