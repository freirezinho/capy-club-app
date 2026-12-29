import Foundation

/// A single timestamped snapshot entry produced by ``CPYWidgetTimelineBuilder`` for WidgetKit.
public struct CPYWidgetTimelineEntry: Sendable, Equatable {
	/// Scheduled display date for this timeline entry.
	public let date: Date
	/// Resolved widget snapshot payload valid starting at ``date``.
	public let snapshot: CPYWidgetSnapshotPayload

	/// Creates a timeline entry.
	public init(date: Date, snapshot: CPYWidgetSnapshotPayload) {
		self.date = date
		self.snapshot = snapshot
	}
}

/// Pure deterministic offline timeline builder that computes future WidgetKit state transitions.
public enum CPYWidgetTimelineBuilder {
	/// Builds ordered, deduplicated offline timeline entries starting at `now`.
	///
	/// Scheduled transitions cover 2-hour glow expiration, Rested Rhythm Bonus midnight confirmation,
	/// weekly rollover (resetting both `weeklyCompleted` and `restedBonusReady`), and day 4/14 pause moods.
	/// Equipped Pro cosmetics and subscription tier are never reverted offline by timer.
	public static func buildEntries(
		from snapshot: CPYWidgetSnapshotPayload,
		now: Date
	) -> [CPYWidgetTimelineEntry] {
		let nowEpochMs = now.cpy.epochMs
		let futureTimestamps = collectFutureTransitionTimestamps(from: snapshot, after: nowEpochMs)
		let timestamps = [nowEpochMs] + futureTimestamps

		return timestamps.map { timestampEpochMs in
			CPYWidgetTimelineEntry(
				date: Date.cpy.from(epochMs: timestampEpochMs),
				snapshot: evaluateSnapshot(snapshot, at: timestampEpochMs)
			)
		}
	}

	private static func collectFutureTransitionTimestamps(
		from snapshot: CPYWidgetSnapshotPayload,
		after nowEpochMs: Int64
	) -> [Int64] {
		var candidates: Set<Int64> = []
		if let glowExpiresAt = snapshot.glowExpiresAtEpochMs, glowExpiresAt > nowEpochMs {
			candidates.insert(glowExpiresAt)
		}
		if let restedReadyAt = snapshot.restedBonusReadyAtEpochMs, restedReadyAt > nowEpochMs {
			candidates.insert(restedReadyAt)
		}
		if snapshot.nextWeekStartEpochMs > 0, snapshot.nextWeekStartEpochMs > nowEpochMs {
			candidates.insert(snapshot.nextWeekStartEpochMs)
		}
		if snapshot.day4TransitionEpochMs > 0, snapshot.day4TransitionEpochMs > nowEpochMs {
			candidates.insert(snapshot.day4TransitionEpochMs)
		}
		if snapshot.day14TransitionEpochMs > 0, snapshot.day14TransitionEpochMs > nowEpochMs {
			candidates.insert(snapshot.day14TransitionEpochMs)
		}
		return candidates.sorted()
	}

	private static func evaluateSnapshot(
		_ snapshot: CPYWidgetSnapshotPayload,
		at timestampEpochMs: Int64
	) -> CPYWidgetSnapshotPayload {
		let crossedWeekBoundary = snapshot.nextWeekStartEpochMs > 0 && timestampEpochMs >= snapshot.nextWeekStartEpochMs
		let weeklyCompleted = crossedWeekBoundary ? 0 : snapshot.weeklyCompleted
		let restedBonusReady = evaluateRestedBonusReady(
			snapshot,
			at: timestampEpochMs,
			crossedWeekBoundary: crossedWeekBoundary
		)
		let restedBonusReadyAtEpochMs: Int64? =
			(crossedWeekBoundary || restedBonusReady) ? nil : snapshot.restedBonusReadyAtEpochMs
		let moodState = evaluateMoodState(snapshot, at: timestampEpochMs)
		let glowExpiresAtEpochMs: Int64? =
			snapshot.glowExpiresAtEpochMs.flatMap { timestampEpochMs < $0 ? $0 : nil }

		return CPYWidgetSnapshotPayload(
			isOnboarded: snapshot.isOnboarded,
			mascotName: snapshot.mascotName,
			stageId: snapshot.stageId,
			moodState: moodState,
			weeklyCompleted: weeklyCompleted,
			weeklyGoal: snapshot.weeklyGoal,
			restedBonusReady: restedBonusReady,
			restedBonusReadyAtEpochMs: restedBonusReadyAtEpochMs,
			tier: snapshot.tier,
			equippedHeadAsset: snapshot.equippedHeadAsset,
			equippedSceneAsset: snapshot.equippedSceneAsset,
			equippedWidgetFrameAsset: snapshot.equippedWidgetFrameAsset,
			glowExpiresAtEpochMs: glowExpiresAtEpochMs,
			day4TransitionEpochMs: snapshot.day4TransitionEpochMs,
			day14TransitionEpochMs: snapshot.day14TransitionEpochMs,
			nextMidnightEpochMs: snapshot.nextMidnightEpochMs,
			nextWeekStartEpochMs: snapshot.nextWeekStartEpochMs
		)
	}

	private static func evaluateRestedBonusReady(
		_ snapshot: CPYWidgetSnapshotPayload,
		at timestampEpochMs: Int64,
		crossedWeekBoundary: Bool
	) -> Bool {
		if crossedWeekBoundary {
			return false
		}
		if snapshot.restedBonusReady {
			return true
		}
		if let readyAt = snapshot.restedBonusReadyAtEpochMs, timestampEpochMs >= readyAt {
			return true
		}
		return false
	}

	private static func evaluateMoodState(
		_ snapshot: CPYWidgetSnapshotPayload,
		at timestampEpochMs: Int64
	) -> CPYWidgetMoodState {
		if snapshot.day14TransitionEpochMs > 0, timestampEpochMs >= snapshot.day14TransitionEpochMs {
			return .cozy
		}
		if snapshot.day4TransitionEpochMs > 0, timestampEpochMs >= snapshot.day4TransitionEpochMs {
			return .chilling
		}
		if let glowExpiresAt = snapshot.glowExpiresAtEpochMs {
			if timestampEpochMs < glowExpiresAt {
				return .activeGlow
			}
			return snapshot.moodState == .activeGlow ? .normal : snapshot.moodState
		}
		return snapshot.moodState
	}
}
