package com.capyclub.app.health

object HealthSyncWindow {
	const val DEFAULT_LOOKBACK_DAYS: Long = 7L
	const val MILLIS_PER_DAY: Long = 86_400_000L
	const val DEFAULT_LOOKBACK_MS: Long = DEFAULT_LOOKBACK_DAYS * MILLIS_PER_DAY

	/**
	 * Computes the lower-bound epoch timestamp (ms) for a passive health workout fetch.
	 * Uses [anchorSinceEpochMs] when available, otherwise falls back to a rolling 7-day lookback
	 * from [nowEpochMs], always clamped to `>= onboardedAtEpochMs` so Day 1 users are never
	 * flooded with pre-install history.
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
