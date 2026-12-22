import Foundation

/// Platform-native async HealthKit adapter with 7-day lookback clamping and `CMPedometer` fallback.
public final class CPYHealthKitAdapter: Sendable {
	private let healthStore: CPYHealthStoreClient
	private let pedometer: CPYPedometerClient
	private let calendar: Calendar
	private let now: @Sendable () -> Date

	public init(
		healthStore: CPYHealthStoreClient,
		pedometer: CPYPedometerClient,
		calendar: Calendar = .current,
		now: @escaping @Sendable () -> Date = { Date() }
	) {
		self.healthStore = healthStore
		self.pedometer = pedometer
		self.calendar = calendar
		self.now = now
	}

	#if canImport(HealthKit) && canImport(CoreMotion)
	public convenience init(
		calendar: Calendar = .current,
		now: @escaping @Sendable () -> Date = { Date() }
	) {
		self.init(
			healthStore: CPYLiveHealthStoreClient(),
			pedometer: CPYLivePedometerClient(),
			calendar: calendar,
			now: now
		)
	}
	#endif

	public func currentAuthorizationState() async -> CPYHealthAuthState {
		guard healthStore.isHealthDataAvailable else { return .unavailable }
		return await healthStore.authorizationRequestStatus()
	}

	public func requestAuthorization() async -> CPYHealthAuthState {
		guard healthStore.isHealthDataAvailable else { return .unavailable }
		do {
			try await healthStore.requestReadAuthorization()
			// HealthKit hides read grant/denial; return honest prompt-completed state.
			return .promptCompleted
		} catch {
			return .denied
		}
	}

	public func fetchWorkouts(
		onboardedAt: Date,
		anchorData: Data? = nil,
		lookbackDays: Int = CPYHealthSyncWindow.defaultLookbackDays
	) async throws -> CPYHealthWorkoutBatch {
		guard healthStore.isHealthDataAvailable else {
			return CPYHealthWorkoutBatch(samples: [], anchorData: anchorData)
		}
		let since = CPYHealthSyncWindow.effectiveSinceDate(
			now: now(),
			onboardedAt: onboardedAt,
			anchorSince: nil,
			lookbackDays: lookbackDays
		)
		let batch = try await healthStore.executeAnchoredWorkoutQuery(since: since, anchorData: anchorData)
		let clampedSamples = batch.samples.filter { $0.endedAt >= since }
		return CPYHealthWorkoutBatch(samples: clampedSamples, anchorData: batch.anchorData)
	}

	public func fetchDailySteps(for dateIso: String) async -> CPYHealthStepSummary {
		guard let bounds = dayBounds(for: dateIso) else {
			return CPYHealthStepSummary(dateIso: dateIso, stepCount: 0, source: .unavailable)
		}

		if healthStore.isHealthDataAvailable {
			do {
				if let hkSteps = try await healthStore.fetchStepCount(from: bounds.start, to: bounds.end) {
					if hkSteps > 0 {
						return CPYHealthStepSummary(dateIso: dateIso, stepCount: hkSteps, source: .healthKit)
					}
					if let fallback = await queryPedometerSteps(from: bounds.start, to: bounds.end), fallback > 0 {
						return CPYHealthStepSummary(dateIso: dateIso, stepCount: fallback, source: .pedometerFallback)
					}
					return CPYHealthStepSummary(dateIso: dateIso, stepCount: 0, source: .healthKit)
				}
			} catch {
				// Fall through to pedometer fallback when HealthKit step reads fail.
			}
		}

		if let fallback = await queryPedometerSteps(from: bounds.start, to: bounds.end) {
			return CPYHealthStepSummary(dateIso: dateIso, stepCount: fallback, source: .pedometerFallback)
		}
		return CPYHealthStepSummary(dateIso: dateIso, stepCount: 0, source: .unavailable)
	}

	private func queryPedometerSteps(from start: Date, to end: Date) async -> Int? {
		guard pedometer.isStepCountingAvailable else { return nil }
		return try? await pedometer.queryStepCount(from: start, to: end)
	}

	private func dayBounds(for dateIso: String) -> (start: Date, end: Date)? {
		let formatter = DateFormatter()
		formatter.calendar = calendar
		formatter.timeZone = calendar.timeZone
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.dateFormat = "yyyy-MM-dd"
		guard let parsed = formatter.date(from: dateIso) else { return nil }
		let start = calendar.startOfDay(for: parsed)
		guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
		return (start, end)
	}
}
