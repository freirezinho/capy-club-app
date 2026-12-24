@testable import CapyClubUI
import Foundation
import SnapshotTesting
import Testing
import UIKit

@MainActor
@Suite("Share Card Golden Snapshots")
struct CPYShareCardSnapshotTests {
	@Test func golden_englishStage3A_warmCreamWithCosmetics() {
		let locale = Locale(identifier: "en")
		let scene = CPYCosmeticLayer(
			itemId: "scene_sunrise_meadow",
			assetName: "scene_sunrise_meadow",
			anchorsByStageId: [
				"3A": CPYStageAnchor(stageId: "3A", offsetX: 0, offsetY: 0.02, scale: 1.0, rotationDeg: 0, zIndex: -1)
			]
		)
		let head = CPYCosmeticLayer(
			itemId: "head_yuzu",
			assetName: "head_yuzu",
			anchorsByStageId: [
				"3A": CPYStageAnchor(stageId: "3A", offsetX: 0.17, offsetY: -0.29, scale: 1.05, rotationDeg: 8, zIndex: 1)
			]
		)
		let payload = CPYShareCardPayload(
			mascotName: "Capi",
			stageId: "3A",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "3A", locale: locale),
			workoutCount: 38,
			subtitle: "Consistent strength, gentle pace.",
			theme: .warmCream,
			equippedScene: scene,
			equippedHead: head,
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
		let scene = CPYCosmeticLayer(
			itemId: "scene_onsen_steam",
			assetName: "scene_onsen_steam",
			anchorsByStageId: [
				"3B": CPYStageAnchor(stageId: "3B", offsetX: 0, offsetY: 0, scale: 1.0, rotationDeg: 0, zIndex: -1)
			]
		)
		let head = CPYCosmeticLayer(
			itemId: "head_sweatband",
			assetName: "head_sweatband",
			anchorsByStageId: [
				"3B": CPYStageAnchor(stageId: "3B", offsetX: 0.19, offsetY: -0.23, scale: 0.95, rotationDeg: -6, zIndex: 1)
			]
		)
		let payload = CPYShareCardPayload(
			mascotName: "Batatinha",
			stageId: "3B",
			stageTitle: CPYShareCardPayload.defaultStageTitle(for: "3B", locale: locale),
			workoutCount: 42,
			subtitle: "Leveza e constância em cada semana.",
			theme: .onsenNight,
			equippedScene: scene,
			equippedHead: head,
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
