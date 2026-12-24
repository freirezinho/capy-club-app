@testable import CapyClubUI
import Foundation
import Testing
#if canImport(HealthKit)
import HealthKit
#endif

private enum CPYMockHealthError: Error {
	case failed
}

// swiftlint:disable:next no_unchecked_sendable
private final class CPYMockHealthStoreClient: CPYHealthStoreClient, @unchecked Sendable {
	var isHealthDataAvailable = true
	var authStatus: CPYHealthAuthState = .notDetermined
	var requestAuthError: Error?
	var workoutBatch = CPYHealthWorkoutBatch(samples: [], anchorData: nil)
	var workoutError: Error?
	var stepCountResult: Result<Int?, Error> = .success(nil)

	private(set) var lastSinceDate: Date?
	private(set) var lastAnchorData: Data?
	private(set) var lastStepRange: (start: Date, end: Date)?
	private(set) var requestAuthCallCount = 0

	func requestReadAuthorization() async throws {
		requestAuthCallCount += 1
		if let requestAuthError { throw requestAuthError }
	}

	func authorizationRequestStatus() async -> CPYHealthAuthState {
		authStatus
	}

	func executeAnchoredWorkoutQuery(since: Date, anchorData: Data?) async throws -> CPYHealthWorkoutBatch {
		lastSinceDate = since
		lastAnchorData = anchorData
		if let workoutError { throw workoutError }
		return workoutBatch
	}

	func fetchStepCount(from start: Date, to end: Date) async throws -> Int? {
		lastStepRange = (start, end)
		return try stepCountResult.get()
	}
}

// swiftlint:disable:next no_unchecked_sendable
private final class CPYMockPedometerClient: CPYPedometerClient, @unchecked Sendable {
	var isStepCountingAvailable = true
	var stepCountResult: Result<Int?, Error> = .success(nil)
	private(set) var queryCallCount = 0

	func queryStepCount(from start: Date, to end: Date) async throws -> Int? {
		queryCallCount += 1
		return try stepCountResult.get()
	}
}

@Suite("HealthKit sync window")
struct CPYHealthSyncWindowTests {
	private static let day: TimeInterval = 86_400
	private static let now = Date(timeIntervalSince1970: 1_700_000_000)

	@Test func usesSevenDayLookbackWhenOnboardedLongAgo() {
		let onboarded = Self.now.addingTimeInterval(-30 * Self.day)

		let since = CPYHealthSyncWindow.effectiveSinceDate(now: Self.now, onboardedAt: onboarded)

		#expect(since == Self.now.addingTimeInterval(-7 * Self.day))
	}

	@Test func clampsSevenDayLookbackToOnboardedAtForNewUser() {
		let onboarded = Self.now.addingTimeInterval(-2 * Self.day)

		let since = CPYHealthSyncWindow.effectiveSinceDate(now: Self.now, onboardedAt: onboarded)

		#expect(since == onboarded)
	}

	@Test func prefersAnchorWhenAfterOnboardedAt() {
		let onboarded = Self.now.addingTimeInterval(-30 * Self.day)
		let anchor = Self.now.addingTimeInterval(-Self.day)

		let since = CPYHealthSyncWindow.effectiveSinceDate(now: Self.now, onboardedAt: onboarded, anchorSince: anchor)

		#expect(since == anchor)
	}

	@Test func clampsOldAnchorToOnboardedAt() {
		let onboarded = Self.now.addingTimeInterval(-2 * Self.day)
		let anchor = Self.now.addingTimeInterval(-10 * Self.day)

		let since = CPYHealthSyncWindow.effectiveSinceDate(now: Self.now, onboardedAt: onboarded, anchorSince: anchor)

		#expect(since == onboarded)
	}
}

@Suite("HealthKit adapter")
struct CPYHealthKitAdapterTests {
	private static let day: TimeInterval = 86_400
	private static let now = Date(timeIntervalSince1970: 1_766_400_000)

	private static var utcCalendar: Calendar {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
		return calendar
	}

	private func makeAdapter(
		store: CPYMockHealthStoreClient,
		pedometer: CPYMockPedometerClient
	) -> CPYHealthKitAdapter {
		CPYHealthKitAdapter(
			healthStore: store,
			pedometer: pedometer,
			calendar: Self.utcCalendar,
			now: { Self.now }
		)
	}

	@Test func requestAuthorization_returnsUnavailableWhenHealthKitUnavailable() async {
		let store = CPYMockHealthStoreClient()
		store.isHealthDataAvailable = false
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		let state = await adapter.requestAuthorization()

		#expect(state == .unavailable)
		#expect(store.requestAuthCallCount == 0)
	}

	@Test func requestAuthorization_returnsPromptCompletedOnSuccess() async {
		let store = CPYMockHealthStoreClient()
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		let state = await adapter.requestAuthorization()

		#expect(state == .promptCompleted)
		#expect(store.requestAuthCallCount == 1)
	}

	@Test func requestAuthorization_returnsDeniedOnError() async {
		let store = CPYMockHealthStoreClient()
		store.requestAuthError = CPYMockHealthError.failed
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		let state = await adapter.requestAuthorization()

		#expect(state == .denied)
	}

	@Test func fetchWorkouts_clampsLookbackAndFiltersPreOnboardingSamples() async throws {
		let store = CPYMockHealthStoreClient()
		let onboarded = Self.now.addingTimeInterval(-2 * Self.day)
		let oldWorkout = CPYHealthWorkoutSample(
			externalUUID: "old",
			startedAt: Self.now.addingTimeInterval(-4 * Self.day),
			endedAt: Self.now.addingTimeInterval(-3 * Self.day),
			durationSeconds: 3_600,
			rawActivityType: "RUNNING"
		)
		let validWorkout = CPYHealthWorkoutSample(
			externalUUID: "valid",
			startedAt: Self.now.addingTimeInterval(-3_600),
			endedAt: Self.now,
			durationSeconds: 3_600,
			rawActivityType: "WEIGHTLIFTING",
			sourceName: "Apple Watch"
		)
		let inputAnchor = Data([0x01, 0x02])
		let outputAnchor = Data([0x03, 0x04])
		store.workoutBatch = CPYHealthWorkoutBatch(samples: [oldWorkout, validWorkout], anchorData: outputAnchor)
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		let result = try await adapter.fetchWorkouts(onboardedAt: onboarded, anchorData: inputAnchor)

		#expect(store.lastSinceDate == onboarded)
		#expect(store.lastAnchorData == inputAnchor)
		#expect(result.samples == [validWorkout])
		#expect(result.anchorData == outputAnchor)
	}

	@Test func fetchWorkouts_passesThroughAnchorSinceWhenAfterOnboardedAt() async throws {
		let store = CPYMockHealthStoreClient()
		let onboarded = Self.now.addingTimeInterval(-30 * Self.day)
		let anchorSince = Self.now.addingTimeInterval(-Self.day)
		let beforeAnchor = CPYHealthWorkoutSample(
			externalUUID: "before-anchor",
			startedAt: Self.now.addingTimeInterval(-3 * Self.day),
			endedAt: Self.now.addingTimeInterval(-2 * Self.day),
			durationSeconds: 1_800,
			rawActivityType: "RUNNING"
		)
		let afterAnchor = CPYHealthWorkoutSample(
			externalUUID: "after-anchor",
			startedAt: Self.now.addingTimeInterval(-3_600),
			endedAt: Self.now,
			durationSeconds: 3_600,
			rawActivityType: "CYCLING"
		)
		store.workoutBatch = CPYHealthWorkoutBatch(samples: [beforeAnchor, afterAnchor], anchorData: nil)
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		let result = try await adapter.fetchWorkouts(
			onboardedAt: onboarded,
			anchorData: nil,
			anchorSince: anchorSince
		)

		#expect(store.lastSinceDate == anchorSince)
		#expect(result.samples == [afterAnchor])
	}

	@Test func fetchWorkouts_clampsAnchorSinceBeforeOnboardedAt() async throws {
		let store = CPYMockHealthStoreClient()
		let onboarded = Self.now.addingTimeInterval(-2 * Self.day)
		let anchorSince = Self.now.addingTimeInterval(-10 * Self.day)
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		_ = try await adapter.fetchWorkouts(
			onboardedAt: onboarded,
			anchorData: nil,
			anchorSince: anchorSince
		)

		#expect(store.lastSinceDate == onboarded)
	}

	@Test func fetchWorkouts_returnsEmptyWhenUnavailable() async throws {
		let store = CPYMockHealthStoreClient()
		store.isHealthDataAvailable = false
		let anchor = Data([0xAA])
		let adapter = makeAdapter(store: store, pedometer: CPYMockPedometerClient())

		let result = try await adapter.fetchWorkouts(onboardedAt: Self.now.addingTimeInterval(-Self.day), anchorData: anchor)

		#expect(result.samples.isEmpty)
		#expect(result.anchorData == anchor)
	}

	@Test func fetchDailySteps_usesHealthKitWhenAvailable() async {
		let store = CPYMockHealthStoreClient()
		store.stepCountResult = .success(5_400)
		let pedometer = CPYMockPedometerClient()
		let adapter = makeAdapter(store: store, pedometer: pedometer)

		let summary = await adapter.fetchDailySteps(for: "2026-12-22")

		#expect(summary == CPYHealthStepSummary(dateIso: "2026-12-22", stepCount: 5_400, source: .healthKit))
		#expect(pedometer.queryCallCount == 0)
	}

	@Test func fetchDailySteps_fallsBackToPedometerWhenHealthKitThrows() async {
		let store = CPYMockHealthStoreClient()
		store.stepCountResult = .failure(CPYMockHealthError.failed)
		let pedometer = CPYMockPedometerClient()
		pedometer.stepCountResult = .success(3_250)
		let adapter = makeAdapter(store: store, pedometer: pedometer)

		let summary = await adapter.fetchDailySteps(for: "2026-12-22")

		#expect(summary == CPYHealthStepSummary(dateIso: "2026-12-22", stepCount: 3_250, source: .pedometerFallback))
		#expect(pedometer.queryCallCount == 1)
	}

	@Test func fetchDailySteps_fallsBackToPedometerWhenHealthKitReturnsZero() async {
		let store = CPYMockHealthStoreClient()
		store.stepCountResult = .success(0)
		let pedometer = CPYMockPedometerClient()
		pedometer.stepCountResult = .success(4_100)
		let adapter = makeAdapter(store: store, pedometer: pedometer)

		let summary = await adapter.fetchDailySteps(for: "2026-12-22")

		#expect(summary == CPYHealthStepSummary(dateIso: "2026-12-22", stepCount: 4_100, source: .pedometerFallback))
	}

	@Test func fetchDailySteps_returnsUnavailableOnInvalidDate() async {
		let adapter = makeAdapter(store: CPYMockHealthStoreClient(), pedometer: CPYMockPedometerClient())

		let summary = await adapter.fetchDailySteps(for: "not-a-date")

		#expect(summary == CPYHealthStepSummary(dateIso: "not-a-date", stepCount: 0, source: .unavailable))
	}

	@Test func fetchDailySteps_returnsUnavailableWhenBothFail() async {
		let store = CPYMockHealthStoreClient()
		store.stepCountResult = .failure(CPYMockHealthError.failed)
		let pedometer = CPYMockPedometerClient()
		pedometer.stepCountResult = .failure(CPYMockHealthError.failed)
		let adapter = makeAdapter(store: store, pedometer: pedometer)

		let summary = await adapter.fetchDailySteps(for: "2026-12-22")

		#expect(summary == CPYHealthStepSummary(dateIso: "2026-12-22", stepCount: 0, source: .unavailable))
	}

	#if canImport(HealthKit)
	@Test func workoutMapper_mapsKnownTypes() {
		let cases: [(HKWorkoutActivityType, String)] = [
			(.traditionalStrengthTraining, "WEIGHTLIFTING"),
			(.functionalStrengthTraining, "WEIGHTLIFTING"),
			(.running, "RUNNING"),
			(.walking, "WALKING"),
			(.cycling, "CYCLING"),
			(.yoga, "YOGA"),
			(.pilates, "PILATES"),
			(.mindAndBody, "MOBILITY"),
			(.other, "OTHER"),
		]

		let mapped = cases.map { CPYHealthWorkoutMapper.modalityName(for: $0.0) }

		#expect(mapped == cases.map(\.1))
	}
	#endif
}
