import CoreGraphics
import Foundation
import UIKit

/// Offline renderer that produces exact `1080×1920` pixel 9:16 shareable card images.
public struct CPYShareCardRenderer: Sendable {
	/// Logical point dimensions for the 9:16 card view (`360×640 pt`).
	public static let canvasSize = CPYShareCardMetrics.canvasSize
	/// Backing pixel scale factor (`@3x`), yielding `1080×1920` output pixels.
	public static let renderScale = CPYShareCardMetrics.renderScale
	/// Canonical exported pixel dimensions (`1080×1920 px`).
	public static let exportPixelSize = CPYShareCardMetrics.exportPixelSize
	/// Logical point dimensions of the centered mascot compositing stage (`260×260 pt`).
	public static let stageSize = CPYShareCardMetrics.stageSize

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
