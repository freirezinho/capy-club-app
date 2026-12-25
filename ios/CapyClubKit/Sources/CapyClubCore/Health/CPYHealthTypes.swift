import CapyClubShared
import Foundation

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

public extension CPYHealthSyncWindow {
	/// Default rolling lookback window in whole days.
	static let defaultLookbackDays: Int = Int(shared.DEFAULT_LOOKBACK_DAYS)
}

#if canImport(HealthKit)
import HealthKit

/// Maps `HKWorkoutActivityType` values to normalized KMP ``CPYWorkoutModality`` values.
public enum CPYHealthWorkoutMapper {
	/// Returns the canonical ``CPYWorkoutModality`` for a HealthKit activity type, defaulting to `.other`.
	public static func modality(for activityType: HKWorkoutActivityType) -> CPYWorkoutModality {
		switch activityType {
		case .traditionalStrengthTraining, .functionalStrengthTraining:
			return .weightlifting
		case .crossTraining:
			return .crossTraining
		case .running:
			return .running
		case .walking:
			return .walking
		case .cycling:
			return .cycling
		case .swimming:
			return .swimming
		case .yoga:
			return .yoga
		case .pilates:
			return .pilates
		case .mindAndBody, .flexibility:
			return .mobility
		default:
			return .other
		}
	}

	/// Returns the canonical uppercase modality name for a HealthKit activity type, defaulting to `"OTHER"`.
	public static func modalityName(for activityType: HKWorkoutActivityType) -> String {
		modality(for: activityType).name
	}
}
#endif
