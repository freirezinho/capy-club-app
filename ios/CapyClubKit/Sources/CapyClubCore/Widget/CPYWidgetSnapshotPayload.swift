import CapyClubShared
import Foundation

/// Wire-serializable companion mood state mirrored from KMP's `CPYMoodState`.
public enum CPYWidgetMoodState: String, Codable, Sendable, Equatable {
	/// Companion has an active 2-hour post-workout glow.
	case activeGlow = "ACTIVE_GLOW"
	/// Companion is in its default resting mood.
	case normal = "NORMAL"
	/// Companion is chilling after a short pause (days 4 through 13).
	case chilling = "CHILLING"
	/// Companion is cozy in the onsen after a longer pause (day 14+).
	case cozy = "COZY"

	/// Creates a wire mood state from a KMP `CPYMoodState` value.
	public init(kmp: CPYMoodState) {
		switch kmp {
		case .activeGlow:
			self = .activeGlow
		case .chilling:
			self = .chilling
		case .cozy:
			self = .cozy
		default:
			self = .normal
		}
	}

	/// Converts this wire mood state back into KMP's `CPYMoodState`.
	public var kmp: CPYMoodState {
		switch self {
		case .activeGlow:
			return .activeGlow
		case .normal:
			return .normal
		case .chilling:
			return .chilling
		case .cozy:
			return .cozy
		}
	}
}

/// Wire-serializable subscription tier mirrored from KMP's `CPYSubscriptionTier`.
public enum CPYWidgetSubscriptionTier: String, Codable, Sendable, Equatable {
	/// Standard free tier.
	case free = "FREE"
	/// Active Pro subscription tier.
	case pro = "PRO"

	/// Creates a wire tier from a KMP `CPYSubscriptionTier` value.
	public init(kmp: CPYSubscriptionTier) {
		switch kmp {
		case .free:
			self = .free
		case .pro:
			self = .pro
		@unknown default:
			fatalError("Unhandled CPYSubscriptionTier value: \(kmp)")
		}
	}

	/// Converts this wire tier back into KMP's `CPYSubscriptionTier`.
	public var kmp: CPYSubscriptionTier {
		switch self {
		case .free:
			return .free
		case .pro:
			return .pro
		}
	}
}

/// Wire-serializable placement transform mirrored from KMP's `CPYStageAnchor`.
public struct CPYStageAnchorPayload: Codable, Sendable, Equatable {
	/// Identifier of the evolution stage this anchor applies to.
	public let stageId: String
	/// Horizontal offset relative to the stage origin.
	public let offsetX: Double
	/// Vertical offset relative to the stage origin.
	public let offsetY: Double
	/// Uniform scale multiplier applied to the asset.
	public let scale: Double
	/// Clockwise rotation angle in degrees.
	public let rotationDeg: Double
	/// Draw order relative to the character and other cosmetics.
	public let zIndex: Int

	/// Creates a stage anchor payload.
	public init(
		stageId: String,
		offsetX: Double,
		offsetY: Double,
		scale: Double = 1.0,
		rotationDeg: Double = 0.0,
		zIndex: Int = 1
	) {
		self.stageId = stageId
		self.offsetX = offsetX
		self.offsetY = offsetY
		self.scale = scale
		self.rotationDeg = rotationDeg
		self.zIndex = zIndex
	}

	/// Creates a stage anchor payload from a KMP `CPYStageAnchor`.
	public init(kmp: CPYStageAnchor) {
		self.init(
			stageId: kmp.stageId,
			offsetX: kmp.offsetX,
			offsetY: kmp.offsetY,
			scale: kmp.scale,
			rotationDeg: kmp.rotationDeg,
			zIndex: Int(kmp.zIndex)
		)
	}

	/// Converts this payload back into a KMP `CPYStageAnchor`.
	public var kmp: CPYStageAnchor {
		CPYStageAnchor(
			stageId: stageId,
			offsetX: offsetX,
			offsetY: offsetY,
			scale: scale,
			rotationDeg: rotationDeg,
			zIndex: Int32(zIndex)
		)
	}
}

/// Wire-serializable asset storage location mirrored from KMP's `CPYCosmeticAssetSource`.
public enum CPYCosmeticAssetSourcePayload: Codable, Sendable, Equatable {
	/// Asset packaged inside the app bundle.
	case bundled(resourceName: String)
	/// Asset downloaded and cached inside the shared App Group container.
	case cachedAppGroup(relativePath: String)

	private enum CodingKeys: String, CodingKey {
		case kind
		case value
	}

	private enum Kind: String, Codable {
		case bundled
		case cachedAppGroup
	}

	/// Creates an asset source payload from a KMP `CPYCosmeticAssetSource`.
	public init?(kmp: CPYCosmeticAssetSource) {
		if let bundled = kmp as? CPYCosmeticAssetSourceBundled {
			self = .bundled(resourceName: bundled.resourceName)
		} else if let cached = kmp as? CPYCosmeticAssetSourceCachedAppGroup {
			self = .cachedAppGroup(relativePath: cached.relativePath)
		} else {
			return nil
		}
	}

	/// Converts this source payload back into a KMP `CPYCosmeticAssetSource`.
	public var kmp: CPYCosmeticAssetSource {
		switch self {
		case .bundled(let resourceName):
			return CPYCosmeticAssetSourceBundled(resourceName: resourceName)
		case .cachedAppGroup(let relativePath):
			return CPYCosmeticAssetSourceCachedAppGroup(relativePath: relativePath)
		}
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		let kind = try container.decode(Kind.self, forKey: .kind)
		let value = try container.decode(String.self, forKey: .value)
		switch kind {
		case .bundled:
			self = .bundled(resourceName: value)
		case .cachedAppGroup:
			self = .cachedAppGroup(relativePath: value)
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		switch self {
		case .bundled(let resourceName):
			try container.encode(Kind.bundled, forKey: .kind)
			try container.encode(resourceName, forKey: .value)
		case .cachedAppGroup(let relativePath):
			try container.encode(Kind.cachedAppGroup, forKey: .kind)
			try container.encode(relativePath, forKey: .value)
		}
	}
}

/// Wire-serializable cosmetic asset reference mirrored from KMP's `CPYCosmeticAssetRef`.
public struct CPYCosmeticAssetPayload: Codable, Sendable, Equatable {
	/// Unique identifier of the cosmetic item.
	public let itemId: String
	/// Storage location where the visual asset is loaded from.
	public let source: CPYCosmeticAssetSourcePayload
	/// Placement overrides keyed by evolution stage identifier.
	public let anchorsByStageId: [String: CPYStageAnchorPayload]

	/// Creates a cosmetic asset payload.
	public init(
		itemId: String,
		source: CPYCosmeticAssetSourcePayload,
		anchorsByStageId: [String: CPYStageAnchorPayload] = [:]
	) {
		self.itemId = itemId
		self.source = source
		self.anchorsByStageId = anchorsByStageId
	}

	/// Creates a cosmetic asset payload from a KMP `CPYCosmeticAssetRef`.
	public init?(kmp: CPYCosmeticAssetRef) {
		guard let source = CPYCosmeticAssetSourcePayload(kmp: kmp.source) else {
			return nil
		}
		self.init(
			itemId: kmp.itemId,
			source: source,
			anchorsByStageId: kmp.anchorsByStageId.mapValues(CPYStageAnchorPayload.init(kmp:))
		)
	}

	/// Converts this payload back into a KMP `CPYCosmeticAssetRef`.
	public var kmp: CPYCosmeticAssetRef {
		CPYCosmeticAssetRef(
			itemId: itemId,
			source: source.kmp,
			anchorsByStageId: anchorsByStageId.mapValues(\.kmp)
		)
	}
}

/// Wire-serializable widget snapshot persisted in the App Group container for WidgetKit.
public struct CPYWidgetSnapshotPayload: Codable, Sendable, Equatable {
	/// Whether the user has completed initial onboarding.
	public let isOnboarded: Bool
	/// Display name of the user's companion.
	public let mascotName: String
	/// Identifier of the currently unlocked evolution stage.
	public let stageId: String
	/// Companion mood state at snapshot generation time.
	public let moodState: CPYWidgetMoodState
	/// Distinct active calendar days logged in the current week.
	public let weeklyCompleted: Int
	/// Configured weekly workout goal (`1...7`).
	public let weeklyGoal: Int
	/// Whether the weekly rested rhythm bonus is currently earned or ready.
	public let restedBonusReady: Bool
	/// Future Unix epoch millisecond timestamp when a rest day confirms offline, or `nil`.
	public let restedBonusReadyAtEpochMs: Int64?
	/// Active subscription tier governing widget copy and entitlement display.
	public let tier: CPYWidgetSubscriptionTier
	/// Resolved asset for the equipped head cosmetic slot.
	public let equippedHeadAsset: CPYCosmeticAssetPayload?
	/// Resolved asset for the equipped scene cosmetic slot.
	public let equippedSceneAsset: CPYCosmeticAssetPayload?
	/// Resolved asset for the equipped widget frame slot.
	public let equippedWidgetFrameAsset: CPYCosmeticAssetPayload?
	/// Unix epoch millisecond timestamp when the 2-hour post-workout glow expires, or `nil`.
	public let glowExpiresAtEpochMs: Int64?
	/// Unix epoch millisecond timestamp when mood transitions to `chilling`, or `0` when absent.
	public let day4TransitionEpochMs: Int64
	/// Unix epoch millisecond timestamp when mood transitions to `cozy`, or `0` when absent.
	public let day14TransitionEpochMs: Int64
	/// Unix epoch millisecond timestamp of the next local calendar midnight.
	public let nextMidnightEpochMs: Int64
	/// Unix epoch millisecond timestamp of the next local week rollover boundary.
	public let nextWeekStartEpochMs: Int64

	/// Creates a widget snapshot payload.
	public init(
		isOnboarded: Bool,
		mascotName: String,
		stageId: String,
		moodState: CPYWidgetMoodState,
		weeklyCompleted: Int,
		weeklyGoal: Int,
		restedBonusReady: Bool,
		restedBonusReadyAtEpochMs: Int64? = nil,
		tier: CPYWidgetSubscriptionTier = .free,
		equippedHeadAsset: CPYCosmeticAssetPayload? = nil,
		equippedSceneAsset: CPYCosmeticAssetPayload? = nil,
		equippedWidgetFrameAsset: CPYCosmeticAssetPayload? = nil,
		glowExpiresAtEpochMs: Int64? = nil,
		day4TransitionEpochMs: Int64 = 0,
		day14TransitionEpochMs: Int64 = 0,
		nextMidnightEpochMs: Int64 = 0,
		nextWeekStartEpochMs: Int64 = 0
	) {
		self.isOnboarded = isOnboarded
		self.mascotName = mascotName
		self.stageId = stageId
		self.moodState = moodState
		self.weeklyCompleted = weeklyCompleted
		self.weeklyGoal = weeklyGoal
		self.restedBonusReady = restedBonusReady
		self.restedBonusReadyAtEpochMs = restedBonusReadyAtEpochMs
		self.tier = tier
		self.equippedHeadAsset = equippedHeadAsset
		self.equippedSceneAsset = equippedSceneAsset
		self.equippedWidgetFrameAsset = equippedWidgetFrameAsset
		self.glowExpiresAtEpochMs = glowExpiresAtEpochMs
		self.day4TransitionEpochMs = day4TransitionEpochMs
		self.day14TransitionEpochMs = day14TransitionEpochMs
		self.nextMidnightEpochMs = nextMidnightEpochMs
		self.nextWeekStartEpochMs = nextWeekStartEpochMs
	}

	/// Creates a wire payload from a KMP `CPYWidgetSnapshot`.
	public init(kmp: CPYWidgetSnapshot) {
		self.init(
			isOnboarded: kmp.isOnboarded,
			mascotName: kmp.mascotName,
			stageId: kmp.stageId,
			moodState: CPYWidgetMoodState(kmp: kmp.moodState),
			weeklyCompleted: Int(kmp.weeklyCompleted),
			weeklyGoal: Int(kmp.weeklyGoal),
			restedBonusReady: kmp.restedBonusReady,
			restedBonusReadyAtEpochMs: kmp.restedBonusReadyAtEpochMs?.int64Value,
			tier: CPYWidgetSubscriptionTier(kmp: kmp.tier),
			equippedHeadAsset: kmp.equippedHeadAsset.flatMap(CPYCosmeticAssetPayload.init(kmp:)),
			equippedSceneAsset: kmp.equippedSceneAsset.flatMap(CPYCosmeticAssetPayload.init(kmp:)),
			equippedWidgetFrameAsset: kmp.equippedWidgetFrameAsset.flatMap(CPYCosmeticAssetPayload.init(kmp:)),
			glowExpiresAtEpochMs: kmp.glowExpiresAtEpochMs?.int64Value,
			day4TransitionEpochMs: kmp.day4TransitionEpochMs,
			day14TransitionEpochMs: kmp.day14TransitionEpochMs,
			nextMidnightEpochMs: kmp.nextMidnightEpochMs,
			nextWeekStartEpochMs: kmp.nextWeekStartEpochMs
		)
	}

	/// Converts this wire payload back into a KMP `CPYWidgetSnapshot`.
	public func toKMP() -> CPYWidgetSnapshot {
		CPYWidgetSnapshot(
			isOnboarded: isOnboarded,
			mascotName: mascotName,
			stageId: stageId,
			moodState: moodState.kmp,
			weeklyCompleted: Int32(weeklyCompleted),
			weeklyGoal: Int32(weeklyGoal),
			restedBonusReady: restedBonusReady,
			restedBonusReadyAtEpochMs: restedBonusReadyAtEpochMs.cpy.kotlinLong,
			tier: tier.kmp,
			equippedHeadAsset: equippedHeadAsset?.kmp,
			equippedSceneAsset: equippedSceneAsset?.kmp,
			equippedWidgetFrameAsset: equippedWidgetFrameAsset?.kmp,
			glowExpiresAtEpochMs: glowExpiresAtEpochMs.cpy.kotlinLong,
			day4TransitionEpochMs: day4TransitionEpochMs,
			day14TransitionEpochMs: day14TransitionEpochMs,
			nextMidnightEpochMs: nextMidnightEpochMs,
			nextWeekStartEpochMs: nextWeekStartEpochMs
		)
	}

	/// Returns a safe pre-onboarding fallback snapshot before any user profile exists.
	public static func preOnboarding(
		mascotName: String = "Capy",
		weeklyGoal: Int = 3,
		tier: CPYWidgetSubscriptionTier = .free,
		nextMidnightEpochMs: Int64 = 0,
		nextWeekStartEpochMs: Int64 = 0
	) -> CPYWidgetSnapshotPayload {
		CPYWidgetSnapshotPayload(
			isOnboarded: false,
			mascotName: mascotName,
			stageId: "1",
			moodState: .normal,
			weeklyCompleted: 0,
			weeklyGoal: min(max(weeklyGoal, 1), 7),
			restedBonusReady: false,
			tier: tier,
			nextMidnightEpochMs: nextMidnightEpochMs,
			nextWeekStartEpochMs: nextWeekStartEpochMs
		)
	}
}
