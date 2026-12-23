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
		// Given
		val invalidWindowDays = 4

		// When / Then
		assertFailsWith<IllegalArgumentException> {
			NotificationPolicyConfig(dailyReminderWindowDays = invalidWindowDays)
		}
	}

	@Test
	fun configRejectsWindowAboveSevenDays() {
		// Given
		val invalidWindowDays = 8

		// When / Then
		assertFailsWith<IllegalArgumentException> {
			NotificationPolicyConfig(dailyReminderWindowDays = invalidWindowDays)
		}
	}

	@Test
	fun configRejectsNonPositiveTrialReminderLeadTime() {
		// Given
		val invalidLeadTimeMs = 0L

		// When / Then
		assertFailsWith<IllegalArgumentException> {
			NotificationPolicyConfig(trialReminderLeadTimeMs = invalidLeadTimeMs)
		}
	}

	@Test
	fun trialReminderSkipsWhenNotOptedIn() {
		// Given
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		// When
		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = false,
				permissionStatus = NotificationPermissionStatus.GRANTED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(NotificationScheduleResult.SkippedNotOptedIn, result)
	}

	@Test
	fun trialReminderSkipsWhenPermissionDenied() {
		// Given
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		// When
		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.DENIED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(NotificationScheduleResult.SkippedPermissionNotGranted, result)
	}

	@Test
	fun trialReminderSkipsWhenPermissionNotDetermined() {
		// Given
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		// When
		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.NOT_DETERMINED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(NotificationScheduleResult.SkippedPermissionNotGranted, result)
	}

	@Test
	fun trialReminderSkipsWhenLeadTimeAlreadyPassed() {
		// Given
		val soonTrialEnd = baseNowMs + MS_PER_DAY

		// When
		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.GRANTED,
				trialEndsAtEpochMs = soonTrialEnd,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(NotificationScheduleResult.SkippedInvalidScheduleTime, result)
	}

	@Test
	fun trialReminderSchedulesTwoDaysBeforeTrialEnds() {
		// Given
		val trialEnd = baseNowMs + 7L * MS_PER_DAY

		// When
		val result =
			defaultPolicy.evaluateTrialEndingReminder(
				optedIn = true,
				permissionStatus = NotificationPermissionStatus.GRANTED,
				trialEndsAtEpochMs = trialEnd,
				nowEpochMs = baseNowMs,
			)

		// Then
		val scheduled = assertIs<NotificationScheduleResult.Scheduled>(result)
		assertEquals(NotificationSchedulingPolicy.TRIAL_REMINDER_ID, scheduled.request.id)
		assertEquals(NotificationKind.TRIAL_ENDING_REMINDER, scheduled.request.kind)
		assertEquals(baseNowMs + 5L * MS_PER_DAY, scheduled.request.fireAtEpochMs)
		assertEquals(NotificationSchedulingPolicy.TRIAL_REMINDER_TITLE_KEY, scheduled.request.titleKey)
		assertEquals(NotificationSchedulingPolicy.TRIAL_REMINDER_BODY_KEY, scheduled.request.bodyKey)
	}

	@Test
	fun respectfulSilencePausesAfterDefaultFiveDayWindow() {
		// Given
		val policy = defaultPolicy

		// When
		val inactiveStates = listOf(0, 4, 5, 6, 14).map { policy.isRespectfulSilenceActive(it) }

		// Then
		assertEquals(listOf(false, false, true, true, true), inactiveStates)
	}

	@Test
	fun respectfulSilencePausesAfterConfiguredSevenDayWindow() {
		// Given
		val sevenDayPolicy = NotificationSchedulingPolicy(NotificationPolicyConfig(dailyReminderWindowDays = 7))

		// When
		val daySixActive = sevenDayPolicy.isRespectfulSilenceActive(6)
		val daySevenActive = sevenDayPolicy.isRespectfulSilenceActive(7)

		// Then
		assertFalse(daySixActive)
		assertTrue(daySevenActive)
	}

	@Test
	fun planDailyRemindersSchedulesFullDefaultWindow() {
		// Given
		val nextReminder = baseNowMs + 2L * MS_PER_HOUR

		// When
		val requests =
			defaultPolicy.planDailyReminders(
				permissionStatus = NotificationPermissionStatus.GRANTED,
				consecutiveInactiveDays = 0,
				nextReminderEpochMs = nextReminder,
				nowEpochMs = baseNowMs,
			)

		// Then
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
		// Given
		val pastReminder = baseNowMs - MS_PER_HOUR

		// When
		val partial =
			defaultPolicy.planDailyReminders(
				permissionStatus = NotificationPermissionStatus.GRANTED,
				consecutiveInactiveDays = 3,
				nextReminderEpochMs = pastReminder,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(listOf("capyclub.daily_reminder.5"), partial.map { it.id })
	}

	@Test
	fun syncDailyRemindersSchedulesWindowAlongsideTrialReminder() {
		// Given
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

		// When
		val initialResults =
			defaultPolicy.syncDailyReminders(
				scheduler = scheduler,
				consecutiveInactiveDays = 0,
				nextReminderEpochMs = baseNowMs + 12L * MS_PER_HOUR,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(5, initialResults.size)
		assertEquals(6, scheduler.scheduled.size)
	}

	@Test
	fun syncDailyRemindersPausesOnSilenceWithoutCancelingTrialReminder() {
		// Given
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

		// When
		val pausedResults =
			defaultPolicy.syncDailyReminders(
				scheduler = scheduler,
				consecutiveInactiveDays = 5,
				nextReminderEpochMs = baseNowMs + 12L * MS_PER_HOUR,
				nowEpochMs = baseNowMs,
			)

		// Then
		assertEquals(listOf(NotificationScheduleResult.SkippedRespectfulSilence), pausedResults)
		assertEquals(listOf(trialRequest), scheduler.scheduled)
	}

	@Test
	fun noOpSchedulerDefaultsToNotDeterminedAndSkips() {
		// Given
		val scheduler = NoOpNotificationScheduler()
		val request =
			NotificationRequest(
				id = "test",
				kind = NotificationKind.DAILY_GENTLE_REMINDER,
				fireAtEpochMs = baseNowMs + MS_PER_DAY,
				titleKey = "t",
				bodyKey = "b",
			)

		// When
		val status = scheduler.permissionStatus()
		val result = scheduler.schedule(request)
		scheduler.cancel("test")
		scheduler.cancelByKind(NotificationKind.DAILY_GENTLE_REMINDER)
		scheduler.cancelAll()

		// Then
		assertEquals(NotificationPermissionStatus.NOT_DETERMINED, status)
		assertEquals(NotificationScheduleResult.SkippedPermissionNotGranted, result)
	}
}
