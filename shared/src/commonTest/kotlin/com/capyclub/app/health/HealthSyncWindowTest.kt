package com.capyclub.app.health

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class HealthSyncWindowTest {
	private val dayMs = HealthSyncWindow.MILLIS_PER_DAY
	private val now = 1_700_000_000_000L

	@Test
	fun usesSevenDayLookbackWhenOnboardedLongAgo() {
		// Given
		val onboarded = now - 30 * dayMs

		// When
		val since = HealthSyncWindow.effectiveSinceEpochMs(nowEpochMs = now, onboardedAtEpochMs = onboarded)

		// Then
		assertEquals(now - 7 * dayMs, since)
	}

	@Test
	fun clampsSevenDayLookbackToOnboardedAtForNewUser() {
		// Given
		val onboarded = now - 2 * dayMs

		// When
		val since = HealthSyncWindow.effectiveSinceEpochMs(nowEpochMs = now, onboardedAtEpochMs = onboarded)

		// Then
		assertEquals(onboarded, since)
	}

	@Test
	fun prefersAnchorWhenAfterOnboardedAt() {
		// Given
		val onboarded = now - 30 * dayMs
		val anchor = now - 1 * dayMs

		// When
		val since =
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = onboarded,
				anchorSinceEpochMs = anchor,
			)

		// Then
		assertEquals(anchor, since)
	}

	@Test
	fun clampsOldAnchorToOnboardedAt() {
		// Given
		val onboarded = now - 2 * dayMs
		val anchor = now - 10 * dayMs

		// When
		val since =
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = onboarded,
				anchorSinceEpochMs = anchor,
			)

		// Then
		assertEquals(onboarded, since)
	}

	@Test
	fun supportsCustomLookbackDays() {
		// Given
		val onboarded = now - 30 * dayMs

		// When
		val since =
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = onboarded,
				lookbackDays = 3L,
			)

		// Then
		assertEquals(now - 3 * dayMs, since)
	}

	@Test
	fun rejectsNegativeLookbackDays() {
		// Given
		val onboarded = now - dayMs

		// When
		val result =
			runCatching {
				HealthSyncWindow.effectiveSinceEpochMs(
					nowEpochMs = now,
					onboardedAtEpochMs = onboarded,
					lookbackDays = -1L,
				)
			}

		// Then
		assertFailsWith<IllegalArgumentException> { result.getOrThrow() }
	}

	@Test
	fun exposesExpectedHealthAuthStates() {
		// Given
		val expected = listOf("NOT_DETERMINED", "PROMPT_COMPLETED", "DENIED", "UNAVAILABLE")

		// When
		val actual = HealthAuthState.entries.map { it.name }

		// Then
		assertEquals(expected, actual)
	}

	@Test
	fun workoutSampleDefaultsSourceNameToNull() {
		// Given
		val startedAt = now - 1_800_000L

		// When
		val sample =
			HealthWorkoutSample(
				externalUuid = "uuid-1",
				startedAtEpochMs = startedAt,
				endedAtEpochMs = now,
				durationSeconds = 1_800,
				rawActivityType = "RUNNING",
			)

		// Then
		assertNull(sample.sourceName)
	}

	@Test
	fun dataSourceReturnsAuthorizationStateWorkoutsAndDailySteps() {
		// Given
		val sample =
			HealthWorkoutSample(
				externalUuid = "uuid-1",
				startedAtEpochMs = now - 1_800_000L,
				endedAtEpochMs = now,
				durationSeconds = 1_800,
				rawActivityType = "RUNNING",
			)
		val steps = HealthStepSummary(dateIso = "2026-12-22", stepCount = 4_200, source = StepSource.HEALTH_KIT)
		val fakeSource =
			object : HealthDataSource {
				override fun authorizationState(): HealthAuthState = HealthAuthState.PROMPT_COMPLETED
				override fun readWorkouts(sinceEpochMs: Long): List<HealthWorkoutSample> = listOf(sample)
				override fun readDailySteps(dateIso: String): HealthStepSummary = steps
			}

		// When
		val authState = fakeSource.authorizationState()
		val workouts = fakeSource.readWorkouts(now - dayMs)
		val dailySteps = fakeSource.readDailySteps("2026-12-22")

		// Then
		assertEquals(HealthAuthState.PROMPT_COMPLETED, authState)
		assertEquals(listOf(sample), workouts)
		assertEquals(steps, dailySteps)
	}
}
