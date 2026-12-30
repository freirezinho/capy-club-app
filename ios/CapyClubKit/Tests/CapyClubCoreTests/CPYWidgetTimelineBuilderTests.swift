@testable import CapyClubCore
import Foundation
import Testing

@Suite("Widget Timeline Builder")
struct CPYWidgetTimelineBuilderTests {
	private let baseEpochMs: Int64 = 1_700_000_000_000
	private let hourMs: Int64 = 3_600_000
	private let dayMs: Int64 = 86_400_000

	@Test func buildEntries_emitsOrderedTransitions() {
		let now = Date.cpy.from(epochMs: baseEpochMs)
		let glowEnd = baseEpochMs + 2 * hourMs
		let restedAt = baseEpochMs + dayMs
		let weekStart = baseEpochMs + 2 * dayMs
		let day4At = baseEpochMs + 4 * dayMs
		let day14At = baseEpochMs + 14 * dayMs
		let snapshot = CPYWidgetSnapshotPayload(
			isOnboarded: true,
			mascotName: "Yuzu",
			stageId: "3A",
			moodState: .activeGlow,
			weeklyCompleted: 3,
			weeklyGoal: 3,
			restedBonusReady: false,
			restedBonusReadyAtEpochMs: restedAt,
			tier: .pro,
			glowExpiresAtEpochMs: glowEnd,
			day4TransitionEpochMs: day4At,
			day14TransitionEpochMs: day14At,
			nextMidnightEpochMs: restedAt,
			nextWeekStartEpochMs: weekStart
		)

		let entries = CPYWidgetTimelineBuilder.buildEntries(from: snapshot, now: now)

		#expect(entries.count == 6)
		#expect(entries.map(\.date) == [
			Date.cpy.from(epochMs: baseEpochMs),
			Date.cpy.from(epochMs: glowEnd),
			Date.cpy.from(epochMs: restedAt),
			Date.cpy.from(epochMs: weekStart),
			Date.cpy.from(epochMs: day4At),
			Date.cpy.from(epochMs: day14At)
		])
		#expect(entries[0].snapshot.moodState == .activeGlow)
		#expect(entries[1].snapshot.moodState == .normal)
		#expect(entries[1].snapshot.glowExpiresAtEpochMs == nil)
		#expect(entries[2].snapshot.restedBonusReady == true)
		#expect(entries[2].snapshot.weeklyCompleted == 3)
		#expect(entries[3].snapshot.weeklyCompleted == 0)
		#expect(entries[3].snapshot.restedBonusReady == false)
		#expect(entries[4].snapshot.moodState == .chilling)
		#expect(entries[5].snapshot.moodState == .cozy)
	}

	@Test func buildEntries_neverRevertsProCosmeticsOffline() {
		let now = Date.cpy.from(epochMs: baseEpochMs)
		let headAsset = CPYCosmeticAssetPayload(
			itemId: "pro_crown",
			source: .cachedAppGroup(relativePath: "cosmetics/crown.png")
		)
		let sceneAsset = CPYCosmeticAssetPayload(
			itemId: "pro_onsen",
			source: .bundled(resourceName: "scene_onsen")
		)
		let frameAsset = CPYCosmeticAssetPayload(
			itemId: "pro_gold_frame",
			source: .bundled(resourceName: "frame_gold")
		)
		let snapshot = CPYWidgetSnapshotPayload(
			isOnboarded: true,
			mascotName: "Yuzu",
			stageId: "3A",
			moodState: .activeGlow,
			weeklyCompleted: 3,
			weeklyGoal: 3,
			restedBonusReady: true,
			tier: .pro,
			equippedHeadAsset: headAsset,
			equippedSceneAsset: sceneAsset,
			equippedWidgetFrameAsset: frameAsset,
			glowExpiresAtEpochMs: baseEpochMs + 2 * hourMs,
			day4TransitionEpochMs: baseEpochMs + 4 * dayMs,
			day14TransitionEpochMs: baseEpochMs + 14 * dayMs,
			nextMidnightEpochMs: baseEpochMs + dayMs,
			nextWeekStartEpochMs: baseEpochMs + 2 * dayMs
		)

		let entries = CPYWidgetTimelineBuilder.buildEntries(from: snapshot, now: now)

		#expect(entries.count == 5)
		for entry in entries {
			#expect(entry.snapshot.tier == .pro)
			#expect(entry.snapshot.equippedHeadAsset == headAsset)
			#expect(entry.snapshot.equippedSceneAsset == sceneAsset)
			#expect(entry.snapshot.equippedWidgetFrameAsset == frameAsset)
		}
	}

	@Test func buildEntries_deduplicatesMatchingTimestampsAndIgnoresPastEntries() {
		let now = Date.cpy.from(epochMs: baseEpochMs)
		let sharedFuture = baseEpochMs + dayMs
		let snapshot = CPYWidgetSnapshotPayload(
			isOnboarded: true,
			mascotName: "Capy",
			stageId: "2",
			moodState: .normal,
			weeklyCompleted: 3,
			weeklyGoal: 3,
			restedBonusReady: false,
			restedBonusReadyAtEpochMs: sharedFuture,
			tier: .free,
			glowExpiresAtEpochMs: baseEpochMs - hourMs,
			day4TransitionEpochMs: baseEpochMs - 1_000,
			day14TransitionEpochMs: 0,
			nextMidnightEpochMs: sharedFuture,
			nextWeekStartEpochMs: sharedFuture
		)

		let entries = CPYWidgetTimelineBuilder.buildEntries(from: snapshot, now: now)

		#expect(entries.count == 2)
		#expect(entries[0].date == now)
		#expect(entries[1].date == Date.cpy.from(epochMs: sharedFuture))
		#expect(entries[1].snapshot.weeklyCompleted == 0)
		#expect(entries[1].snapshot.restedBonusReady == false)
	}

	@Test func buildEntries_weekRolloverClearsPreviouslyEarnedRestedBonus() {
		let now = Date.cpy.from(epochMs: baseEpochMs)
		let weekStart = baseEpochMs + dayMs
		let snapshot = CPYWidgetSnapshotPayload(
			isOnboarded: true,
			mascotName: "Mochi",
			stageId: "2",
			moodState: .normal,
			weeklyCompleted: 4,
			weeklyGoal: 3,
			restedBonusReady: true,
			restedBonusReadyAtEpochMs: nil,
			tier: .free,
			glowExpiresAtEpochMs: nil,
			day4TransitionEpochMs: 0,
			day14TransitionEpochMs: 0,
			nextMidnightEpochMs: weekStart,
			nextWeekStartEpochMs: weekStart
		)

		let entries = CPYWidgetTimelineBuilder.buildEntries(from: snapshot, now: now)

		#expect(entries.count == 2)
		#expect(entries[0].snapshot.weeklyCompleted == 4)
		#expect(entries[0].snapshot.restedBonusReady == true)
		#expect(entries[1].snapshot.weeklyCompleted == 0)
		#expect(entries[1].snapshot.restedBonusReady == false)
	}
}
