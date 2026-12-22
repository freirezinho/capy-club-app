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
		assertFailsWith<IllegalArgumentException> {
			HealthSyncWindow.effectiveSinceEpochMs(
				nowEpochMs = now,
				onboardedAtEpochMs = now - dayMs,
				lookbackDays = -1L,
			)
		}
	}

	@Test
	fun authStatesAndDataSourceContract() {
		assertEquals(
			listOf("NOT_DETERMINED", "PROMPT_COMPLETED", "DENIED", "UNAVAILABLE"),
			HealthAuthState.entries.map { it.name },
		)
		val sample =
			HealthWorkoutSample(
				externalUuid = "uuid-1",
				startedAtEpochMs = now - 1_800_000L,
				endedAtEpochMs = now,
				durationSeconds = 1_800,
				rawActivityType = "RUNNING",
			)
		assertNull(sample.sourceName)
		val steps = HealthStepSummary(dateIso = "2026-12-22", stepCount = 4_200, source = StepSource.HEALTH_KIT)
		val fakeSource =
			object : HealthDataSource {
				override fun authorizationState(): HealthAuthState = HealthAuthState.PROMPT_COMPLETED
				override fun readWorkouts(sinceEpochMs: Long): List<HealthWorkoutSample> = listOf(sample)
				override fun readDailySteps(dateIso: String): HealthStepSummary = steps
			}
		assertEquals(HealthAuthState.PROMPT_COMPLETED, fakeSource.authorizationState())
		assertEquals(listOf(sample), fakeSource.readWorkouts(now - dayMs))
		assertEquals(steps, fakeSource.readDailySteps("2026-12-22"))
	}
}
