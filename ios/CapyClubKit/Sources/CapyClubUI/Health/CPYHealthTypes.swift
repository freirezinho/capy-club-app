import Foundation

/// Honest HealthKit authorization state.
/// HealthKit hides whether read access was granted or denied; `.promptCompleted` must never be
/// displayed as "Sync Active!" until real samples are observed.
public enum CPYHealthAuthState: String, Equatable, Sendable {
	/// Authorization prompt has not been presented yet, or status could not be determined.
	case notDetermined
	/// Authorization prompt completed; read access remains opaque until real samples are observed.
	case promptCompleted
	/// Access was explicitly denied or the authorization request failed.
	case denied
	/// HealthKit data is unavailable on this device.
	case unavailable
}

/// Origin of a daily step count reading on iOS.
public enum CPYStepSource: String, Equatable, Sendable {
	/// Sourced from Apple HealthKit.
	case healthKit
	/// Sourced from `CMPedometer` when HealthKit yields no steps or fails.
	case pedometerFallback
	/// No step source was available or the date string could not be parsed.
	case unavailable
}

/// Normalized workout sample read from HealthKit.
public struct CPYHealthWorkoutSample: Equatable, Sendable {
	/// Stable HealthKit sample UUID string used for deduplication.
	public let externalUUID: String
	/// Workout start timestamp.
	public let startedAt: Date
	/// Workout end timestamp.
	public let endedAt: Date
	/// Non-negative workout duration in whole seconds.
	public let durationSeconds: Int
	/// Normalized modality identifier (e.g., `RUNNING`, `WEIGHTLIFTING`, `OTHER`).
	public let rawActivityType: String
	/// Optional display name of the app or device that recorded the workout.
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

/// Result of an anchored HealthKit workout query.
public struct CPYHealthWorkoutBatch: Equatable, Sendable {
	/// Workouts returned by the query.
	public let samples: [CPYHealthWorkoutSample]
	/// Serialized `HKQueryAnchor` data to resume incremental syncing, or `nil` if unavailable.
	public let anchorData: Data?

	public init(samples: [CPYHealthWorkoutSample], anchorData: Data?) {
		self.samples = samples
		self.anchorData = anchorData
	}
}

/// Aggregated step count for a single calendar day.
public struct CPYHealthStepSummary: Equatable, Sendable {
	/// Local calendar date formatted as `yyyy-MM-dd`.
	public let dateIso: String
	/// Non-negative total steps recorded for the day.
	public let stepCount: Int
	/// Provenance of `stepCount`.
	public let source: CPYStepSource

	public init(dateIso: String, stepCount: Int, source: CPYStepSource) {
		self.dateIso = dateIso
		self.stepCount = stepCount
		self.source = source
	}
}

/// Computes the lower-bound date for workout sync queries, clamped to onboarding time.
public enum CPYHealthSyncWindow {
	/// Default rolling lookback window when no sync anchor is present, in days.
	public static let defaultLookbackDays = 7
	private static let secondsPerDay: TimeInterval = 86_400

	/// Returns the effective lower-bound date, using `anchorSince` when provided or
	/// `now - max(0, lookbackDays) days`, and never earlier than `onboardedAt`.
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

/// Maps `HKWorkoutActivityType` values to normalized modality identifiers.
public enum CPYHealthWorkoutMapper {
	/// Returns the canonical uppercase modality name for a HealthKit activity type, defaulting to `"OTHER"`.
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
