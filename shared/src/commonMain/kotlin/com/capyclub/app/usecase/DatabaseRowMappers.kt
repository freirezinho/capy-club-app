package com.capyclub.app.usecase

import com.capyclub.app.ExistingSessionRecord
import com.capyclub.app.LedgerEntry
import com.capyclub.app.SessionSource
import com.capyclub.app.StampLedgerReason
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.Sessions
import com.capyclub.app.db.Stamp_ledger
import com.capyclub.app.db.User_profile
import com.capyclub.app.evolution.SessionSummary
import com.capyclub.app.evolution.UserProfileState
import com.capyclub.app.model.PathAffinity
import com.capyclub.app.model.WorkoutModality

internal const val DEFAULT_PROFILE_ID: String = "DEFAULT_PROFILE"
internal const val DEFAULT_MASCOT_NAME: String = "Capy"
internal const val DEFAULT_WEEKLY_GOAL: Int = 3
internal const val MIN_WEEKLY_GOAL: Int = 1
internal const val MAX_WEEKLY_GOAL: Int = 7
internal const val MIN_WEEK_START_DAY: Int = 1
internal const val MAX_WEEK_START_DAY: Int = 7

internal fun CapyClubDatabase.currentStampBalance(): Int =
	(stampLedgerQueries.selectBalance().executeAsOne().MAX ?: 0L).toInt()

internal fun Stamp_ledger.toDomainEntry(): LedgerEntry? {
	val parsedReason = StampLedgerReason.entries.firstOrNull { it.name == reason } ?: return null
	return LedgerEntry(
		id = id,
		delta = delta.toInt(),
		reason = parsedReason,
		referenceSessionId = reference_session_id,
		weekKeyIso = week_key_iso,
		createdAtEpochMs = created_at_epoch_ms,
	)
}

internal fun Sessions.toExistingSessionRecord(): ExistingSessionRecord {
	val parsedSource = SessionSource.entries.firstOrNull { it.name == source } ?: SessionSource.LIVE_WORKOUT
	return ExistingSessionRecord(
		id = id,
		source = parsedSource,
		startedAtEpochMs = started_at_epoch_ms,
		endedAtEpochMs = ended_at_epoch_ms,
		durationSeconds = duration_seconds,
		calendarDateIso = calendar_date_iso,
		externalHealthUuid = external_health_uuid,
		wasCappedOutlier = false,
	)
}

internal fun Sessions.toSessionSummary(): SessionSummary = SessionSummary(
	modality = modality?.let(WorkoutModality::fromWireName),
	isMinimumDay = is_minimum_day != 0L,
	endedAtEpochMs = ended_at_epoch_ms,
)

internal fun User_profile.toEvolutionProfileState(totalWorkouts: Int): UserProfileState {
	val parsedPath = active_path?.let { raw -> PathAffinity.entries.firstOrNull { it.name == raw } }
	return UserProfileState(
		unlockedStageNumber = unlocked_stage_number.toInt(),
		unlockedNodeId = unlocked_node_id,
		activePath = parsedPath,
		totalWorkouts = totalWorkouts,
		stage3BannerDeferred = stage3_banner_deferred != 0L,
		guard36PlusShown = guard_36_plus_shown != 0L,
		lastPathSwitchEpochMs = last_path_switch_epoch_ms,
		courtesySwitchExpiresEpochMs = courtesy_switch_expires_epoch_ms,
	)
}
