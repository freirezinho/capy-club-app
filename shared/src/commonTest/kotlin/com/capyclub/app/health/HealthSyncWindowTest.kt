package com.capyclub.app.health

import com.capyclub.app.model.WorkoutModality
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class HealthSyncWindowTest {
	private val dayMs = HealthSyncWindow.MILLIS_PER_DAY
	private val now = 1_700_000_000_000L

	@Test
	fun usesSevenDayLookbackWhenOnboardedLongAgo() {
		val onboarded = now - 30 * dayMs

		val since = HealthSyncWindow.effectiveSinceEpochMs(nowEpochMs = now, onboardedAtEpochMs = onboarded)

		assertEquals(now - 7 * dayMs, since)
	}

	@Test
	fun clampsSevenDayLookbackToOnboardedAtForNewUser() {
		val onboarded = now - 2 * dayMs

		val since = HealthSyncWindow.effectiveSinceEpochMs(nowEpochMs = now, onboardedAtEpochMs = onboarded)

		assertEquals(onboarded, since)
	}

	@Test
	fun prefersAnchorWhenAfterOnboardedAt() {
		val onboarded = now - 30 * dayMs
		val anchor = now - 1 * dayMs

		val since =
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = onboarded,
				anchorSinceEpochMs = anchor,
			)

		assertEquals(anchor, since)
	}

	@Test
	fun clampsOldAnchorToOnboardedAt() {
		val onboarded = now - 2 * dayMs
		val anchor = now - 10 * dayMs

		val since =
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = onboarded,
				anchorSinceEpochMs = anchor,
			)

		assertEquals(onboarded, since)
	}

	@Test
	fun supportsCustomLookbackDays() {
		val onboarded = now - 30 * dayMs

		val since =
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = onboarded,
				lookbackDays = 3L,
			)

		assertEquals(now - 3 * dayMs, since)
	}

	@Test
	fun rejectsNegativeLookbackDays() {
		val onboarded = now - dayMs

		val result =
			runCatching {
				HealthSyncWindow.effectiveSinceEpochMs(
					nowEpochMs = now,
					onboardedAtEpochMs = onboarded,
					lookbackDays = -1L,
				)
			}

		assertFailsWith<IllegalArgumentException> { result.getOrThrow() }
	}

	@Test
	fun exposesExpectedHealthAuthStates() {
		val expected = listOf("NOT_DETERMINED", "PROMPT_COMPLETED", "DENIED", "UNAVAILABLE")

		val actual = HealthAuthState.entries.map { it.name }

		assertEquals(expected, actual)
	}

	@Test
	fun workoutSampleDefaultsSourceNameToNull() {
		val startedAt = now - 1_800_000L

		val sample =
			HealthWorkoutSample(
				externalUuid = "uuid-1",
				startedAtEpochMs = startedAt,
				endedAtEpochMs = now,
				durationSeconds = 1_800,
				modality = WorkoutModality.RUNNING,
			)

		assertNull(sample.sourceName)
	}

	@Test
	fun dataSourceReturnsAuthorizationStateWorkoutsAndDailySteps() {
		val sample =
			HealthWorkoutSample(
				externalUuid = "uuid-1",
				startedAtEpochMs = now - 1_800_000L,
				endedAtEpochMs = now,
				durationSeconds = 1_800,
				modality = WorkoutModality.RUNNING,
			)
		val steps = HealthStepSummary(dateIso = "2026-12-22", stepCount = 4_200, source = StepSource.HEALTH_KIT)
		val fakeSource =
			object : HealthDataSource {
				override fun authorizationState(): HealthAuthState = HealthAuthState.PROMPT_COMPLETED
				override fun readWorkouts(sinceEpochMs: Long): List<HealthWorkoutSample> = listOf(sample)
				override fun readDailySteps(dateIso: String): HealthStepSummary = steps
			}

		val authState = fakeSource.authorizationState()
		val workouts = fakeSource.readWorkouts(now - dayMs)
		val dailySteps = fakeSource.readDailySteps("2026-12-22")

		assertEquals(HealthAuthState.PROMPT_COMPLETED, authState)
		assertEquals(listOf(sample), workouts)
		assertEquals(steps, dailySteps)
	}
}
