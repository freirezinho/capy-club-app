package com.capyclub.app.notifications

import com.capyclub.app.notifications.NotificationPolicyConfig.Companion.MS_PER_DAY
import com.capyclub.app.notifications.NotificationPolicyConfig.Companion.MS_PER_HOUR
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue

class NotificationSchedulerTest {
	private val baseNowMs = 1_700_000_000_000L
	private val defaultPolicy = NotificationSchedulingPolicy()

	private class FakeNotificationScheduler(
		var status: NotificationPermissionStatus = NotificationPermissionStatus.GRANTED,
	) : NotificationScheduler {
		val scheduled = mutableListOf<NotificationRequest>()

		override fun permissionStatus(): NotificationPermissionStatus = status

		override fun schedule(request: NotificationRequest): NotificationScheduleResult {
			if (status != NotificationPermissionStatus.GRANTED) {
				return NotificationScheduleResult.SkippedPermissionNotGranted
			}
			scheduled.removeAll { it.id == request.id }
			scheduled.add(request)
			return NotificationScheduleResult.Scheduled(request)
		}

		override fun cancel(id: String) {
			scheduled.removeAll { it.id == id }
		}

		override fun cancelByKind(kind: NotificationKind) {
			scheduled.removeAll { it.kind == kind }
		}

		override fun cancelAll() {
			scheduled.clear()
		}
	}

	@Test
	fun configRejectsWindowBelowFiveDays() {
		val invalidWindowDays = 4

		assertFailsWith<IllegalArgumentException> {
			NotificationPolicyConfig(dailyReminderWindowDays = invalidWindowDays)
		}
	}

	@Test
	fun configRejectsWindowAboveSevenDays() {
		val invalidWindowDays = 8

		assertFailsWith<IllegalArgumentException> {
			NotificationPolicyConfig(dailyReminderWindowDays = invalidWindowDays)
		}
	}

	@Test
	fun configRejectsNonPositiveTrialReminderLeadTime() {
		val invalidLeadTimeMs = 0L

		assertFailsWith<IllegalArgumentException> {
			NotificationPolicyConfig(trialReminderLeadTimeMs = invalidLeadTimeMs)
		}
	}

	@Test
	fun clampedConfigClampsOutOfRangeWindowAndBounds() {
		val low = NotificationPolicyConfig.clamped(dailyReminderWindowDays = 2)
		val high = NotificationPolicyConfig.clamped(dailyReminderWindowDays = 14)
		val inverted =
			NotificationPolicyConfig.clamped(
				respectfulSilenceMinDays = 7,
				respectfulSilenceMaxDays = 5,
				dailyReminderWindowDays = 6,
			)

		assertEquals(5, low.dailyReminderWindowDays)
		assertEquals(7, high.dailyReminderWindowDays)
		assertEquals(7, inverted.respectfulSilenceMinDays)
		assertEquals(7, inverted.respectfulSilenceMaxDays)
		assertEquals(7, inverted.dailyReminderWindowDays)
	}

	@Test
	fun clampedConfigFallsBackToDefaultForNonPositiveLeadTime() {
		val zeroLead = NotificationPolicyConfig.clamped(trialReminderLeadTimeMs = 0L)
		val negativeLead = NotificationPolicyConfig.clamped(trialReminderLeadTimeMs = -1_000L)

		assertEquals(
			NotificationPolicyConfig.DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS,
			zeroLead.trialReminderLeadTimeMs,
		)
		assertEquals(
			NotificationPolicyConfig.DEFAULT_TRIAL_REMINDER_LEAD_TIME_MS,
			negativeLead.trialReminderLeadTimeMs,
		)
	}

	@Test
	fun trialReminderSkipsWhenNotOptedIn() {
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = false,
				permissionStatus = NotificationPermissionStatus.GRANTED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		assertEquals(NotificationScheduleResult.SkippedNotOptedIn, result)
	}

	@Test
	fun trialReminderSkipsWhenPermissionDenied() {
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.DENIED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		assertEquals(NotificationScheduleResult.SkippedPermissionNotGranted, result)
	}

	@Test
	fun trialReminderSkipsWhenPermissionNotDetermined() {
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.NOT_DETERMINED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		assertEquals(NotificationScheduleResult.SkippedPermissionNotGranted, result)
	}

	@Test
	fun trialReminderSkipsWhenLeadTimeAlreadyPassed() {
		val soonTrialEnd = baseNowMs + MS_PER_DAY

		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.GRANTED,
				trialEndsAtEpochMs = soonTrialEnd,
				nowEpochMs = baseNowMs,
			)

		assertEquals(NotificationScheduleResult.SkippedInvalidScheduleTime, result)
	}

	@Test
	fun trialReminderSchedulesTwoDaysBeforeTrialEnds() {
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.GRANTED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		val scheduled = assertIs<NotificationScheduleResult.Scheduled>(result)
		assertEquals(NotificationSchedulingPolicy.TRIAL_REMINDER_ID, scheduled.request.id)
		assertEquals(NotificationKind.TRIAL_ENDING_REMINDER, scheduled.request.kind)
		assertEquals(baseNowMs + 5L * MS_PER_DAY, scheduled.request.fireAtEpochMs)
		assertEquals(NotificationSchedulingPolicy.TRIAL_REMINDER_TITLE_KEY, scheduled.request.titleKey)
		assertEquals(NotificationSchedulingPolicy.TRIAL_REMINDER_BODY_KEY, scheduled.request.bodyKey)
	}

	@Test
	fun respectfulSilencePausesAfterDefaultFiveDayWindow() {
		val policy = defaultPolicy

		val inactiveStates = listOf(0, 4, 5, 6, 14).map { policy.isRespectfulSilenceActive(it) }

		assertEquals(listOf(false, false, true, true, true), inactiveStates)
	}

	@Test
	fun respectfulSilencePausesAfterConfiguredSevenDayWindow() {
		val sevenDayPolicy = NotificationSchedulingPolicy(NotificationPolicyConfig(dailyReminderWindowDays = 7))

		val daySixActive = sevenDayPolicy.isRespectfulSilenceActive(6)
		val daySevenActive = sevenDayPolicy.isRespectfulSilenceActive(7)

		assertFalse(daySixActive)
		assertTrue(daySevenActive)
	}

	@Test
	fun planDailyRemindersSchedulesFullDefaultWindow() {
		val nextReminder = baseNowMs + 2L * MS_PER_HOUR

		val requests =
			defaultPolicy.planDailyReminders(
				permissionStatus = NotificationPermissionStatus.GRANTED,
				consecutiveInactiveDays = 0,
				nextReminderEpochMs = nextReminder,
				nowEpochMs = baseNowMs,
			)

		assertEquals(5, requests.size)
		assertEquals(
			listOf(
				"capyclub.daily_reminder.1",
				"capyclub.daily_reminder.2",
				"capyclub.daily_reminder.3",
				"capyclub.daily_reminder.4",
				"capyclub.daily_reminder.5",
			),
			requests.map { it.id },
		)
		assertEquals(nextReminder + 4L * MS_PER_DAY, requests.last().fireAtEpochMs)
	}

	@Test
	fun planDailyRemindersRespectsRemainingWindowAndSkipsPastTimes() {
		val pastReminder = baseNowMs - MS_PER_HOUR

		val partial =
			defaultPolicy.planDailyReminders(
				permissionStatus = NotificationPermissionStatus.GRANTED,
				consecutiveInactiveDays = 3,
				nextReminderEpochMs = pastReminder,
				nowEpochMs = baseNowMs,
			)

		assertEquals(listOf("capyclub.daily_reminder.5"), partial.map { it.id })
	}

	@Test
	fun syncDailyRemindersSchedulesWindowAlongsideTrialReminder() {
		val scheduler = FakeNotificationScheduler()
		val trialRequest =
			NotificationRequest(
				id = NotificationSchedulingPolicy.TRIAL_REMINDER_ID,
				kind = NotificationKind.TRIAL_ENDING_REMINDER,
				fireAtEpochMs = baseNowMs + 5L * MS_PER_DAY,
				titleKey = NotificationSchedulingPolicy.TRIAL_REMINDER_TITLE_KEY,
				bodyKey = NotificationSchedulingPolicy.TRIAL_REMINDER_BODY_KEY,
			)
		scheduler.schedule(trialRequest)

		val initialResults =
			defaultPolicy.syncDailyReminders(
				scheduler = scheduler,
				consecutiveInactiveDays = 0,
				nextReminderEpochMs = baseNowMs + 12L * MS_PER_HOUR,
				nowEpochMs = baseNowMs,
			)

		assertEquals(5, initialResults.size)
		assertEquals(6, scheduler.scheduled.size)
	}

	@Test
	fun syncDailyRemindersPausesOnSilenceWithoutCancelingTrialReminder() {
		val scheduler = FakeNotificationScheduler()
		val trialRequest =
			NotificationRequest(
				id = NotificationSchedulingPolicy.TRIAL_REMINDER_ID,
				kind = NotificationKind.TRIAL_ENDING_REMINDER,
				fireAtEpochMs = baseNowMs + 5L * MS_PER_DAY,
				titleKey = NotificationSchedulingPolicy.TRIAL_REMINDER_TITLE_KEY,
				bodyKey = NotificationSchedulingPolicy.TRIAL_REMINDER_BODY_KEY,
			)
		scheduler.schedule(trialRequest)
		defaultPolicy.syncDailyReminders(
			scheduler = scheduler,
			consecutiveInactiveDays = 0,
			nextReminderEpochMs = baseNowMs + 12L * MS_PER_HOUR,
			nowEpochMs = baseNowMs,
		)

		val pausedResults =
			defaultPolicy.syncDailyReminders(
				scheduler = scheduler,
				consecutiveInactiveDays = 5,
				nextReminderEpochMs = baseNowMs + 12L * MS_PER_HOUR,
				nowEpochMs = baseNowMs,
			)

		assertEquals(listOf(NotificationScheduleResult.SkippedRespectfulSilence), pausedResults)
		assertEquals(listOf(trialRequest), scheduler.scheduled)
	}

	@Test
	fun noOpSchedulerDefaultsToNotDeterminedAndSkips() {
		val scheduler = NoOpNotificationScheduler()
		val request =
			NotificationRequest(
				id = "test",
				kind = NotificationKind.DAILY_GENTLE_REMINDER,
				fireAtEpochMs = baseNowMs + MS_PER_DAY,
				titleKey = "t",
				bodyKey = "b",
			)

		val status = scheduler.permissionStatus()
		val result = scheduler.schedule(request)
		scheduler.cancel("test")
		scheduler.cancelByKind(NotificationKind.DAILY_GENTLE_REMINDER)
		scheduler.cancelAll()

		assertEquals(NotificationPermissionStatus.NOT_DETERMINED, status)
		assertEquals(NotificationScheduleResult.SkippedPermissionNotGranted, result)
	}
}
