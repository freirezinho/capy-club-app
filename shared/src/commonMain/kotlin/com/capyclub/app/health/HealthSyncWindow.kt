package com.capyclub.app.health

object HealthSyncWindow {
	const val DEFAULT_LOOKBACK_DAYS: Long = 7L
	const val MILLIS_PER_DAY: Long = 86_400_000L
	const val DEFAULT_LOOKBACK_MS: Long = DEFAULT_LOOKBACK_DAYS * MILLIS_PER_DAY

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
