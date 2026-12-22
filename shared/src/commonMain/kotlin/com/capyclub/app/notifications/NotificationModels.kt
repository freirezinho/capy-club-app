package com.capyclub.app.notifications

enum class NotificationPermissionStatus {
	NOT_DETERMINED,
	GRANTED,
	DENIED,
}

enum class NotificationKind {
	DAILY_GENTLE_REMINDER,
	TRIAL_ENDING_REMINDER,
	REST_TIMER_COMPLETE,
}

data class NotificationRequest(
	val id: String,
	val kind: NotificationKind,
	val fireAtEpochMs: Long,
	val titleKey: String,
	val bodyKey: String,
)

data class NotificationPolicyConfig(
	val trialReminderLeadTimeMs: Long = DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS,
	val respectfulSilenceMinDays: Int = DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS,
	val respectfulSilenceMaxDays: Int = DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS,
	val dailyReminderWindowDays: Int = DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS,
) {
	init {
		require(trialReminderLeadTimeMs > 0L) {
			"trialReminderLeadTimeMs must be positive, was $trialReminderLeadTimeMs"
		}
		require(respectfulSilenceMinDays in 5..7 && respectfulSilenceMaxDays in 5..7) {
			"respectfulSilence bounds must be within 5..7 days"
		}
		require(respectfulSilenceMinDays <= respectfulSilenceMaxDays) {
			"respectfulSilenceMinDays ($respectfulSilenceMinDays) must be <= max ($respectfulSilenceMaxDays)"
		}
		require(dailyReminderWindowDays in respectfulSilenceMinDays..respectfulSilenceMaxDays) {
			"dailyReminderWindowDays ($dailyReminderWindowDays) must be in " +
				"$respectfulSilenceMinDays..$respectfulSilenceMaxDays"
		}
	}

	companion object {
		const val MS_PER_HOUR: Long = 60L * 60L * 1_000L
		const val MS_PER_DAY: Long = 24L * MS_PER_HOUR
		const val DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS: Long = 2L * MS_PER_DAY
		const val DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS: Int = 5
		const val DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS: Int = 7
	}
}

sealed interface NotificationScheduleResult {
	data class Scheduled(val request: NotificationRequest) : NotificationScheduleResult
	data object SkippedPermissionNotGranted : NotificationScheduleResult
	data object SkippedNotOptedIn : NotificationScheduleResult
	data object SkippedRespectfulSilence : NotificationScheduleResult
	data object SkippedInvalidScheduleTime : NotificationScheduleResult
}
