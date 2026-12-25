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
	 * Uses [anchorSinceEpochMs] when available, otherwise `nowEpochMs - max(0, lookbackDays) * MILLIS_PER_DAY`,
	 * and clamps the result so workouts ending before [onboardedAtEpochMs] are never synced.
	 * Negative [lookbackDays] values are safely clamped to `0`.
	 */
	fun effectiveSinceEpochMs(
		nowEpochMs: Long,
		onboardedAtEpochMs: Long,
		anchorSinceEpochMs: Long? = null,
		lookbackDays: Long = DEFAULT_LOOKBACK_DAYS,
	): Long {
		val safeLookbackDays = lookbackDays.coerceAtLeast(0L)
		val candidate = anchorSinceEpochMs ?: (nowEpochMs - safeLookbackDays * MILLIS_PER_DAY)
		return maxOf(candidate, onboardedAtEpochMs)
	}
}
