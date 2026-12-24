package com.capyclub.app

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

class WorkoutIngestionEngineTest {
	private val engine: WorkoutIngestionEngine = DefaultWorkoutIngestionEngine()
	private val baseEpochMs = 1_766_400_000_000L
	private val minuteMs = 60_000L
	private val today = "2026-12-22"

	@Test
	fun syncTrainingSessionRejectsUnderTwoMinutes() {
		val inputs = listOf(0L, 1L, 119L).map { activeWorkoutInput(durationSeconds = it) }

		val results = inputs.map { engine.ingestSyncTrainingSession(it, historicalSessions = emptyList()) }

		results.forEach { result ->
			assertEquals(
				IngestionResult.Rejected(RejectionReason.DURATION_UNDER_TWO_MINUTES),
				result,
			)
		}
	}

	@Test
	fun syncTrainingSessionAcceptsExactlyTwoMinutes() {
		val input = activeWorkoutInput(durationSeconds = 120L, activeSeconds = 100L, restSeconds = 20L)

		val result = engine.ingestSyncTrainingSession(input, historicalSessions = emptyList())

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertEquals(SessionSource.ACTIVE_WORKOUT, accepted.session.source)
		assertEquals(120L, accepted.session.durationSeconds)
		assertEquals(100L, accepted.session.activeSeconds)
		assertEquals(20L, accepted.session.restSeconds)
		assertEquals(OutlierCap.Uncapped, accepted.session.outlierCap)
	}

	@Test
	fun adaptiveCapDefaultsTo90MinutesWithFewerThanThreeUncappedSessions() {
		val history =
			listOf(
				existingSession("s1", SessionSource.ACTIVE_WORKOUT, 0L, 30L * 60L),
				existingSession("s2", SessionSource.ACTIVE_WORKOUT, 1L, 45L * 60L),
				existingSession("s3", SessionSource.ACTIVE_WORKOUT, 2L, 180L * 60L, wasCappedOutlier = true),
			)

		val capSeconds = engine.computeAdaptiveCapSeconds(history)

		assertEquals(90L * 60L, capSeconds)
	}

	@Test
	fun syncTrainingSessionCapsOutlierAtDefault90MinutesWhenHistoryHasFewerThanThreeUncappedSessions() {
		val history =
			listOf(
				existingSession("s1", SessionSource.ACTIVE_WORKOUT, 0L, 30L * 60L),
				existingSession("s2", SessionSource.ACTIVE_WORKOUT, 1L, 45L * 60L),
				existingSession("s3", SessionSource.ACTIVE_WORKOUT, 2L, 180L * 60L, wasCappedOutlier = true),
			)
		val input = activeWorkoutInput(durationSeconds = 120L * 60L, activeSeconds = 110L * 60L, restSeconds = 10L * 60L)

		val result = engine.ingestSyncTrainingSession(input, history)

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertEquals(OutlierCap.Capped(90L * 60L), accepted.session.outlierCap)
		assertEquals(90L * 60L, accepted.session.durationSeconds)
		assertEquals(baseEpochMs + 90L * minuteMs, accepted.session.endedAtEpochMs)
		assertEquals(90L * 60L, accepted.session.activeSeconds)
		assertEquals(0L, accepted.session.restSeconds)
	}

	@Test
	fun adaptiveCapDoublesMedianForOddUncappedHistory() {
		val oddHistory =
			listOf(40L, 50L, 60L).mapIndexed { i, mins ->
				existingSession("o$i", SessionSource.ACTIVE_WORKOUT, i * 100L, mins * 60L)
			}

		val capSeconds = engine.computeAdaptiveCapSeconds(oddHistory)

		assertEquals(100L * 60L, capSeconds)
	}

	@Test
	fun adaptiveCapDoublesMedianForEvenUncappedHistory() {
		val evenHistory =
			listOf(40L, 50L, 60L, 70L).mapIndexed { i, mins ->
				existingSession("e$i", SessionSource.ACTIVE_WORKOUT, i * 100L, mins * 60L)
			}

		val capSeconds = engine.computeAdaptiveCapSeconds(evenHistory)

		assertEquals(110L * 60L, capSeconds)
	}

	@Test
	fun adaptiveCapClampsLowerBoundTo60Minutes() {
		val lowHistory =
			listOf(10L, 15L, 20L).mapIndexed { i, mins ->
				existingSession("l$i", SessionSource.ACTIVE_WORKOUT, i * 100L, mins * 60L)
			}

		val capSeconds = engine.computeAdaptiveCapSeconds(lowHistory)

		assertEquals(60L * 60L, capSeconds)
	}

	@Test
	fun adaptiveCapClampsUpperBoundTo180MinutesExcludingOutliers() {
		val highWithOutliers =
			listOf(
				existingSession("h1", SessionSource.ACTIVE_WORKOUT, 0L, 100L * 60L),
				existingSession("h2", SessionSource.ACTIVE_WORKOUT, 1L, 110L * 60L),
				existingSession("h3", SessionSource.ACTIVE_WORKOUT, 2L, 120L * 60L),
				existingSession("h4", SessionSource.ACTIVE_WORKOUT, 3L, 500L * 60L, wasCappedOutlier = true),
			)

		val capSeconds = engine.computeAdaptiveCapSeconds(highWithOutliers)

		assertEquals(180L * 60L, capSeconds)
	}

	@Test
	fun adaptiveCapExcludesOutliersFromMedian() {
		val history =
			listOf(
				existingSession("u1", SessionSource.ACTIVE_WORKOUT, 0L, 35L * 60L),
				existingSession("u2", SessionSource.ACTIVE_WORKOUT, 1L, 40L * 60L),
				existingSession("u3", SessionSource.ACTIVE_WORKOUT, 2L, 45L * 60L),
				existingSession("c1", SessionSource.ACTIVE_WORKOUT, 3L, 180L * 60L, wasCappedOutlier = true),
				existingSession("c2", SessionSource.ACTIVE_WORKOUT, 4L, 180L * 60L, wasCappedOutlier = true),
			)

		val capSeconds = engine.computeAdaptiveCapSeconds(history)

		assertEquals(80L * 60L, capSeconds)
	}

	@Test
	fun retroactiveLogRejectsYesterday() {
		val yesterdayIso = "2026-12-21"

		val result = engine.ingestRetroactiveTrainingSession("WEIGHTLIFTING", yesterdayIso, today, baseEpochMs)

		assertEquals(IngestionResult.Rejected(RejectionReason.RETROACTIVE_OUTSIDE_TODAY), result)
	}

	@Test
	fun retroactiveLogRejectsTomorrow() {
		val tomorrowIso = "2026-12-23"

		val result = engine.ingestRetroactiveTrainingSession("WEIGHTLIFTING", tomorrowIso, today, baseEpochMs)

		assertEquals(IngestionResult.Rejected(RejectionReason.RETROACTIVE_OUTSIDE_TODAY), result)
	}

	@Test
	fun retroactiveLogAcceptsToday() {
		val modality = "WEIGHTLIFTING"

		val result = engine.ingestRetroactiveTrainingSession(modality, today, today, baseEpochMs)

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertEquals(SessionSource.RETROACTIVE_LOG, accepted.session.source)
		assertEquals(baseEpochMs, accepted.session.startedAtEpochMs)
		assertEquals(baseEpochMs, accepted.session.endedAtEpochMs)
		assertEquals(0L, accepted.session.durationSeconds)
		assertFalse(accepted.session.isMinimumDay)
	}

	@Test
	fun minimumDayClassifiesRetroactiveLogMobilityAsTrue() {
		val modality = "MOBILITY"

		val result = engine.ingestRetroactiveTrainingSession(modality, today, today, baseEpochMs)

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertTrue(accepted.session.isMinimumDay)
	}

	@Test
	fun minimumDayClassifiesRetroactiveLogWalkAsFalse() {
		val modality = "WALKING"

		val result = engine.ingestRetroactiveTrainingSession(modality, today, today, baseEpochMs)

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertFalse(accepted.session.isMinimumDay)
	}

	@Test
	fun minimumDayClassifiesActiveWorkoutWalkAt15MinutesAsTrue() {
		val input = activeWorkoutInput(modality = "WALKING", durationSeconds = 900L)

		val result = engine.ingestSyncTrainingSession(input, emptyList())

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertTrue(accepted.session.isMinimumDay)
	}

	@Test
	fun minimumDayClassifiesActiveWorkoutWalkOver15MinutesAsFalse() {
		val input = activeWorkoutInput(modality = "WALKING", durationSeconds = 901L)

		val result = engine.ingestSyncTrainingSession(input, emptyList())

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertFalse(accepted.session.isMinimumDay)
	}

	@Test
	fun minimumDayClassifiesActiveWorkoutMobilityAsTrue() {
		val input = activeWorkoutInput(modality = "MOBILITY", durationSeconds = 1_800L)

		val result = engine.ingestSyncTrainingSession(input, emptyList())

		val accepted = assertIs<IngestionResult.Accepted>(result)
		assertTrue(accepted.session.isMinimumDay)
	}

	@Test
	fun stepsDismissalKeyFormatsDateWithPrefix() {
		val dateIso = today

		val key = WorkoutIngestionEngine.stepsDismissalKey(dateIso)

		assertEquals("STEPS:2026-12-22", key)
	}

	@Test
	fun dailyStepsPrefersDismissedOverPendingSyncAndAlreadyLogged() {
		val key = WorkoutIngestionEngine.stepsDismissalKey(today)

		val outcome =
			engine.ingestDailySteps(
				stepsCount = 5_000,
				todayIso = today,
				hasPendingHealthSync = true,
				hasLoggedSessionToday = true,
				dismissedUuids = setOf(key),
			)

		assertEquals(StepsIngestionOutcome.Dismissed(key), outcome)
	}

	@Test
	fun dailyStepsSuppressesWhenHealthSyncPending() {
		val stepsCount = 5_000

		val outcome =
			engine.ingestDailySteps(
				stepsCount = stepsCount,
				todayIso = today,
				hasPendingHealthSync = true,
				hasLoggedSessionToday = false,
				dismissedUuids = emptySet(),
			)

		assertEquals(StepsIngestionOutcome.SuppressedByPendingHealthSync, outcome)
	}

	@Test
	fun dailyStepsSkipsWhenSessionAlreadyLoggedToday() {
		val stepsCount = 5_000

		val outcome =
			engine.ingestDailySteps(
				stepsCount = stepsCount,
				todayIso = today,
				hasPendingHealthSync = false,
				hasLoggedSessionToday = true,
				dismissedUuids = emptySet(),
			)

		assertEquals(StepsIngestionOutcome.AlreadyLoggedToday, outcome)
	}

	@Test
	fun dailyStepsReportsBelowThresholdAt2999() {
		val stepsCount = 2_999

		val outcome =
			engine.ingestDailySteps(
				stepsCount = stepsCount,
				todayIso = today,
				hasPendingHealthSync = false,
				hasLoggedSessionToday = false,
				dismissedUuids = emptySet(),
			)

		assertEquals(StepsIngestionOutcome.BelowThreshold(stepsCount = 2_999, threshold = 3_000), outcome)
	}

	@Test
	fun dailyStepsIsEligibleAt3000Threshold() {
		val key = WorkoutIngestionEngine.stepsDismissalKey(today)

		val outcome =
			engine.ingestDailySteps(
				stepsCount = 3_000,
				todayIso = today,
				hasPendingHealthSync = false,
				hasLoggedSessionToday = false,
				dismissedUuids = emptySet(),
			)

		assertEquals(StepsIngestionOutcome.Eligible(stepsCount = 3_000, dismissalKey = key), outcome)
	}

	@Test
	fun createStepsMinimumDaySessionSetsExpectedFields() {
		val dateIso = today

		val session = engine.createStepsMinimumDaySession(dateIso, baseEpochMs)

		assertEquals(SessionSource.STEPS_MIN_DAY, session.source)
		assertNull(session.modality)
		assertTrue(session.isMinimumDay)
		assertEquals(baseEpochMs, session.startedAtEpochMs)
		assertEquals(baseEpochMs, session.endedAtEpochMs)
	}

	@Test
	fun filterPendingExternalEnforcesDismissalImportedOnboardingAndAutoWalkRules() {
		val existing =
			listOf(
				existingSession(
					id = "s1",
					source = SessionSource.HEALTH_SYNC,
					startOffsetMinutes = 10L,
					durationSeconds = 30L * 60L,
					externalHealthUuid = "imported-uuid",
				),
			)
		val samples =
			listOf(
				external("dismissed-uuid", "RUNNING", 120L, 30L * 60L),
				external("imported-uuid", "RUNNING", 200L, 30L * 60L),
				external("before-onboarding", "RUNNING", -60L, 30L * 60L),
				external("auto-walk-short", "WALKING", 300L, 599L, isAutoDetected = true),
				external("auto-walk-10m", "WALKING", 400L, 600L, isAutoDetected = true),
				external("manual-walk-short", "WALKING", 500L, 420L, isAutoDetected = false),
				external("auto-run-short", "RUNNING", 600L, 420L, isAutoDetected = true),
			)

		val pending =
			engine.filterPendingExternal(
				samples = samples,
				existingSessions = existing,
				dismissedUuids = setOf("dismissed-uuid"),
				onboardedAtEpochMs = baseEpochMs,
			)

		assertEquals(
			listOf("auto-walk-10m", "manual-walk-short", "auto-run-short"),
			pending.map { it.externalUuid },
		)
	}

	@Test
	fun overlapDeduplicationUsesPlusMinus30mWindowOnlyAgainstTimedSessions() {
		val existing =
			listOf(
				existingSession("active-1", SessionSource.ACTIVE_WORKOUT, 60L, 30L * 60L),
				existingSession("retroactive-1", SessionSource.RETROACTIVE_LOG, 200L, 0L),
				existingSession("steps-1", SessionSource.STEPS_MIN_DAY, 300L, 0L),
			)
		val samples =
			listOf(
				external("edge-before-30m", "RUNNING", 0L, 30L * 60L),
				external("clear-before-31m", "RUNNING", -1L, 30L * 60L),
				external("edge-after-30m", "RUNNING", 120L, 30L * 60L),
				external("clear-after-31m", "RUNNING", 121L, 30L * 60L),
				external("over-retroactive", "CYCLING", 195L, 20L * 60L),
				external("over-steps", "YOGA", 295L, 20L * 60L),
			)

		val pending = engine.filterPendingExternal(samples, existing, emptySet())

		assertEquals(
			listOf("clear-before-31m", "clear-after-31m", "over-retroactive", "over-steps"),
			pending.map { it.externalUuid },
		)
	}

	@Test
	fun batchClaimResolvesOverridesSkipsDuplicatesAndTracksMostRecentSession() {
		val existing =
			listOf(
				existingSession("active-1", SessionSource.ACTIVE_WORKOUT, 0L, 30L * 60L),
				existingSession("imp-1", SessionSource.HEALTH_SYNC, 500L, 30L * 60L, externalHealthUuid = "already-in-db"),
			)
		val items =
			listOf(
				ExternalClaimItem(external("dup-active", "RUNNING", 50L, 20L * 60L)),
				ExternalClaimItem(external("dismissed", "RUNNING", 120L, 20L * 60L)),
				ExternalClaimItem(external("already-in-db", "RUNNING", 500L, 30L * 60L)),
				ExternalClaimItem(external("short-auto-walk", "WALKING", 200L, 300L, isAutoDetected = true)),
				ExternalClaimItem(external("older-claim", "WEIGHTLIFTING", 150L, 45L * 60L)),
				ExternalClaimItem(external("batch-dup", "RUNNING", 160L, 30L * 60L)),
				ExternalClaimItem(
					sample = external("newest-claim", "OTHER", 300L, 12L * 60L),
					modalityOverride = "WALKING",
				),
				ExternalClaimItem(external("pre-install", "RUNNING", -100L, 20L * 60L)),
			)

		val result =
			engine.ingestExternalTrainingSessionBatch(
				items = items,
				existingSessions = existing,
				dismissedUuids = setOf("dismissed"),
				onboardedAtEpochMs = baseEpochMs,
			)

		assertEquals(listOf("older-claim", "newest-claim"), result.claimed.map { it.externalHealthUuid })
		val newest = result.claimed.last()
		assertEquals("WALKING", newest.modality)
		assertTrue(newest.isMinimumDay)
		assertEquals(newest, result.mostRecentClaimedSession)

		assertEquals(
			listOf(
				SkippedExternalItem("dup-active", ExternalSkipReason.DUPLICATE_WITHIN_WINDOW),
				SkippedExternalItem("dismissed", ExternalSkipReason.DISMISSED),
				SkippedExternalItem("already-in-db", ExternalSkipReason.ALREADY_IMPORTED),
				SkippedExternalItem("short-auto-walk", ExternalSkipReason.AUTO_WALK_UNDER_TEN_MINUTES),
				SkippedExternalItem("batch-dup", ExternalSkipReason.DUPLICATE_WITHIN_WINDOW),
				SkippedExternalItem("pre-install", ExternalSkipReason.BEFORE_ONBOARDING),
			),
			result.skipped,
		)
	}

	private fun activeWorkoutInput(
		modality: String = "WEIGHTLIFTING",
		durationSeconds: Long,
		activeSeconds: Long = durationSeconds,
		restSeconds: Long = 0L,
	): SyncTrainingSessionInput = SyncTrainingSessionInput(
		modality = modality,
		startedAtEpochMs = baseEpochMs,
		endedAtEpochMs = baseEpochMs + durationSeconds * 1_000L,
		durationSeconds = durationSeconds,
		activeSeconds = activeSeconds,
		restSeconds = restSeconds,
		calendarDateIso = today,
	)

	private fun existingSession(
		id: String,
		source: SessionSource,
		startOffsetMinutes: Long,
		durationSeconds: Long,
		externalHealthUuid: String? = null,
		wasCappedOutlier: Boolean = false,
	): ExistingSessionRecord {
		val start = baseEpochMs + startOffsetMinutes * minuteMs
		return ExistingSessionRecord(
			id = id,
			source = source,
			startedAtEpochMs = start,
			endedAtEpochMs = start + durationSeconds * 1_000L,
			durationSeconds = durationSeconds,
			calendarDateIso = today,
			externalHealthUuid = externalHealthUuid,
			wasCappedOutlier = wasCappedOutlier,
		)
	}

	private fun external(
		uuid: String,
		modality: String,
		startOffsetMinutes: Long,
		durationSeconds: Long,
		isAutoDetected: Boolean = false,
	): ExternalWorkout {
		val start = baseEpochMs + startOffsetMinutes * minuteMs
		return ExternalWorkout(
			externalUuid = uuid,
			modality = modality,
			startedAtEpochMs = start,
			endedAtEpochMs = start + durationSeconds * 1_000L,
			durationSeconds = durationSeconds,
			calendarDateIso = today,
			isAutoDetected = isAutoDetected,
		)
	}
}
