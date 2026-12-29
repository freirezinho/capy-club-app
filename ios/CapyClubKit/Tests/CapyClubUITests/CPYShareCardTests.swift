@testable import CapyClubUI
import CoreGraphics
import Foundation
import Testing
import UIKit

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
