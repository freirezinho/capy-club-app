@testable import CapyClubCore
import CapyClubShared
import CapyClubUI
import CoreGraphics
import Foundation
import Testing
import UIKit

@MainActor
private final class SpyShareSheetPresenter: CPYShareSheetPresenting {
	var presentedItems: [Any] = []
	var presentedFrom: UIViewController?
	var nextOutcome = CPYShareSheetOutcome(completed: true, destinationType: "com.apple.UIKit.activity.PostToInstagram")

	func presentShareSheet(
		items: [Any],
		from presenter: UIViewController,
		completion: @escaping @MainActor (CPYShareSheetOutcome) -> Void
	) {
		presentedItems = items
		presentedFrom = presenter
		completion(nextOutcome)
	}
}

private final class SpyAnalyticsProvider: CPYAnalyticsProvider {
	var trackedEvents: [CPYAnalyticsEvent] = []

	func track(event: CPYAnalyticsEvent) {
		trackedEvents.append(event)
	}

	func setUserProperties(properties: [String: CPYAnalyticsValue]) {}

	func resetAnonymousId() {}
}

@Suite("Stage Anchor Layout")
struct CPYStageAnchorLayoutTests {
	@Test func resolvedLayers_selectsStageSpecificAnchorAndOrdersByZIndex() {
		let stageSize = CGSize(width: 200, height: 200)
		let headAnchor3A = CPYStageAnchor(
			stageId: "3A", offsetX: 0.12, offsetY: -0.30, scale: 1.15, rotationDeg: 10, zIndex: 2
		)
		let headAnchor1 = CPYStageAnchor(
			stageId: "1", offsetX: 0.05, offsetY: -0.18, scale: 0.9, rotationDeg: 0, zIndex: 2
		)
		let sceneAnchor3A = CPYStageAnchor(
			stageId: "3A", offsetX: 0, offsetY: 0.04, scale: 1.0, rotationDeg: 0, zIndex: -2
		)
		let headRef = CPYCosmeticAssetRef(
			itemId: "head_yuzu",
			source: CPYCosmeticAssetSourceBundled(resourceName: "head_yuzu"),
			anchorsByStageId: ["1": headAnchor1, "3A": headAnchor3A]
		)
		let sceneRef = CPYCosmeticAssetRef(
			itemId: "scene_onsen",
			source: CPYCosmeticAssetSourceCachedAppGroup(relativePath: "cosmetics/scene_onsen.png"),
			anchorsByStageId: ["3A": sceneAnchor3A]
		)

		let resolved = CPYStageAnchorLayout.resolvedLayers(
			stageId: "3A",
			layers: [
				CPYCosmeticLayerInput(slot: .head, assetRef: headRef),
				CPYCosmeticLayerInput(slot: .scene, assetRef: sceneRef)
			],
			stageSize: stageSize
		)

		#expect(resolved.map(\.itemId) == ["scene_onsen", "head_yuzu"])
		#expect(resolved.map(\.assetName) == ["cosmetics/scene_onsen.png", "head_yuzu"])
		#expect(resolved.first?.anchor == sceneAnchor3A)
		#expect(resolved.last?.anchor == headAnchor3A)
		#expect(Int(resolved.first?.anchor.zIndex ?? 0) < CPYStageAnchorLayout.mascotZIndex)
		#expect(Int(resolved.last?.anchor.zIndex ?? 0) > CPYStageAnchorLayout.mascotZIndex)
		#expect(resolved.last?.translation == CGPoint(x: 24, y: -60))
		#expect(resolved.map(\.renderLayer.zIndex) == [-2, 2])
	}

	@Test func resolvedLayers_fallsBackToDefaultAnchorWhenStageMissing() {
		let stageSize = CGSize(width: 260, height: 260)
		let onlyStage1Anchor = CPYStageAnchor(
			stageId: "1", offsetX: 0.1, offsetY: -0.1, scale: 1.2, rotationDeg: 0, zIndex: 3
		)
		let headRef = CPYCosmeticAssetRef(
			itemId: "head_crown",
			source: CPYCosmeticAssetSourceBundled(resourceName: "head_crown"),
			anchorsByStageId: ["1": onlyStage1Anchor]
		)
		let sceneRef = CPYCosmeticAssetRef(
			itemId: "scene_meadow",
			source: CPYCosmeticAssetSourceBundled(resourceName: "scene_meadow"),
			anchorsByStageId: [:]
		)

		let resolved = CPYStageAnchorLayout.resolvedLayers(
			stageId: "3B",
			layers: [
				CPYCosmeticLayerInput(slot: .head, assetRef: headRef),
				CPYCosmeticLayerInput(slot: .scene, assetRef: sceneRef)
			],
			stageSize: stageSize
		)

		#expect(resolved.count == 2)
		#expect(resolved[0].anchor == CPYStageAnchorLayout.defaultAnchor(for: .scene, stageId: "3B"))
		#expect(resolved[1].anchor == CPYStageAnchorLayout.defaultAnchor(for: .head, stageId: "3B"))
	}

	@Test func resolvedLayers_breaksEqualZIndexTiesByItemIdAscending() {
		let first = CPYCosmeticAssetRef(
			itemId: "b_item",
			source: CPYCosmeticAssetSourceBundled(resourceName: "head_yuzu"),
			anchorsByStageId: ["2": CPYStageAnchor(stageId: "2", offsetX: 0, offsetY: 0, scale: 1, rotationDeg: 0, zIndex: 1)]
		)
		let second = CPYCosmeticAssetRef(
			itemId: "a_item",
			source: CPYCosmeticAssetSourceBundled(resourceName: "head_crown"),
			anchorsByStageId: ["2": CPYStageAnchor(stageId: "2", offsetX: 0, offsetY: 0, scale: 1, rotationDeg: 0, zIndex: 1)]
		)

		let renderLayers = CPYStageAnchorLayout.renderLayers(
			stageId: "2",
			layers: [
				CPYCosmeticLayerInput(slot: .head, assetRef: first),
				CPYCosmeticLayerInput(slot: .head, assetRef: second)
			]
		)

		#expect(renderLayers.map(\.itemId) == ["a_item", "b_item"])
	}

	@Test func transform_appliesTranslationRotationAndScale() {
		let anchor = CPYStageAnchor(stageId: "2", offsetX: 0.25, offsetY: -0.5, scale: 2.0, rotationDeg: 90, zIndex: 1)
		let stageSize = CGSize(width: 100, height: 200)

		let transform = CPYStageAnchorLayout.transform(for: anchor, in: stageSize)

		#expect(abs(transform.tx - 25) < 0.001)
		#expect(abs(transform.ty - (-100)) < 0.001)
		#expect(abs(transform.a) < 0.001)
		#expect(abs(transform.b - 2.0) < 0.001)
		#expect(abs(transform.c - (-2.0)) < 0.001)
		#expect(abs(transform.d) < 0.001)
	}
}

@MainActor
@Suite("Share Card Exporter")
struct CPYShareCardExporterTests {
	@Test func export_tracksShareCompletedAndDestinationOnSuccess() {
		let presenter = SpyShareSheetPresenter()
		let analytics = SpyAnalyticsProvider()
		let exporter = CPYShareCardExporter(presenter: presenter, analytics: analytics)
		let host = UIViewController()
		let payload = CPYShareCardPayload(
			mascotName: "Capi",
			stageId: "2",
			stageTitle: "Stage 2 · Strider",
			workoutCount: 12,
			locale: Locale(identifier: "en")
		)
		var callbackOutcome: CPYShareSheetOutcome?

		let exportedImage = exporter.export(payload: payload, surface: .clubReceipt, from: host) { outcome in
			callbackOutcome = outcome
		}

		#expect(exportedImage.cgImage?.width == 1080)
		#expect(exportedImage.cgImage?.height == 1920)
		#expect(presenter.presentedFrom === host)
		#expect(presenter.presentedItems.count == 1)
		#expect(callbackOutcome == presenter.nextOutcome)
		#expect(analytics.trackedEvents.count == 1)
		let event = analytics.trackedEvents.first as? CPYAnalyticsEventShareCardExported
		#expect(event == CPYAnalyticsEventShareCardExported(
			surface: CPYShareCardSurface.clubReceipt.rawValue,
			shareCompleted: true,
			destinationType: "com.apple.UIKit.activity.PostToInstagram"
		))
	}

	@Test func export_tracksCancelledWithNilDestinationWhenDismissed() {
		let presenter = SpyShareSheetPresenter()
		presenter.nextOutcome = CPYShareSheetOutcome(
			completed: false,
			destinationType: "com.apple.UIKit.activity.SaveToCameraRoll"
		)
		let analytics = SpyAnalyticsProvider()
		let exporter = CPYShareCardExporter(presenter: presenter, analytics: analytics)
		let host = UIViewController()
		let payload = CPYShareCardPayload(
			mascotName: "Capi",
			stageId: "3B",
			stageTitle: "Stage 3B · Agile",
			workoutCount: 40,
			theme: .onsenNight,
			locale: Locale(identifier: "en")
		)
		var callbackOutcome: CPYShareSheetOutcome?

		exporter.export(payload: payload, surface: .clubAlbum, from: host) { outcome in
			callbackOutcome = outcome
		}

		#expect(callbackOutcome == CPYShareSheetOutcome(completed: false, destinationType: nil))
		#expect(analytics.trackedEvents.count == 1)
		let event = analytics.trackedEvents.first as? CPYAnalyticsEventShareCardExported
		#expect(event == CPYAnalyticsEventShareCardExported(
			surface: CPYShareCardSurface.clubAlbum.rawValue,
			shareCompleted: false,
			destinationType: nil
		))
	}
}
