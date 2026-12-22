import Foundation

/// Honest HealthKit authorization state.
/// HealthKit hides whether read access was granted or denied; `.promptCompleted` must never be
/// displayed as "Sync Active!" until real samples are observed.
public enum CPYHealthAuthState: String, Equatable, Sendable {
	case notDetermined
	case promptCompleted
	case denied
	case unavailable
}

public enum CPYStepSource: String, Equatable, Sendable {
	case healthKit
	case pedometerFallback
	case unavailable
}

public struct CPYHealthWorkoutSample: Equatable, Sendable {
	public let externalUUID: String
	public let startedAt: Date
	public let endedAt: Date
	public let durationSeconds: Int
	public let rawActivityType: String
	public let sourceName: String?

	public init(
		externalUUID: String,
		startedAt: Date,
		endedAt: Date,
		durationSeconds: Int,
		rawActivityType: String,
		sourceName: String? = nil
	) {
		self.externalUUID = externalUUID
		self.startedAt = startedAt
		self.endedAt = endedAt
		self.durationSeconds = durationSeconds
		self.rawActivityType = rawActivityType
		self.sourceName = sourceName
	}
}

public struct CPYHealthWorkoutBatch: Equatable, Sendable {
	public let samples: [CPYHealthWorkoutSample]
	public let anchorData: Data?

	public init(samples: [CPYHealthWorkoutSample], anchorData: Data?) {
		self.samples = samples
		self.anchorData = anchorData
	}
}

public struct CPYHealthStepSummary: Equatable, Sendable {
	public let dateIso: String
	public let stepCount: Int
	public let source: CPYStepSource

	public init(dateIso: String, stepCount: Int, source: CPYStepSource) {
		self.dateIso = dateIso
		self.stepCount = stepCount
		self.source = source
	}
}

public enum CPYHealthSyncWindow {
	public static let defaultLookbackDays = 7
	private static let secondsPerDay: TimeInterval = 86_400

	/// Computes the lower-bound date for a passive health workout fetch.
	/// Uses `anchorSince` when provided, otherwise falls back to a rolling 7-day lookback
	/// from `now`, always clamped to `>= onboardedAt` so Day 1 users are never flooded with
	/// pre-install history.
	public static func effectiveSinceDate(
		now: Date,
		onboardedAt: Date,
		anchorSince: Date? = nil,
		lookbackDays: Int = defaultLookbackDays
	) -> Date {
		let safeDays = max(0, lookbackDays)
		let candidate = anchorSince ?? now.addingTimeInterval(-TimeInterval(safeDays) * secondsPerDay)
		return max(candidate, onboardedAt)
	}
}

#if canImport(HealthKit)
import HealthKit

public enum CPYHealthWorkoutMapper {
	public static func modalityName(for activityType: HKWorkoutActivityType) -> String {
		switch activityType {
		case .traditionalStrengthTraining, .functionalStrengthTraining:
			return "WEIGHTLIFTING"
		case .crossTraining:
			return "CROSS_TRAINING"
		case .running:
			return "RUNNING"
		case .walking:
			return "WALKING"
		case .cycling:
			return "CYCLING"
		case .swimming:
			return "SWIMMING"
		case .yoga:
			return "YOGA"
		case .pilates:
			return "PILATES"
		case .mindAndBody, .flexibility:
			return "MOBILITY"
		default:
			return "OTHER"
		}
	}
}
#endif
