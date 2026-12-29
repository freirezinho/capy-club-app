@testable import CapyClubUI
import CoreGraphics
import Foundation
import SnapshotTesting
import Testing
import UIKit

@MainActor
@Suite("Share Card Golden Snapshots")
struct CPYShareCardSnapshotTests {
	private static func stageTransform(
		offsetX: CGFloat,
		offsetY: CGFloat,
		scale: CGFloat = 1.0,
		rotationDeg: CGFloat = 0.0
	) -> CGAffineTransform {
		let stage = CPYShareCardMetrics.stageSize
		return CGAffineTransform(translationX: offsetX * stage.width, y: offsetY * stage.height)
			.rotated(by: rotationDeg * .pi / 180)
			.scaledBy(x: scale, y: scale)
	}

	@Test func golden_englishStage3A_warmCreamWithCosmetics() {
		let locale = Locale(identifier: "en")
		let scene = CPYShareCardRenderLayer(
			slot: .scene,
			itemId: "scene_sunrise_meadow",
			assetName: "scene_sunrise_meadow",
			zIndex: -1,
			transform: Self.stageTransform(offsetX: 0, offsetY: 0.02)
		)
		let head = CPYShareCardRenderLayer(
			slot: .head,
			itemId: "head_yuzu",
			assetName: "head_yuzu",
			zIndex: 1,
			transform: Self.stageTransform(offsetX: 0.17, offsetY: -0.29, scale: 1.05, rotationDeg: 8)
		)
		let payload = CPYShareCardPayload(
			mascotName: "Capi",
			stageId: "3A",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "3A", locale: locale),
			workoutCount: 38,
			subtitle: "Consistent strength, gentle pace.",
			theme: .warmCream,
			layers: [scene, head],
			locale: locale
		)

		let image = CPYShareCardRenderer().renderImage(for: payload)

		assertSnapshot(
			of: image,
			as: .image(precision: 0.98, perceptualPrecision: 0.98),
			named: "en.stage3A.warmCream",
			record: Golden.isRecording ? .all : nil,
			file: #filePath,
			testName: "test_golden_englishStage3A_warmCreamWithCosmetics"
		)
	}

	@Test func golden_portugueseStage3B_onsenNightWithCosmetics() {
		let locale = Locale(identifier: "pt-BR")
		let scene = CPYShareCardRenderLayer(
			slot: .scene,
			itemId: "scene_onsen_steam",
			assetName: "scene_onsen_steam",
			zIndex: -1
		)
		let head = CPYShareCardRenderLayer(
			slot: .head,
			itemId: "head_sweatband",
			assetName: "head_sweatband",
			zIndex: 1,
			transform: Self.stageTransform(offsetX: 0.19, offsetY: -0.23, scale: 0.95, rotationDeg: -6)
		)
		let payload = CPYShareCardPayload(
			mascotName: "Batatinha",
			stageId: "3B",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "3B", locale: locale),
			workoutCount: 42,
			subtitle: "Leveza e constância em cada semana.",
			theme: .onsenNight,
			layers: [scene, head],
			locale: locale
		)

		let image = CPYShareCardRenderer().renderImage(for: payload)

		assertSnapshot(
			of: image,
			as: .image(precision: 0.98, perceptualPrecision: 0.98),
			named: "ptBR.stage3B.onsenNight",
			record: Golden.isRecording ? .all : nil,
			file: #filePath,
			testName: "test_golden_portugueseStage3B_onsenNightWithCosmetics"
		)
	}

	@Test func golden_englishStage1_sunsetTerracottaMinimal() {
		let locale = Locale(identifier: "en")
		let payload = CPYShareCardPayload(
			mascotName: "Mochi",
			stageId: "1",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "1", locale: locale),
			workoutCount: 1,
			subtitle: "First move in the books.",
			theme: .sunsetTerracotta,
			locale: locale
		)

		let image = CPYShareCardRenderer().renderImage(for: payload)

		assertSnapshot(
			of: image,
			as: .image(precision: 0.98, perceptualPrecision: 0.98),
			named: "en.stage1.sunsetTerracotta",
			record: Golden.isRecording ? .all : nil,
			file: #filePath,
			testName: "test_golden_englishStage1_sunsetTerracottaMinimal"
		)
	}
}
