@testable import CapyClubCore
import CapyClubShared
import Foundation
import os
import Testing

private final class SpyWidgetTimelineReloader: CPYWidgetTimelineReloader, Sendable {
	private let count = OSAllocatedUnfairLock(initialState: 0)

	var reloadCount: Int {
		count.withLock { $0 }
	}

	func reloadAllTimelines() {
		count.withLock { $0 += 1 }
	}
}

private struct TempWidgetContainer {
	let directoryURL: URL
	let suiteName: String

	init() {
		let id = UUID().uuidString
		self.directoryURL = FileManager.default.temporaryDirectory
			.appendingPathComponent("capyclub-widget-tests-\(id)", isDirectory: true)
		self.suiteName = "com.capyclub.tests.widget.\(id)"
	}

	func makeStore() -> CPYWidgetSnapshotStore {
		CPYWidgetSnapshotStore(
			containerURL: directoryURL,
			userDefaultsSuiteName: suiteName
		)
	}

	func cleanup() {
		try? FileManager.default.removeItem(at: directoryURL)
		UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
	}
}

@Suite("Widget Snapshot Store & Publisher")
struct CPYWidgetSnapshotStoreTests {
	@Test func writeAndRead_roundTripsSnapshotWithFileProtection() throws {
		let container = TempWidgetContainer()
		defer { container.cleanup() }
		let store = container.makeStore()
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
			glowExpiresAtEpochMs: 1_700_007_200_000,
			day4TransitionEpochMs: 1_700_345_600_000,
			day14TransitionEpochMs: 1_701_209_600_000,
			nextMidnightEpochMs: 1_700_086_400_000,
			nextWeekStartEpochMs: 1_700_432_000_000
		)

		try store.write(payload)
		let decoded = store.read()
		let attributes = try FileManager.default.attributesOfItem(atPath: store.snapshotURL.path)

		#expect(decoded == payload)
		if let protection = attributes[.protectionKey] as? FileProtectionType {
			#expect(protection == .completeUntilFirstUserAuthentication)
		}
	}

	@Test func readOrPreOnboarding_returnsPreOnboardingFallbackWhenFileIsMissing() {
		let container = TempWidgetContainer()
		defer { container.cleanup() }
		let store = container.makeStore()

		let fallback = store.readOrPreOnboarding(mascotName: "Mochi", weeklyGoal: 4, tier: .free)

		#expect(fallback.isOnboarded == false)
		#expect(fallback.mascotName == "Mochi")
		#expect(fallback.weeklyGoal == 4)
		#expect(fallback.weeklyCompleted == 0)
	}

	@Test func renderingMode_roundTripsThroughSuiteDefaults() {
		let container = TempWidgetContainer()
		defer { container.cleanup() }
		let store = container.makeStore()

		#expect(store.readRenderingMode() == nil)
		store.writeRenderingMode("accented")

		#expect(store.readRenderingMode() == "accented")
	}

	@Test func publisherAndHookAdapter_writeSnapshotAndReloadTimelines() {
		let container = TempWidgetContainer()
		defer { container.cleanup() }
		let store = container.makeStore()
		let reloader = SpyWidgetTimelineReloader()
		let publisher = CPYWidgetSnapshotPublisher(store: store, reloader: reloader)
		let hookAdapter = CPYWidgetSnapshotHookAdapter(publisher: publisher)
		let kmpSnapshot = CPYWidgetSnapshot(
			isOnboarded: true,
			mascotName: "Capy",
			stageId: "1",
			moodState: .normal,
			weeklyCompleted: 1,
			weeklyGoal: 3,
			restedBonusReady: false,
			restedBonusReadyAtEpochMs: nil,
			tier: .free,
			equippedHeadAsset: nil,
			equippedSceneAsset: nil,
			equippedWidgetFrameAsset: nil,
			glowExpiresAtEpochMs: nil,
			day4TransitionEpochMs: 0,
			day14TransitionEpochMs: 0,
			nextMidnightEpochMs: 1_700_086_400_000,
			nextWeekStartEpochMs: 1_700_432_000_000
		)

		hookAdapter.onSnapshotUpdated(snapshot: kmpSnapshot)

		#expect(reloader.reloadCount == 1)
		#expect(store.read() == CPYWidgetSnapshotPayload(kmp: kmpSnapshot))
	}
}
