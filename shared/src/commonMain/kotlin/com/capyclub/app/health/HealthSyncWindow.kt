package com.capyclub.app.health

import com.capyclub.app.model.TimeConstants
import kotlin.native.ObjCName

/** Computes the lower-bound timestamp for workout sync queries, clamped to onboarding time. */
@ObjCName(name = "CPYHealthSyncWindow", swiftName = "CPYHealthSyncWindow", exact = true)
object HealthSyncWindow {
	/** Default rolling lookback window when no sync anchor is present, in days. */
	const val DEFAULT_LOOKBACK_DAYS: Long = 7L

	/** Number of milliseconds in one 24-hour day. */
	const val MILLIS_PER_DAY: Long = TimeConstants.DAY_MS

	/** Default rolling lookback window expressed in milliseconds. */
	const val DEFAULT_LOOKBACK_MS: Long = DEFAULT_LOOKBACK_DAYS * MILLIS_PER_DAY

	/**
	 * Returns the effective lower-bound sync timestamp in Unix epoch milliseconds.
	 *
	 * Uses [anchorSinceEpochMs] when available, otherwise `nowEpochMs - lookbackDays * MILLIS_PER_DAY`,
	 * and clamps the result so workouts ending before [onboardedAtEpochMs] are never synced.
	 *
	 * @throws IllegalArgumentException if [lookbackDays] is negative.
	 */
	fun effectiveSinceEpochMs(
		nowEpochMs: Long,
		onboardedAtEpochMs: Long,
		anchorSinceEpochMs: Long? = null,
		lookbackDays: Long = DEFAULT_LOOKBACK_DAYS,
	): Long {
		require(lookbackDays >= 0L) { "lookbackDays must be non-negative" }
		val candidate = anchorSinceEpochMs ?: (nowEpochMs - lookbackDays * MILLIS_PER_DAY)
		return maxOf(candidate, onboardedAtEpochMs)
	}
}
