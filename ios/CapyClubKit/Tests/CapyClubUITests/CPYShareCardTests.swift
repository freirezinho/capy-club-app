@testable import CapyClubUI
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

@MainActor
private final class SpyShareCardAnalyticsTracker: CPYShareCardAnalyticsTracking {
	struct RecordedEvent: Equatable {
		let surface: CPYShareCardSurface
		let shareCompleted: Bool
		let destinationType: String?
	}

	var events: [RecordedEvent] = []

	func trackShareCardExported(
		surface: CPYShareCardSurface,
		shareCompleted: Bool,
		destinationType: String?
	) {
		events.append(
			RecordedEvent(
				surface: surface,
				shareCompleted: shareCompleted,
				destinationType: destinationType
			)
		)
	}
}

@MainActor
@Suite("Share Card Renderer")
struct CPYShareCardRendererTests {
	@Test func renderImage_producesExact1080x1920PixelDimensions() {
		let renderer = CPYShareCardRenderer()
		let payload = CPYShareCardPayload(
			mascotName: "Mochi",
			stageId: "1",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "1", locale: Locale(identifier: "en")),
			workoutCount: 1,
			locale: Locale(identifier: "en")
		)

		let image = renderer.renderImage(for: payload)

		#expect(image.size == CGSize(width: 360, height: 640))
		#expect(image.scale == 3.0)
		#expect(image.cgImage?.width == 1080)
		#expect(image.cgImage?.height == 1920)
	}

	@Test func renderPNGData_producesValidNonEmptyPNGBytes() {
		let renderer = CPYShareCardRenderer()
		let payload = CPYShareCardPayload(
			mascotName: "Batatinha",
			stageId: "3A",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "3A", locale: Locale(identifier: "pt-BR")),
			workoutCount: 36,
			subtitle: "Weekly rhythm locked in",
			theme: .sunsetTerracotta,
			locale: Locale(identifier: "pt-BR")
		)
		let pngHeader: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

		let data = renderer.renderPNGData(for: payload)

		#expect(data != nil)
		#expect((data?.count ?? 0) > pngHeader.count)
		#expect(Array((data ?? Data()).prefix(8)) == pngHeader)
	}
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
		let headLayer = CPYCosmeticLayer(
			itemId: "head_yuzu",
			assetName: "head_yuzu",
			anchorsByStageId: ["1": headAnchor1, "3A": headAnchor3A]
		)
		let sceneLayer = CPYCosmeticLayer(
			itemId: "scene_onsen",
			assetName: "scene_onsen",
			anchorsByStageId: ["3A": sceneAnchor3A]
		)

		let resolved = CPYStageAnchorLayout.resolvedLayers(
			stageId: "3A",
			layers: [
				CPYCosmeticLayerInput(slot: .head, layer: headLayer),
				CPYCosmeticLayerInput(slot: .scene, layer: sceneLayer)
			],
			stageSize: stageSize
		)

		#expect(resolved.map(\.itemId) == ["scene_onsen", "head_yuzu"])
		#expect(resolved.first?.anchor == sceneAnchor3A)
		#expect(resolved.last?.anchor == headAnchor3A)
		#expect(resolved.first?.anchor.zIndex ?? 0 < CPYStageAnchorLayout.mascotZIndex)
		#expect(resolved.last?.anchor.zIndex ?? 0 > CPYStageAnchorLayout.mascotZIndex)
		#expect(resolved.last?.translation == CGPoint(x: 24, y: -60))
	}

	@Test func resolvedLayers_fallsBackToDefaultAnchorWhenStageMissing() {
		let stageSize = CGSize(width: 260, height: 260)
		let onlyStage1Anchor = CPYStageAnchor(stageId: "1", offsetX: 0.1, offsetY: -0.1, scale: 1.2, zIndex: 3)
		let headLayer = CPYCosmeticLayer(
			itemId: "head_crown",
			assetName: "head_crown",
			anchorsByStageId: ["1": onlyStage1Anchor]
		)
		let sceneLayer = CPYCosmeticLayer(itemId: "scene_meadow", assetName: "scene_meadow")

		let resolved = CPYStageAnchorLayout.resolvedLayers(
			stageId: "3B",
			layers: [
				CPYCosmeticLayerInput(slot: .head, layer: headLayer),
				CPYCosmeticLayerInput(slot: .scene, layer: sceneLayer)
			],
			stageSize: stageSize
		)

		#expect(resolved.count == 2)
		#expect(resolved[0].anchor == CPYStageAnchorLayout.defaultAnchor(for: .scene, stageId: "3B"))
		#expect(resolved[1].anchor == CPYStageAnchorLayout.defaultAnchor(for: .head, stageId: "3B"))
	}

	@Test func resolvedLayers_breaksEqualZIndexTiesByItemIdAscending() {
		let first = CPYCosmeticLayer(
			itemId: "b_item",
			assetName: "head_yuzu",
			anchorsByStageId: ["2": CPYStageAnchor(stageId: "2", offsetX: 0, offsetY: 0, zIndex: 1)]
		)
		let second = CPYCosmeticLayer(
			itemId: "a_item",
			assetName: "head_crown",
			anchorsByStageId: ["2": CPYStageAnchor(stageId: "2", offsetX: 0, offsetY: 0, zIndex: 1)]
		)

		let resolved = CPYStageAnchorLayout.resolvedLayers(
			stageId: "2",
			layers: [
				CPYCosmeticLayerInput(slot: .head, layer: first),
				CPYCosmeticLayerInput(slot: .head, layer: second)
			]
		)

		#expect(resolved.map(\.itemId) == ["a_item", "b_item"])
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
		let analytics = SpyShareCardAnalyticsTracker()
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
		#expect(analytics.events == [
			SpyShareCardAnalyticsTracker.RecordedEvent(
				surface: .clubReceipt,
				shareCompleted: true,
				destinationType: "com.apple.UIKit.activity.PostToInstagram"
			)
		])
	}

	@Test func export_tracksCancelledWithNilDestinationWhenDismissed() {
		let presenter = SpyShareSheetPresenter()
		presenter.nextOutcome = CPYShareSheetOutcome(
			completed: false,
			destinationType: "com.apple.UIKit.activity.SaveToCameraRoll"
		)
		let analytics = SpyShareCardAnalyticsTracker()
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
		#expect(analytics.events == [
			SpyShareCardAnalyticsTracker.RecordedEvent(
				surface: .clubAlbum,
				shareCompleted: false,
				destinationType: nil
			)
		])
	}
}

@Suite("Share Card Themes & Localization")
struct CPYShareCardThemeAndL10nTests {
	@Test(arguments: CPYShareCardTheme.allCases)
	func themePalette_meetsWCAGAAContrast(_ theme: CPYShareCardTheme) {
		let palette = theme.palette
		let minimumTextRatio = 4.5

		let foregroundOnSurface = CPYContrast.ratio(palette.foregroundHex, palette.surfaceHex)
		let secondaryOnSurface = CPYContrast.ratio(palette.secondaryForegroundHex, palette.surfaceHex)
		let watermarkOnSurface = CPYContrast.ratio(palette.watermarkHex, palette.surfaceHex)
		let onAccentOnAccent = CPYContrast.ratio(palette.onAccentHex, palette.accentHex)

		#expect(foregroundOnSurface >= minimumTextRatio)
		#expect(secondaryOnSurface >= minimumTextRatio)
		#expect(watermarkOnSurface >= minimumTextRatio)
		#expect(onAccentOnAccent >= minimumTextRatio)
	}

	@Test func localization_rendersEnglishAndPortugueseStringsAccurately() {
		let en = Locale(identifier: "en")
		let ptBR = Locale(identifier: "pt-BR")

		let enCount = CPYL10n.tr(CPYL10n.Key.shareCardWorkoutsCountFormat, 24, locale: en)
		let ptCount = CPYL10n.tr(CPYL10n.Key.shareCardWorkoutsCountFormat, 24, locale: ptBR)
		let enWatermark = CPYL10n.tr(CPYL10n.Key.shareCardWatermark, locale: en)
		let ptWatermark = CPYL10n.tr(CPYL10n.Key.shareCardWatermark, locale: ptBR)
		let enStage3B = CPYShareCardPayload.defaultStageTitle(for: "3B", locale: en)
		let ptStage3B = CPYShareCardPayload.defaultStageTitle(for: "3B", locale: ptBR)

		#expect(enCount == "24 workouts logged")
		#expect(ptCount == "24 treinos registrados")
		#expect(enWatermark == "CapyClub · Move at your pace")
		#expect(ptWatermark == "CapyClub · No seu ritmo")
		#expect(enStage3B == "Stage 3B · Agile")
		#expect(ptStage3B == "Estágio 3B · Ágil")
	}
}
