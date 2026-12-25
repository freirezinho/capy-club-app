package com.capyclub.app.usecase

import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.model.TimeConstants
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class CalendarDateMathAndBusTest {
	@Test
	fun isoDateRoundTripsAcrossLeapYearsAndEpochBoundaries() {
		val dates = listOf("1970-01-01", "2024-02-29", "2025-12-29", "2026-01-01", "2026-12-22", "2026-12-31")

		val roundTripped = dates.map { CalendarDateMath.formatEpochDayToIsoDate(CalendarDateMath.parseIsoDateToEpochDay(it)) }

		assertEquals(dates, roundTripped)
	}

	@Test
	fun dayOfWeekIsoMatchesKnownCalendarDates() {
		val dates = listOf("1970-01-01", "2026-12-21", "2026-12-22", "2026-12-27")

		val daysOfWeek = dates.map { CalendarDateMath.dayOfWeekIso(CalendarDateMath.parseIsoDateToEpochDay(it)) }

		assertEquals(listOf(4, 1, 2, 7), daysOfWeek)
	}

	@Test
	fun mondayWeekWindowComputesIsoWeekKeyAndBounds() {
		val tuesday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-22")

		val window = CalendarDateMath.weekWindow(tuesday, weekStartDay = 1)

		assertEquals("2026-W52", window.weekKeyIso)
		assertEquals("2026-12-21", window.startDateIso)
		assertEquals("2026-12-27", window.endDateIso)
		assertEquals(CalendarDateMath.parseIsoDateToEpochDay("2026-12-28"), window.nextWeekStartEpochDay)
	}

	@Test
	fun sundayWeekWindowUsesDistinctWeekKeySuffix() {
		val tuesday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-22")

		val window = CalendarDateMath.weekWindow(tuesday, weekStartDay = 7)
		val nextWindow = CalendarDateMath.weekWindow(window.nextWeekStartEpochDay, weekStartDay = 7)

		assertEquals("2026-W51-D7", window.weekKeyIso)
		assertEquals("2026-12-20", window.startDateIso)
		assertEquals("2026-12-26", window.endDateIso)
		assertEquals("2026-W52-D7", nextWindow.weekKeyIso)
		assertEquals("2026-12-27", nextWindow.startDateIso)
	}

	@Test
	fun localEpochDayAndMidnightHonorTimezoneOffset() {
		val utcMidnight = CalendarDateMath.localEpochDayStartEpochMs(CalendarDateMath.parseIsoDateToEpochDay("2026-12-22"), 0)
		val oneHourBeforeUtcMidnight = utcMidnight - TimeConstants.MILLIS_PER_HOUR

		val localDayUtc = CalendarDateMath.epochMsToLocalEpochDay(oneHourBeforeUtcMidnight, tzOffsetMinutes = 0)
		val localDayPlus2 = CalendarDateMath.epochMsToLocalEpochDay(oneHourBeforeUtcMidnight, tzOffsetMinutes = 120)

		assertEquals("2026-12-21", CalendarDateMath.formatEpochDayToIsoDate(localDayUtc))
		assertEquals("2026-12-22", CalendarDateMath.formatEpochDayToIsoDate(localDayPlus2))
	}

	@Test
	fun confirmedRestDayIgnoresDaysBeforeOnboarding() {
		val monday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-21")
		val wednesday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-23")
		val thursday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-24")
		val window = CalendarDateMath.weekWindow(thursday, weekStartDay = 1)

		val confirmed =
			CalendarDateMath.hasConfirmedRestDay(
				window = window,
				todayEpochDay = thursday,
				onboardedEpochDay = wednesday,
				activeEpochDays = setOf(wednesday),
			)
		val confirmedAfterRest =
			CalendarDateMath.hasConfirmedRestDay(
				window = window,
				todayEpochDay = thursday + 1L,
				onboardedEpochDay = wednesday,
				activeEpochDays = setOf(wednesday),
			)

		assertFalse(confirmed)
		assertTrue(confirmedAfterRest)
		assertEquals(monday, window.startEpochDay)
	}

	@Test
	fun nextRestDayConfirmationReturnsMidnightForTodayWhenIdleBeforeWeekEnd() {
		val monday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-21")
		val tuesday = monday + 1L
		val wednesday = monday + 2L
		val thursday = monday + 3L
		val window = CalendarDateMath.weekWindow(thursday, weekStartDay = 1)

		val readyAt =
			CalendarDateMath.nextRestDayConfirmationEpochMs(
				window = window,
				todayEpochDay = thursday,
				onboardedEpochDay = monday,
				activeEpochDays = setOf(monday, tuesday, wednesday),
				tzOffsetMinutes = 0,
			)

		assertEquals(CalendarDateMath.localEpochDayStartEpochMs(thursday + 1L, 0), readyAt)
	}

	@Test
	fun nextRestDayConfirmationReturnsNullOnLastDayOfWeek() {
		val sunday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-27")
		val monday = CalendarDateMath.parseIsoDateToEpochDay("2026-12-21")
		val window = CalendarDateMath.weekWindow(sunday, weekStartDay = 1)

		val readyAt =
			CalendarDateMath.nextRestDayConfirmationEpochMs(
				window = window,
				todayEpochDay = sunday,
				onboardedEpochDay = monday,
				activeEpochDays = setOf(monday, monday + 1L, monday + 2L),
			)

		assertNull(readyAt)
	}

	@Test
	fun domainChangeBusDeliversToActiveSubscribersAndHonorsCancellation() {
		val bus = DomainChangeBus()
		val firstLog = mutableListOf<DomainChangeEvent>()
		val secondLog = mutableListOf<DomainChangeEvent>()
		val sub1 = bus.subscribe { firstLog.add(it) }
		bus.subscribe { secondLog.add(it) }

		bus.publish(DomainChangeEvent.ProfileUpdated)
		sub1.cancel()
		sub1.cancel()
		bus.publish(DomainChangeEvent.WorkoutCompleted("s1", "2", 30))

		assertEquals(listOf<DomainChangeEvent>(DomainChangeEvent.ProfileUpdated), firstLog)
		assertEquals(
			listOf(
				DomainChangeEvent.ProfileUpdated,
				DomainChangeEvent.WorkoutCompleted("s1", "2", 30),
			),
			secondLog,
		)
	}

	@Test
	fun domainChangeBusSupportsSelfUnsubscribeDuringNotification() {
		val bus = DomainChangeBus()
		val received = mutableListOf<DomainChangeEvent>()
		var handle: com.capyclub.app.events.Cancellable? = null
		handle =
			bus.subscribe { event ->
				received.add(event)
				handle?.cancel()
			}

		bus.publish(DomainChangeEvent.ProfileUpdated)
		bus.publish(DomainChangeEvent.ProfileUpdated)

		assertEquals(1, received.size)
	}
}
