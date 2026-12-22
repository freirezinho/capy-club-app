package com.capyclub.app

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class EconomyAndPauseEngineTest {
	private val engine: EconomyAndPauseEngine = DefaultEconomyAndPauseEngine()

	@Test
	fun baseWorkoutPayoutRespectsDailyCapOfTwo() {
		val first =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 0,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 1,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)
		assertEquals(10, first.baseStamps)
		assertFalse(first.dailyCapReached)
		assertEquals(10, first.totalStamps)

		val second =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 1,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 10,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 0,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)
		assertEquals(10, second.baseStamps)
		assertFalse(second.dailyCapReached)

		val third =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 2,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 20,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 0,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)
		assertEquals(0, third.baseStamps)
		assertTrue(third.dailyCapReached)
		assertEquals(0, third.totalStamps)
	}

	@Test
	fun weeklyNormalizationReachesExactly100AcrossGoals1To6() {
		for (goal in 1..6) {
			val baseEarned = goal * 10
			val outcome =
				engine.reconcileWeeklyBonus(
					weekKeyIso = "2026-W52",
					weeklyGoal = goal,
					distinctActiveDaysInWeek = goal,
					hasConfirmedRestDay = true,
					hasActiveRecoveryDay = false,
					weeklyBaseStampsAlreadyEarned = baseEarned,
					restedBonusAlreadyAwarded = false,
				)
			assertNotNull(outcome, "Expected bonus for goal=$goal")
			assertEquals("RESTED_BONUS:2026-W52", outcome.ledgerId)
			assertEquals(100 - baseEarned, outcome.bonusStamps)
			assertEquals(100, baseEarned + outcome.bonusStamps)
		}
	}

	@Test
	fun restDayRuleSeparates1To6From7xActiveRecovery() {
		val goal3NoRest =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 3,
				distinctActiveDaysInWeek = 3,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = true,
				weeklyBaseStampsAlreadyEarned = 30,
				restedBonusAlreadyAwarded = false,
			)
		assertNull(goal3NoRest)

		val goal7OnlyRestDay =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 7,
				distinctActiveDaysInWeek = 7,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 70,
				restedBonusAlreadyAwarded = false,
			)
		assertNull(goal7OnlyRestDay)

		val goal7ActiveRecovery =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 7,
				distinctActiveDaysInWeek = 7,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = true,
				weeklyBaseStampsAlreadyEarned = 70,
				restedBonusAlreadyAwarded = false,
			)
		assertNotNull(goal7ActiveRecovery)
		assertEquals(30, goal7ActiveRecovery.bonusStamps)
	}

	@Test
	fun restedBonusIsIdempotentAndCapsAt100AfterGoalReduction() {
		val alreadyAwarded =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 3,
				distinctActiveDaysInWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 30,
				restedBonusAlreadyAwarded = true,
			)
		assertNull(alreadyAwarded)

		// User earned 40 base stamps aiming for 5x, then lowered goal to 3x mid-week.
		val reducedGoal =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 3,
				distinctActiveDaysInWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 40,
				restedBonusAlreadyAwarded = false,
			)
		assertNotNull(reducedGoal)
		assertEquals(60, reducedGoal.bonusStamps)

		val overTarget =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 6,
				distinctActiveDaysInWeek = 6,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 110,
				restedBonusAlreadyAwarded = false,
			)
		assertNull(overTarget)
	}

	@Test
	fun workoutCompletionIncludesCurrentSessionBaseInRestedBonusCalculation() {
		val payout =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 20,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 2,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)
		assertEquals(10, payout.baseStamps)
		assertNotNull(payout.restedBonusOutcome)
		assertEquals(70, payout.restedBonusOutcome.bonusStamps)
		assertEquals(80, payout.totalStamps)
	}

	@Test
	fun muscleMemoryTriggersAfter14DaysAndConsumesThreeWorkouts() {
		val trigger =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 0,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 14,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)
		assertEquals(5, trigger.muscleMemoryStamps)
		assertEquals(StampLedgerReason.MUSCLE_MEMORY_TRIGGER, trigger.muscleMemoryReason)
		assertEquals(2, trigger.updatedReturnBonusRemaining)
		assertEquals(15, trigger.totalStamps)

		val second =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 2,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 10,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 5,
				returnBonusRemaining = trigger.updatedReturnBonusRemaining,
				weekKeyIso = "2026-W52",
			)
		assertEquals(5, second.muscleMemoryStamps)
		assertEquals(StampLedgerReason.MUSCLE_MEMORY_BONUS, second.muscleMemoryReason)
		assertEquals(1, second.updatedReturnBonusRemaining)

		val third =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 20,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 10,
				returnBonusRemaining = second.updatedReturnBonusRemaining,
				weekKeyIso = "2026-W52",
			)
		assertEquals(5, third.muscleMemoryStamps)
		assertEquals(StampLedgerReason.MUSCLE_MEMORY_BONUS, third.muscleMemoryReason)
		assertEquals(0, third.updatedReturnBonusRemaining)
		// Muscle memory stacks cleanly on top of the 100-stamp base+rhythm target.
		assertEquals(70, third.restedBonusOutcome?.bonusStamps)
		assertEquals(85, third.totalStamps)

		val fourth =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 4,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 30,
				restedBonusAlreadyAwardedThisWeek = true,
				daysSincePreviousWorkout = 1,
				returnBonusRemaining = third.updatedReturnBonusRemaining,
				weekKeyIso = "2026-W52",
			)
		assertEquals(0, fourth.muscleMemoryStamps)
		assertNull(fourth.muscleMemoryReason)
		assertEquals(0, fourth.updatedReturnBonusRemaining)
	}

	@Test
	fun moodStateTransitionsAt2HoursDay4AndDay14() {
		val now = 20L * EconomyAndPauseEngine.DAY_MS
		val hourMs = 60L * 60L * 1000L

		assertEquals(MoodState.NORMAL, engine.evaluateMoodState(now, null))
		assertEquals(MoodState.ACTIVE_GLOW, engine.evaluateMoodState(now, now + 5_000L))
		assertEquals(MoodState.ACTIVE_GLOW, engine.evaluateMoodState(now, now))
		assertEquals(MoodState.ACTIVE_GLOW, engine.evaluateMoodState(now, now - (2 * hourMs - 1)))
		assertEquals(MoodState.NORMAL, engine.evaluateMoodState(now, now - 2 * hourMs))
		assertEquals(MoodState.NORMAL, engine.evaluateMoodState(now, now - (4 * EconomyAndPauseEngine.DAY_MS - 1)))
		assertEquals(MoodState.CHILLING, engine.evaluateMoodState(now, now - 4 * EconomyAndPauseEngine.DAY_MS))
		assertEquals(MoodState.CHILLING, engine.evaluateMoodState(now, now - (14 * EconomyAndPauseEngine.DAY_MS - 1)))
		assertEquals(MoodState.COZY, engine.evaluateMoodState(now, now - 14 * EconomyAndPauseEngine.DAY_MS))
		assertEquals(MoodState.COZY, engine.evaluateMoodState(now, now - 30 * EconomyAndPauseEngine.DAY_MS))
	}

	@Test
	fun weeklyBaseStampsEarnedFiltersOnlyBaseAndBaseReversal() {
		val entries =
			listOf(
				LedgerEntry("1", 10, StampLedgerReason.BASE_WORKOUT, "s1"),
				LedgerEntry("2", 10, StampLedgerReason.BASE_WORKOUT, "s2"),
				LedgerEntry("3", -10, StampLedgerReason.BASE_WORKOUT_REVERSAL, "s2"),
				LedgerEntry("4", 5, StampLedgerReason.MUSCLE_MEMORY_TRIGGER, "s1"),
				LedgerEntry("5", 5, StampLedgerReason.MUSCLE_MEMORY_BONUS, "s3"),
				LedgerEntry("6", 70, StampLedgerReason.RESTED_RHYTHM_BONUS, null, "2026-W52"),
				LedgerEntry("7", -25, StampLedgerReason.COSMETIC_PURCHASE, null),
			)
		assertEquals(10, engine.calculateWeeklyBaseStampsEarned(entries))
		assertEquals(65, engine.calculateBalance(entries))
	}

	@Test
	fun balanceAndReversalClampingPreventNegativeDebt() {
		val negativeEntries =
			listOf(
				LedgerEntry("1", 10, StampLedgerReason.BASE_WORKOUT, "s1"),
				LedgerEntry("2", -25, StampLedgerReason.BASE_WORKOUT_REVERSAL, "s1"),
			)
		assertEquals(0, engine.calculateBalance(negativeEntries))
		assertEquals(0, engine.calculateWeeklyBaseStampsEarned(negativeEntries))

		assertEquals(-10, engine.clampReversalDelta(sessionTotalStamps = 10, currentBalance = 25))
		assertEquals(-4, engine.clampReversalDelta(sessionTotalStamps = 10, currentBalance = 4))
		assertEquals(0, engine.clampReversalDelta(sessionTotalStamps = 10, currentBalance = 0))
		assertEquals(0, engine.clampReversalDelta(sessionTotalStamps = 0, currentBalance = 10))
		assertEquals(0, engine.clampReversalDelta(sessionTotalStamps = -5, currentBalance = 10))
	}

	@Test
	fun safeDeletionReversesClampedAndSplitsByReason() {
		val sessionEntries =
			listOf(
				LedgerEntry("b1", 10, StampLedgerReason.BASE_WORKOUT, "s1"),
				LedgerEntry("m1", 5, StampLedgerReason.MUSCLE_MEMORY_TRIGGER, "s1"),
				LedgerEntry("r1", 70, StampLedgerReason.RESTED_RHYTHM_BONUS, "s1"),
			)
		val deletion =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = sessionEntries,
				currentBalance = 12,
				currentReturnBonusRemaining = 2,
			)
		assertEquals(15, deletion.sessionTotalStamps)
		assertEquals(-12, deletion.reversalDelta)
		assertEquals(
			listOf(
				LedgerReversal(-10, StampLedgerReason.BASE_WORKOUT_REVERSAL),
				LedgerReversal(-2, StampLedgerReason.MUSCLE_MEMORY_REVERSAL),
			),
			deletion.reversalEntries,
		)
		assertEquals(0, deletion.updatedReturnBonusRemaining)
		assertTrue(deletion.shouldResetReturnBonus)
	}

	@Test
	fun safeDeletionRestoresMuscleMemoryBonusCappedAtTwoAndHandlesDoubleDelete() {
		val bonusSession =
			listOf(
				LedgerEntry("b1", 10, StampLedgerReason.BASE_WORKOUT, "s2"),
				LedgerEntry("m2", 5, StampLedgerReason.MUSCLE_MEMORY_BONUS, "s2"),
			)
		val restored =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = bonusSession,
				currentBalance = 50,
				currentReturnBonusRemaining = 1,
			)
		assertEquals(-15, restored.reversalDelta)
		assertEquals(2, restored.updatedReturnBonusRemaining)
		assertFalse(restored.shouldResetReturnBonus)

		val cappedAtTwo =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = bonusSession,
				currentBalance = 50,
				currentReturnBonusRemaining = 2,
			)
		assertEquals(2, cappedAtTwo.updatedReturnBonusRemaining)

		val alreadyReversed =
			bonusSession +
				listOf(
					LedgerEntry("rb1", -10, StampLedgerReason.BASE_WORKOUT_REVERSAL, "s2"),
					LedgerEntry("rm2", -5, StampLedgerReason.MUSCLE_MEMORY_REVERSAL, "s2"),
				)
		val doubleDelete =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = alreadyReversed,
				currentBalance = 50,
				currentReturnBonusRemaining = 1,
			)
		assertEquals(0, doubleDelete.sessionTotalStamps)
		assertEquals(0, doubleDelete.reversalDelta)
		assertTrue(doubleDelete.reversalEntries.isEmpty())
		assertEquals(1, doubleDelete.updatedReturnBonusRemaining)
	}

	@Test
	fun safeDeletionOfCappedDaySessionReversesZeroStamps() {
		val deletion =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = emptyList(),
				currentBalance = 30,
				currentReturnBonusRemaining = 0,
			)
		assertEquals(0, deletion.sessionTotalStamps)
		assertEquals(0, deletion.reversalDelta)
		assertTrue(deletion.reversalEntries.isEmpty())
		assertEquals(0, deletion.updatedReturnBonusRemaining)
		assertFalse(deletion.shouldResetReturnBonus)
	}
}
