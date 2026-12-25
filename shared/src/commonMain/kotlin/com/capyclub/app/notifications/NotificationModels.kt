package com.capyclub.app.notifications

import com.capyclub.app.model.TimeConstants
import kotlin.native.ObjCName

/** Current notification permission state reported by the platform. */
@ObjCName(name = "CPYNotificationPermissionStatus", swiftName = "CPYNotificationPermissionStatus", exact = true)
enum class NotificationPermissionStatus {
	NOT_DETERMINED,
	GRANTED,
	DENIED,
}

/** Category of local notification scheduled by the app. */
@ObjCName(name = "CPYNotificationKind", swiftName = "CPYNotificationKind", exact = true)
enum class NotificationKind {
	DAILY_GENTLE_REMINDER,
	TRIAL_ENDING_REMINDER,
	REST_TIMER_COMPLETE,
}

/**
 * Platform-agnostic descriptor for a single local notification to schedule.
 *
 * @property id Stable identifier used to deduplicate or cancel the notification.
 * @property kind Semantic category for grouping and bulk cancellation.
 * @property fireAtEpochMs Scheduled delivery timestamp in UTC epoch milliseconds.
 * @property titleKey Localization key for the notification title.
 * @property bodyKey Localization key for the notification body text.
 */
@ObjCName(name = "CPYNotificationRequest", swiftName = "CPYNotificationRequest", exact = true)
data class NotificationRequest(
	val id: String,
	val kind: NotificationKind,
	val fireAtEpochMs: Long,
	val titleKey: String,
	val bodyKey: String,
)

/**
 * Configuration bounds governing trial reminders and respectful-silence behavior.
 *
 * @property trialReminderLeadTimeMs Milliseconds before trial expiration to fire the reminder; must be positive.
 * @property respectfulSilenceMinDays Minimum consecutive inactive days allowed for the silence threshold (5..7).
 * @property respectfulSilenceMaxDays Maximum consecutive inactive days allowed for the silence threshold (5..7, >= min).
 * @property dailyReminderWindowDays Consecutive inactive days before daily reminders stop; must fall within min..max.
 */
@ObjCName(name = "CPYNotificationPolicyConfig", swiftName = "CPYNotificationPolicyConfig", exact = true)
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
		const val MS_PER_HOUR: Long = TimeConstants.MILLIS_PER_HOUR
		const val MS_PER_DAY: Long = TimeConstants.DAY_MS
		const val DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS: Long = 2L * MS_PER_DAY
		const val DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS: Int = 5
		const val DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS: Int = 7

		/**
		 * Returns a valid [NotificationPolicyConfig] by safely clamping out-of-range inputs
		 * without throwing, ensuring identical non-crashing behavior across Android and iOS.
		 */
		fun clamped(
			trialReminderLeadTimeMs: Long = DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS,
			respectfulSilenceMinDays: Int = DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS,
			respectfulSilenceMaxDays: Int = DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS,
			dailyReminderWindowDays: Int = DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS,
		): NotificationPolicyConfig {
			val safeMin = respectfulSilenceMinDays.coerceIn(
				DEFAULT_RESPECTFUL_SILENCE_MIN_DAYS,
				DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS,
			)
			val safeMax = respectfulSilenceMaxDays.coerceIn(
				safeMin,
				DEFAULT_RESPECTFUL_SILENCE_MAX_DAYS,
			)
			val safeWindow = dailyReminderWindowDays.coerceIn(safeMin, safeMax)
			val safeLeadTime =
				if (trialReminderLeadTimeMs <= 0L) {
					DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS
				} else {
					trialReminderLeadTimeMs
				}
			return NotificationPolicyConfig(
				trialReminderLeadTimeMs = safeLeadTime,
				respectfulSilenceMinDays = safeMin,
				respectfulSilenceMaxDays = safeMax,
				dailyReminderWindowDays = safeWindow,
			)
		}
	}
}

/** Outcome of evaluating or submitting a notification schedule request. */
@ObjCName(name = "CPYNotificationScheduleResult", swiftName = "CPYNotificationScheduleResult", exact = true)
sealed interface NotificationScheduleResult {
	/**
	 * The notification request was accepted and scheduled.
	 *
	 * @property request The scheduled notification request.
	 */
	data class Scheduled(val request: NotificationRequest) : NotificationScheduleResult
	data object SkippedPermissionNotGranted : NotificationScheduleResult
	data object SkippedNotOptedIn : NotificationScheduleResult
	data object SkippedRespectfulSilence : NotificationScheduleResult
	data object SkippedInvalidScheduleTime : NotificationScheduleResult
}
