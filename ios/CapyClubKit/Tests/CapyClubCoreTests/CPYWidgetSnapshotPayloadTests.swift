@testable import CapyClubCore
import CapyClubShared
import Foundation
import Testing

@Suite("Widget Snapshot Payload")
struct CPYWidgetSnapshotPayloadTests {
	@Test func codable_roundTripsAllFieldsAndAssetSources() throws {
		let payload = CPYWidgetSnapshotPayload(
			isOnboarded: true,
			mascotName: "Yuzu",
			stageId: "3A",
			moodState: .activeGlow,
			weeklyCompleted: 3,
			weeklyGoal: 4,
			restedBonusReady: false,
			restedBonusReadyAtEpochMs: 1_700_086_400_000,
			tier: .pro,
			equippedHeadAsset: CPYCosmeticAssetPayload(
				itemId: "head_towel",
				source: .bundled(resourceName: "head_towel"),
				anchorsByStageId: [
					"3A": CPYStageAnchorPayload(stageId: "3A", offsetX: 2.5, offsetY: -4.0, scale: 1.1, rotationDeg: 5.0, zIndex: 2)
				]
			),
			equippedSceneAsset: CPYCosmeticAssetPayload(
				itemId: "scene_onsen",
				source: .cachedAppGroup(relativePath: "cosmetics/onsen.png")
			),
			equippedWidgetFrameAsset: nil,
			glowExpiresAtEpochMs: 1_700_007_200_000,
			day4TransitionEpochMs: 1_700_345_600_000,
			day14TransitionEpochMs: 1_701_209_600_000,
			nextMidnightEpochMs: 1_700_086_400_000,
			nextWeekStartEpochMs: 1_700_432_000_000
		)

		let data = try JSONEncoder().encode(payload)
		let decoded = try JSONDecoder().decode(CPYWidgetSnapshotPayload.self, from: data)

		#expect(decoded == payload)
	}

	@Test func kmpMapping_roundTripsSnapshotAssetsAndAnchors() {
		let kmpSnapshot = CPYWidgetSnapshot(
			isOnboarded: true,
			mascotName: "Boba",
			stageId: "2",
			moodState: .chilling,
			weeklyCompleted: 2,
			weeklyGoal: 3,
			restedBonusReady: true,
			restedBonusReadyAtEpochMs: nil,
			tier: .pro,
			equippedHeadAsset: CPYCosmeticAssetRef(
				itemId: "head_leaf",
				source: CPYCosmeticAssetSourceBundled(resourceName: "head_leaf"),
				anchorsByStageId: [
					"2": CPYStageAnchor(stageId: "2", offsetX: 1.0, offsetY: -2.0, scale: 0.9, rotationDeg: -3.0, zIndex: 3)
				]
			),
			equippedSceneAsset: CPYCosmeticAssetRef(
				itemId: "scene_garden",
				source: CPYCosmeticAssetSourceCachedAppGroup(relativePath: "scenes/garden.png"),
				anchorsByStageId: [:]
			),
			equippedWidgetFrameAsset: nil,
			glowExpiresAtEpochMs: KotlinLong(longLong: 1_700_007_200_000),
			day4TransitionEpochMs: 1_700_345_600_000,
			day14TransitionEpochMs: 1_701_209_600_000,
			nextMidnightEpochMs: 1_700_086_400_000,
			nextWeekStartEpochMs: 1_700_432_000_000
		)

		let payload = CPYWidgetSnapshotPayload(kmp: kmpSnapshot)
		let roundTripped = payload.toKMP()

		#expect(roundTripped == kmpSnapshot)
	}

	@Test func preOnboarding_clampsWeeklyGoalAndSetsSafeDefaults() {
		let fallback = CPYWidgetSnapshotPayload.preOnboarding(mascotName: "Mochi", weeklyGoal: 9, tier: .free)

		#expect(fallback.isOnboarded == false)
		#expect(fallback.mascotName == "Mochi")
		#expect(fallback.stageId == "1")
		#expect(fallback.moodState == .normal)
		#expect(fallback.weeklyCompleted == 0)
		#expect(fallback.weeklyGoal == 7)
		#expect(fallback.restedBonusReady == false)
	}
}
