package com.capyclub.app.notifications

import kotlin.native.ObjCName

/**
 * Pure scheduling rules for trial-ending reminders and respectful-silence daily reminders.
 *
 * @property config Timing and inactivity-window bounds used when evaluating requests.
 */
@ObjCName(name = "CPYNotificationSchedulingPolicy", swiftName = "CPYNotificationSchedulingPolicy", exact = true)
class NotificationSchedulingPolicy(val config: NotificationPolicyConfig = NotificationPolicyConfig()) {
	fun isRespectfulSilenceActive(consecutiveInactiveDays: Int): Boolean =
		consecutiveInactiveDays >= config.dailyReminderWindowDays

	fun evaluateTrialEndingReminder(
		optedIn: Boolean,
		permissionStatus: NotificationPermissionStatus,
		trialEndsAtEpochMs: Long,
		nowEpochMs: Long,
	): NotificationScheduleResult {
		if (!optedIn) return NotificationScheduleResult.SkippedNotOptedIn
		if (permissionStatus != NotificationPermissionStatus.GRANTED) {
			return NotificationScheduleResult.SkippedPermissionNotGranted
		}
		val fireAtEpochMs = trialEndsAtEpochMs - config.trialReminderLeadTimeMs
		if (fireAtEpochMs <= nowEpochMs) {
			return NotificationScheduleResult.SkippedInvalidScheduleTime
		}
		return NotificationScheduleResult.Scheduled(
			NotificationRequest(
				id = TRIAL_REMINDER_ID,
				kind = NotificationKind.TRIAL_ENDING_REMINDER,
				fireAtEpochMs = fireAtEpochMs,
				titleKey = TRIAL_REMINDER_TITLE_KEY,
				bodyKey = TRIAL_REMINDER_BODY_KEY,
			),
		)
	}

	fun planDailyReminders(
		permissionStatus: NotificationPermissionStatus,
		consecutiveInactiveDays: Int,
		nextReminderEpochMs: Long,
		nowEpochMs: Long,
	): List<NotificationRequest> {
		if (permissionStatus != NotificationPermissionStatus.GRANTED) return emptyList()
		val inactiveDays = consecutiveInactiveDays.coerceAtLeast(0)
		if (isRespectfulSilenceActive(inactiveDays)) return emptyList()

		val remainingDays = config.dailyReminderWindowDays - inactiveDays
		return (0 until remainingDays).mapNotNull { offset ->
			val fireAt = nextReminderEpochMs + offset * NotificationPolicyConfig.MS_PER_DAY
			if (fireAt <= nowEpochMs) {
				null
			} else {
				val dayNumber = inactiveDays + offset + 1
				NotificationRequest(
					id = "$DAILY_REMINDER_ID_PREFIX$dayNumber",
					kind = NotificationKind.DAILY_GENTLE_REMINDER,
					fireAtEpochMs = fireAt,
					titleKey = DAILY_REMINDER_TITLE_KEY,
					bodyKey = DAILY_REMINDER_BODY_KEY,
				)
			}
		}
	}

	fun syncDailyReminders(
		scheduler: NotificationScheduler,
		consecutiveInactiveDays: Int,
		nextReminderEpochMs: Long,
		nowEpochMs: Long,
	): List<NotificationScheduleResult> {
		scheduler.cancelByKind(NotificationKind.DAILY_GENTLE_REMINDER)
		val status = scheduler.permissionStatus()
		if (status != NotificationPermissionStatus.GRANTED) {
			return listOf(NotificationScheduleResult.SkippedPermissionNotGranted)
		}
		val inactiveDays = consecutiveInactiveDays.coerceAtLeast(0)
		if (isRespectfulSilenceActive(inactiveDays)) {
			return listOf(NotificationScheduleResult.SkippedRespectfulSilence)
		}
		val requests = planDailyReminders(status, inactiveDays, nextReminderEpochMs, nowEpochMs)
		if (requests.isEmpty()) {
			return listOf(NotificationScheduleResult.SkippedInvalidScheduleTime)
		}
		return scheduler.scheduleAll(requests)
	}

	companion object {
		const val TRIAL_REMINDER_ID = "capyclub.trial_ending_reminder"
		const val DAILY_REMINDER_ID_PREFIX = "capyclub.daily_reminder."
		const val DAILY_REMINDER_TITLE_KEY = "notification.daily.title"
		const val DAILY_REMINDER_BODY_KEY = "notification.daily.body"
		const val TRIAL_REMINDER_TITLE_KEY = "notification.trial.title"
		const val TRIAL_REMINDER_BODY_KEY = "notification.trial.body"
	}
}
