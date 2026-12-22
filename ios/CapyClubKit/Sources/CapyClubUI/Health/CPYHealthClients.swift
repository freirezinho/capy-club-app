import Foundation

/// Injectable HealthKit boundary so `CPYHealthKitAdapter` can be unit-tested without hardware or entitlements.
public protocol CPYHealthStoreClient: Sendable {
	var isHealthDataAvailable: Bool { get }
	func requestReadAuthorization() async throws
	func authorizationRequestStatus() async -> CPYHealthAuthState
	func executeAnchoredWorkoutQuery(since: Date, anchorData: Data?) async throws -> CPYHealthWorkoutBatch
	func fetchStepCount(from start: Date, to end: Date) async throws -> Int?
}

/// Injectable CoreMotion pedometer boundary used as a fallback when HealthKit steps are unavailable or denied.
public protocol CPYPedometerClient: Sendable {
	var isStepCountingAvailable: Bool { get }
	func queryStepCount(from start: Date, to end: Date) async throws -> Int?
}

#if canImport(HealthKit)
import HealthKit

public final class CPYLiveHealthStoreClient: CPYHealthStoreClient, @unchecked Sendable {
	private let store: HKHealthStore

	public init(store: HKHealthStore = HKHealthStore()) {
		self.store = store
	}

	public var isHealthDataAvailable: Bool {
		HKHealthStore.isHealthDataAvailable()
	}

	private var readTypes: Set<HKObjectType> {
		var types: Set<HKObjectType> = [HKObjectType.workoutType()]
		if let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) {
			types.insert(stepType)
		}
		return types
	}

	public func requestReadAuthorization() async throws {
		try await store.requestAuthorization(toShare: [], read: readTypes)
	}

	public func authorizationRequestStatus() async -> CPYHealthAuthState {
		guard isHealthDataAvailable else { return .unavailable }
		return await withCheckedContinuation { continuation in
			store.getRequestStatusForAuthorization(toShare: [], read: readTypes) { status, error in
				if error != nil {
					continuation.resume(returning: .notDetermined)
					return
				}
				switch status {
				case .shouldRequest:
					continuation.resume(returning: .notDetermined)
				case .unnecessary:
					continuation.resume(returning: .promptCompleted)
				case .unknown:
					continuation.resume(returning: .notDetermined)
				@unknown default:
					continuation.resume(returning: .notDetermined)
				}
			}
		}
	}

	public func executeAnchoredWorkoutQuery(since: Date, anchorData: Data?) async throws -> CPYHealthWorkoutBatch {
		let anchor = Self.decodeAnchor(from: anchorData)
		let predicate = HKQuery.predicateForSamples(withStart: since, end: nil, options: .strictEndDate)

		return try await withCheckedThrowingContinuation { continuation in
			let query = HKAnchoredObjectQuery(
				type: HKObjectType.workoutType(),
				predicate: predicate,
				anchor: anchor,
				limit: HKObjectQueryNoLimit
			) { _, samples, _, newAnchor, error in
				if let error {
					continuation.resume(throwing: error)
					return
				}
				let workouts = (samples as? [HKWorkout] ?? []).map { workout in
					CPYHealthWorkoutSample(
						externalUUID: workout.uuid.uuidString,
						startedAt: workout.startDate,
						endedAt: workout.endDate,
						durationSeconds: max(0, Int(workout.duration.rounded())),
						rawActivityType: CPYHealthWorkoutMapper.modalityName(for: workout.workoutActivityType),
						sourceName: workout.sourceRevision.source.name
					)
				}
				let encodedAnchor = Self.encodeAnchor(newAnchor)
				continuation.resume(returning: CPYHealthWorkoutBatch(samples: workouts, anchorData: encodedAnchor))
			}
			store.execute(query)
		}
	}

	public func fetchStepCount(from start: Date, to end: Date) async throws -> Int? {
		guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
			return nil
		}
		let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)

		return try await withCheckedThrowingContinuation { continuation in
			let query = HKStatisticsQuery(
				quantityType: stepType,
				quantitySamplePredicate: predicate,
				options: .cumulativeSum
			) { _, statistics, error in
				if let error {
					continuation.resume(throwing: error)
					return
				}
				guard let sum = statistics?.sumQuantity() else {
					continuation.resume(returning: nil)
					return
				}
				continuation.resume(returning: max(0, Int(sum.doubleValue(for: .count()).rounded())))
			}
			store.execute(query)
		}
	}

	private static func decodeAnchor(from data: Data?) -> HKQueryAnchor? {
		guard let data else { return nil }
		return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
	}

	private static func encodeAnchor(_ anchor: HKQueryAnchor?) -> Data? {
		guard let anchor else { return nil }
		return try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true)
	}
}
#endif

#if canImport(CoreMotion)
import CoreMotion

public final class CPYLivePedometerClient: CPYPedometerClient, @unchecked Sendable {
	private let pedometer: CMPedometer

	public init(pedometer: CMPedometer = CMPedometer()) {
		self.pedometer = pedometer
	}

	public var isStepCountingAvailable: Bool {
		CMPedometer.isStepCountingAvailable()
	}

	public func queryStepCount(from start: Date, to end: Date) async throws -> Int? {
		guard isStepCountingAvailable else { return nil }
		return try await withCheckedThrowingContinuation { continuation in
			pedometer.queryPedometerData(from: start, to: end) { data, error in
				if let error {
					continuation.resume(throwing: error)
					return
				}
				guard let steps = data?.numberOfSteps.intValue else {
					continuation.resume(returning: nil)
					return
				}
				continuation.resume(returning: max(0, steps))
			}
		}
	}
}
#endif
