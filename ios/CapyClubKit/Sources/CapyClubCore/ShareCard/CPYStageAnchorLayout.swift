import CapyClubShared
import CapyClubUI
import CoreGraphics
import Foundation

/// Input pairing a cosmetic slot with its KMP asset reference for stage anchor resolution.
public struct CPYCosmeticLayerInput: Equatable {
	/// Slot kind used for fallback anchor defaults and procedural art routing.
	public let slot: CPYShareCardLayerSlot
	/// KMP cosmetic asset reference carrying item identity, source location, and stage anchors.
	public let assetRef: CPYCosmeticAssetRef

	/// Creates a cosmetic layer layout input.
	public init(slot: CPYShareCardLayerSlot, assetRef: CPYCosmeticAssetRef) {
		self.slot = slot
		self.assetRef = assetRef
	}
}

/// Deterministic compositing parameters resolved from a KMP `CPYStageAnchor` for a single cosmetic layer.
public struct CPYResolvedCosmeticLayer: Equatable {
	/// Slot kind of the resolved cosmetic layer.
	public let slot: CPYShareCardLayerSlot
	/// Stable cosmetic item identifier.
	public let itemId: String
	/// Asset identifier resolved from `CPYCosmeticAssetSource` for offline rendering.
	public let assetName: String
	/// KMP stage anchor applied to this layer (either stage-matched or slot fallback).
	public let anchor: CPYStageAnchor
	/// Translation offset in points relative to the stage center.
	public let translation: CGPoint
	/// Affine transform combining translation, clockwise rotation, and uniform scale.
	public let transform: CGAffineTransform

	/// Pure UI rendering instruction derived from this resolved layer.
	public var renderLayer: CPYShareCardRenderLayer {
		CPYShareCardRenderLayer(
			slot: slot,
			itemId: itemId,
			assetName: assetName,
			zIndex: Int(anchor.zIndex),
			transform: transform
		)
	}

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

/// Resolves KMP `CPYStageAnchor` and `CPYCosmeticAssetRef` models into pure `CapyClubUI` render layers.
public enum CPYStageAnchorLayout {
	/// Logical point dimensions for the 9:16 card view (`360×640 pt`).
	public static let canvasSize = CPYShareCardMetrics.canvasSize
	/// Backing pixel scale factor (`@3x`), yielding `1080×1920` output pixels.
	public static let renderScale = CPYShareCardMetrics.renderScale
	/// Canonical exported pixel dimensions (`1080×1920 px`).
	public static let exportPixelSize = CPYShareCardMetrics.exportPixelSize
	/// Logical point dimensions of the centered mascot compositing stage (`260×260 pt`).
	public static let stageSize = CPYShareCardMetrics.stageSize
	/// Reference draw order of the mascot silhouette; lower `zIndex` draws behind and higher draws above.
	public static let mascotZIndex = CPYShareCardMetrics.mascotZIndex

	/// Extracts the offline asset identifier from a KMP `CPYCosmeticAssetSource` via exhaustive SKIE switching.
	public static func assetName(for source: CPYCosmeticAssetSource) -> String {
		switch onEnum(of: source) {
		case .bundled(let bundled):
			return bundled.resourceName
		case .cachedAppGroup(let cached):
			return cached.relativePath
		}
	}

	/// Returns the fallback KMP anchor used when a cosmetic asset defines no override for `stageId`.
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
		stageSize: CGSize = Self.stageSize
	) -> [CPYResolvedCosmeticLayer] {
		layers
			.map { input in
				let anchor = input.assetRef.anchorsByStageId[stageId] ?? defaultAnchor(for: input.slot, stageId: stageId)
				return CPYResolvedCosmeticLayer(
					slot: input.slot,
					itemId: input.assetRef.itemId,
					assetName: assetName(for: input.assetRef.source),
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

	/// Resolves KMP cosmetic asset references directly into pure `CapyClubUI` render layers.
	public static func renderLayers(
		stageId: String,
		layers: [CPYCosmeticLayerInput],
		stageSize: CGSize = Self.stageSize
	) -> [CPYShareCardRenderLayer] {
		resolvedLayers(stageId: stageId, layers: layers, stageSize: stageSize).map(\.renderLayer)
	}
}
