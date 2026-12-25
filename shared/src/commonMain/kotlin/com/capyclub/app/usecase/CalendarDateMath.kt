package com.capyclub.app.usecase

import com.capyclub.app.model.TimeConstants
import kotlin.native.ObjCName

/**
 * Seven-day local calendar week window aligned to a configured `weekStartDay`.
 *
 * @property weekKeyIso Deterministic week identifier (`YYYY-Www` for Monday start, `YYYY-Www-D<n>` otherwise).
 * @property startEpochDay Inclusive first local calendar day of the week as Unix epoch day.
 * @property endEpochDay Inclusive last local calendar day of the week as Unix epoch day.
 * @property startDateIso Inclusive first local calendar date in ISO-8601 format (`YYYY-MM-DD`).
 * @property endDateIso Inclusive last local calendar date in ISO-8601 format (`YYYY-MM-DD`).
 */
@ObjCName(name = "CPYCalendarWeekWindow", swiftName = "CPYCalendarWeekWindow", exact = true)
data class CalendarWeekWindow(
	val weekKeyIso: String,
	val startEpochDay: Long,
	val endEpochDay: Long,
	val startDateIso: String,
	val endDateIso: String,
) {
	/** First local calendar day of the following week as Unix epoch day. */
	val nextWeekStartEpochDay: Long
		get() = endEpochDay + 1L
}

/** Pure-Kotlin Gregorian date, midnight boundary, and week-window calculations. */
@ObjCName(name = "CPYCalendarDateMath", swiftName = "CPYCalendarDateMath", exact = true)
object CalendarDateMath {
	private const val ISO_DAYS_IN_WEEK: Long = 7L
	private const val ISO_MONDAY: Int = 1
	private const val ISO_SUNDAY: Int = 7

	/** Converts a Unix epoch millisecond timestamp and timezone offset into a local Unix epoch day. */
	fun epochMsToLocalEpochDay(epochMs: Long, tzOffsetMinutes: Int = 0): Long {
		val localMs = epochMs + tzOffsetMinutes.toLong() * TimeConstants.MILLIS_PER_MINUTE
		return floorDiv(localMs, TimeConstants.DAY_MS)
	}

	/** Converts a local Unix epoch day back to the UTC epoch millisecond timestamp of its local midnight. */
	fun localEpochDayStartEpochMs(epochDay: Long, tzOffsetMinutes: Int = 0): Long =
		epochDay * TimeConstants.DAY_MS - tzOffsetMinutes.toLong() * TimeConstants.MILLIS_PER_MINUTE

	/** Parses an ISO-8601 calendar date (`YYYY-MM-DD`) into a Unix epoch day. */
	fun parseIsoDateToEpochDay(dateIso: String): Long {
		val parts = dateIso.split('-')
		require(parts.size == 3) { "Invalid ISO date: $dateIso" }
		val year = parts[0].toInt()
		val month = parts[1].toInt()
		val day = parts[2].toInt()
		require(month in 1..12 && day in 1..31) { "Invalid calendar date: $dateIso" }
		return daysFromCivil(year, month, day)
	}

	/** Formats a Unix epoch day into an ISO-8601 calendar date (`YYYY-MM-DD`). */
	fun formatEpochDayToIsoDate(epochDay: Long): String {
		val (year, month, day) = civilFromDays(epochDay)
		val yearText = year.toString().padStart(4, '0')
		val monthText = month.toString().padStart(2, '0')
		val dayText = day.toString().padStart(2, '0')
		return "$yearText-$monthText-$dayText"
	}

	/** Returns the ISO-8601 day of week (`1` = Monday .. `7` = Sunday) for [epochDay]. */
	fun dayOfWeekIso(epochDay: Long): Int = (floorMod(epochDay + 3L, ISO_DAYS_IN_WEEK) + 1L).toInt()

	/**
	 * Computes the 7-day [CalendarWeekWindow] containing [epochDay] for the given [weekStartDay] (`1..7`).
	 */
	fun weekWindow(epochDay: Long, weekStartDay: Int = ISO_MONDAY): CalendarWeekWindow {
		val normalizedStart = weekStartDay.coerceIn(ISO_MONDAY, ISO_SUNDAY)
		val dayOfWeekIsoResolved = dayOfWeekIso(epochDay)
		val offset = (dayOfWeekIsoResolved - normalizedStart + 7) % 7
		val startEpochDay = epochDay - offset.toLong()
		val endEpochDay = startEpochDay + (ISO_DAYS_IN_WEEK - 1L)
		return CalendarWeekWindow(
			weekKeyIso = computeWeekKeyIso(startEpochDay, normalizedStart),
			startEpochDay = startEpochDay,
			endEpochDay = endEpochDay,
			startDateIso = formatEpochDayToIsoDate(startEpochDay),
			endDateIso = formatEpochDayToIsoDate(endEpochDay),
		)
	}

	/**
	 * Returns `true` when [window] contains at least one calendar day strictly before [todayEpochDay]
	 * and on or after [onboardedEpochDay] that is absent from [activeEpochDays].
	 */
	fun hasConfirmedRestDay(
		window: CalendarWeekWindow,
		todayEpochDay: Long,
		onboardedEpochDay: Long,
		activeEpochDays: Set<Long>,
	): Boolean {
		val firstCandidate = maxOf(window.startEpochDay, onboardedEpochDay)
		val lastConfirmed = minOf(window.endEpochDay, todayEpochDay - 1L)
		if (firstCandidate > lastConfirmed) return false
		var day = firstCandidate
		while (day <= lastConfirmed) {
			if (day !in activeEpochDays) return true
			day++
		}
		return false
	}

	/**
	 * Returns the local midnight timestamp at which an unconfirmed rest day in [window] will confirm offline
	 * prior to the next week boundary, or `null` when no such day exists.
	 */
	fun nextRestDayConfirmationEpochMs(
		window: CalendarWeekWindow,
		todayEpochDay: Long,
		onboardedEpochDay: Long,
		activeEpochDays: Set<Long>,
		tzOffsetMinutes: Int = 0,
	): Long? {
		val firstCandidate = maxOf(window.startEpochDay, onboardedEpochDay, todayEpochDay)
		val lastBeforeRollover = window.endEpochDay - 1L
		if (firstCandidate > lastBeforeRollover) return null
		var day = firstCandidate
		while (day <= lastBeforeRollover) {
			if (day !in activeEpochDays) {
				return localEpochDayStartEpochMs(day + 1L, tzOffsetMinutes)
			}
			day++
		}
		return null
	}

	private fun computeWeekKeyIso(startEpochDay: Long, weekStartDay: Int): String {
		val midWeekEpochDay = startEpochDay + 3L
		val (weekYear, _, _) = civilFromDays(midWeekEpochDay)
		val jan1EpochDay = daysFromCivil(weekYear, 1, 1)
		val weekNumber = ((midWeekEpochDay - jan1EpochDay) / ISO_DAYS_IN_WEEK + 1L).toInt()
		val yearText = weekYear.toString().padStart(4, '0')
		val weekText = weekNumber.toString().padStart(2, '0')
		val base = "$yearText-W$weekText"
		return if (weekStartDay == ISO_MONDAY) base else "$base-D$weekStartDay"
	}

	private fun daysFromCivil(year: Int, month: Int, day: Int): Long {
		val adjustedYear = if (month <= 2) year - 1 else year
		val era = (if (adjustedYear >= 0) adjustedYear else adjustedYear - 399) / 400
		val yearOfEra = (adjustedYear - era * 400).toLong()
		val dayOfYear = (153L * (month + if (month > 2) -3 else 9) + 2L) / 5L + day - 1L
		val dayOfEra = yearOfEra * 365L + yearOfEra / 4L - yearOfEra / 100L + dayOfYear
		return era * 146_097L + dayOfEra - 719_468L
	}

	private fun civilFromDays(epochDay: Long): Triple<Int, Int, Int> {
		val shifted = epochDay + 719_468L
		val era = (if (shifted >= 0L) shifted else shifted - 146_096L) / 146_097L
		val dayOfEra = shifted - era * 146_097L
		val yearOfEra = (dayOfEra - dayOfEra / 1_460L + dayOfEra / 36_524L - dayOfEra / 146_096L) / 365L
		val yearFromEra = yearOfEra + era * 400L
		val dayOfYear = dayOfEra - (365L * yearOfEra + yearOfEra / 4L - yearOfEra / 100L)
		val shiftedMonth = (5L * dayOfYear + 2L) / 153L
		val day = (dayOfYear - (153L * shiftedMonth + 2L) / 5L + 1L).toInt()
		val month = (shiftedMonth + if (shiftedMonth < 10L) 3L else -9L).toInt()
		val year = (yearFromEra + if (month <= 2) 1L else 0L).toInt()
		return Triple(year, month, day)
	}

	private fun floorDiv(dividend: Long, divisor: Long): Long {
		var quotient = dividend / divisor
		if ((dividend xor divisor) < 0L && quotient * divisor != dividend) {
			quotient--
		}
		return quotient
	}

	private fun floorMod(dividend: Long, divisor: Long): Long = dividend - floorDiv(dividend, divisor) * divisor
}
