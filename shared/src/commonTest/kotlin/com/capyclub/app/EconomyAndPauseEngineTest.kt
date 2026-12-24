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
	fun firstWorkoutOnDateAwardsBaseStamps() {
		val netActiveBasePayoutsOnSessionDate = 0
		val weeklyBaseStampsAlreadyEarned = 0

		val first =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = netActiveBasePayoutsOnSessionDate,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = weeklyBaseStampsAlreadyEarned,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 1,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)

		assertEquals(10, first.baseStamps)
		assertFalse(first.dailyCapReached)
		assertEquals(10, first.totalStamps)
	}

	@Test
	fun secondWorkoutOnDateAwardsBaseStamps() {
		val netActiveBasePayoutsOnSessionDate = 1
		val weeklyBaseStampsAlreadyEarned = 10

		val second =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = netActiveBasePayoutsOnSessionDate,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = weeklyBaseStampsAlreadyEarned,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = 0,
				returnBonusRemaining = 0,
				weekKeyIso = "2026-W52",
			)

		assertEquals(10, second.baseStamps)
		assertFalse(second.dailyCapReached)
	}

	@Test
	fun thirdWorkoutOnDateHitsDailyCapOfTwo() {
		val netActiveBasePayoutsOnSessionDate = 2
		val weeklyBaseStampsAlreadyEarned = 20

		val third =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = netActiveBasePayoutsOnSessionDate,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = weeklyBaseStampsAlreadyEarned,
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
		val goals = 1..6

		val outcomes =
			goals.map { goal ->
				val baseEarned = goal * 10
				Triple(
					goal,
					baseEarned,
					engine.reconcileWeeklyBonus(
						weekKeyIso = "2026-W52",
						weeklyGoal = goal,
						distinctActiveDaysInWeek = goal,
						hasConfirmedRestDay = true,
						hasActiveRecoveryDay = false,
						weeklyBaseStampsAlreadyEarned = baseEarned,
						restedBonusAlreadyAwarded = false,
					),
				)
			}

		outcomes.forEach { (goal, baseEarned, outcome) ->
			assertNotNull(outcome, "Expected bonus for goal=$goal")
			assertEquals("RESTED_BONUS:2026-W52", outcome.ledgerId)
			assertEquals(100 - baseEarned, outcome.bonusStamps)
			assertEquals(100, baseEarned + outcome.bonusStamps)
		}
	}

	@Test
	fun weeklyGoalBelowSevenWithoutConfirmedRestDayAwardsNoBonus() {
		val weeklyGoal = 3
		val hasConfirmedRestDay = false
		val hasActiveRecoveryDay = true

		val outcome =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = 3,
				hasConfirmedRestDay = hasConfirmedRestDay,
				hasActiveRecoveryDay = hasActiveRecoveryDay,
				weeklyBaseStampsAlreadyEarned = 30,
				restedBonusAlreadyAwarded = false,
			)

		assertNull(outcome)
	}

	@Test
	fun weeklyGoalSevenWithOnlyRestDayAwardsNoBonus() {
		val weeklyGoal = 7
		val hasConfirmedRestDay = true
		val hasActiveRecoveryDay = false

		val outcome =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = 7,
				hasConfirmedRestDay = hasConfirmedRestDay,
				hasActiveRecoveryDay = hasActiveRecoveryDay,
				weeklyBaseStampsAlreadyEarned = 70,
				restedBonusAlreadyAwarded = false,
			)

		assertNull(outcome)
	}

	@Test
	fun weeklyGoalSevenWithActiveRecoveryAwardsBonus() {
		val weeklyGoal = 7
		val hasConfirmedRestDay = false
		val hasActiveRecoveryDay = true

		val outcome =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = 7,
				hasConfirmedRestDay = hasConfirmedRestDay,
				hasActiveRecoveryDay = hasActiveRecoveryDay,
				weeklyBaseStampsAlreadyEarned = 70,
				restedBonusAlreadyAwarded = false,
			)

		assertNotNull(outcome)
		assertEquals(30, outcome.bonusStamps)
	}

	@Test
	fun restedBonusReturnsNullWhenAlreadyAwardedThisWeek() {
		val restedBonusAlreadyAwarded = true

		val outcome =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = 3,
				distinctActiveDaysInWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 30,
				restedBonusAlreadyAwarded = restedBonusAlreadyAwarded,
			)

		assertNull(outcome)
	}

	@Test
	fun restedBonusCapsAt100AfterMidWeekGoalReduction() {
		val weeklyGoal = 3
		val weeklyBaseStampsAlreadyEarned = 40

		val outcome =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = weeklyBaseStampsAlreadyEarned,
				restedBonusAlreadyAwarded = false,
			)

		assertNotNull(outcome)
		assertEquals(60, outcome.bonusStamps)
	}

	@Test
	fun restedBonusReturnsNullWhenWeeklyBaseExceeds100() {
		val weeklyGoal = 6
		val weeklyBaseStampsAlreadyEarned = 110

		val outcome =
			engine.reconcileWeeklyBonus(
				weekKeyIso = "2026-W52",
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = 6,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = weeklyBaseStampsAlreadyEarned,
				restedBonusAlreadyAwarded = false,
			)

		assertNull(outcome)
	}

	@Test
	fun workoutCompletionIncludesCurrentSessionBaseInRestedBonusCalculation() {
		val weeklyGoal = 3
		val distinctActiveDaysThisWeek = 3
		val weeklyBaseStampsAlreadyEarned = 20

		val payout =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = weeklyGoal,
				distinctActiveDaysThisWeek = distinctActiveDaysThisWeek,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = weeklyBaseStampsAlreadyEarned,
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
	fun muscleMemoryTriggersAfter14DaysOfInactivity() {
		val daysSincePreviousWorkout = 14
		val returnBonusRemaining = 0

		val trigger =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 1,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 0,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = daysSincePreviousWorkout,
				returnBonusRemaining = returnBonusRemaining,
				weekKeyIso = "2026-W52",
			)

		assertEquals(MuscleMemoryPayout.Triggered(5), trigger.muscleMemoryPayout)
		assertEquals(2, trigger.updatedReturnBonusRemaining)
		assertEquals(15, trigger.totalStamps)
	}

	@Test
	fun muscleMemoryAwardsSecondWorkoutBonusAndDecrementsRemaining() {
		val daysSincePreviousWorkout = 5
		val returnBonusRemaining = 2

		val second =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 2,
				hasConfirmedRestDay = false,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 10,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = daysSincePreviousWorkout,
				returnBonusRemaining = returnBonusRemaining,
				weekKeyIso = "2026-W52",
			)

		assertEquals(MuscleMemoryPayout.Bonus(5), second.muscleMemoryPayout)
		assertEquals(1, second.updatedReturnBonusRemaining)
	}

	@Test
	fun muscleMemoryAwardsThirdWorkoutBonusAndStacksWithRestedBonus() {
		val daysSincePreviousWorkout = 10
		val returnBonusRemaining = 1

		val third =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 3,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 20,
				restedBonusAlreadyAwardedThisWeek = false,
				daysSincePreviousWorkout = daysSincePreviousWorkout,
				returnBonusRemaining = returnBonusRemaining,
				weekKeyIso = "2026-W52",
			)

		assertEquals(MuscleMemoryPayout.Bonus(5), third.muscleMemoryPayout)
		assertEquals(0, third.updatedReturnBonusRemaining)
		assertEquals(70, third.restedBonusOutcome?.bonusStamps)
		assertEquals(85, third.totalStamps)
	}

	@Test
	fun muscleMemoryAwardsNoBonusAfterRemainingIsExhausted() {
		val daysSincePreviousWorkout = 1
		val returnBonusRemaining = 0

		val fourth =
			engine.calculateWorkoutPayout(
				netActiveBasePayoutsOnSessionDate = 0,
				weeklyGoal = 3,
				distinctActiveDaysThisWeek = 4,
				hasConfirmedRestDay = true,
				hasActiveRecoveryDay = false,
				weeklyBaseStampsAlreadyEarned = 30,
				restedBonusAlreadyAwardedThisWeek = true,
				daysSincePreviousWorkout = daysSincePreviousWorkout,
				returnBonusRemaining = returnBonusRemaining,
				weekKeyIso = "2026-W52",
			)

		assertEquals(MuscleMemoryPayout.None, fourth.muscleMemoryPayout)
		assertEquals(0, fourth.muscleMemoryPayout.stamps)
		assertEquals(0, fourth.updatedReturnBonusRemaining)
	}

	@Test
	fun moodStateIsNormalWhenNoLastWorkout() {
		val now = 20L * EconomyAndPauseEngine.DAY_MS

		val state = engine.evaluateMoodState(now, null)

		assertEquals(MoodState.NORMAL, state)
	}

	@Test
	fun moodStateIsActiveGlowWithinTwoHoursOfWorkout() {
		val now = 20L * EconomyAndPauseEngine.DAY_MS
		val hourMs = 60L * 60L * 1000L
		val timestamps = listOf(now + 5_000L, now, now - (2 * hourMs - 1))

		val states = timestamps.map { engine.evaluateMoodState(now, it) }

		states.forEach { assertEquals(MoodState.ACTIVE_GLOW, it) }
	}

	@Test
	fun moodStateIsNormalBetweenTwoHoursAndFourDays() {
		val now = 20L * EconomyAndPauseEngine.DAY_MS
		val hourMs = 60L * 60L * 1000L
		val timestamps = listOf(now - 2 * hourMs, now - (4 * EconomyAndPauseEngine.DAY_MS - 1))

		val states = timestamps.map { engine.evaluateMoodState(now, it) }

		states.forEach { assertEquals(MoodState.NORMAL, it) }
	}

	@Test
	fun moodStateIsChillingBetweenFourAndFourteenDays() {
		val now = 20L * EconomyAndPauseEngine.DAY_MS
		val timestamps =
			listOf(
				now - 4 * EconomyAndPauseEngine.DAY_MS,
				now - (14 * EconomyAndPauseEngine.DAY_MS - 1),
			)

		val states = timestamps.map { engine.evaluateMoodState(now, it) }

		states.forEach { assertEquals(MoodState.CHILLING, it) }
	}

	@Test
	fun moodStateIsCozyAtOrAfterFourteenDays() {
		val now = 20L * EconomyAndPauseEngine.DAY_MS
		val timestamps =
			listOf(
				now - 14 * EconomyAndPauseEngine.DAY_MS,
				now - 30 * EconomyAndPauseEngine.DAY_MS,
			)

		val states = timestamps.map { engine.evaluateMoodState(now, it) }

		states.forEach { assertEquals(MoodState.COZY, it) }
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

		val weeklyBase = engine.calculateWeeklyBaseStampsEarned(entries)
		val balance = engine.calculateBalance(entries)

		assertEquals(10, weeklyBase)
		assertEquals(65, balance)
	}

	@Test
	fun balanceAndWeeklyBaseClampAtZeroWhenEntriesSumNegative() {
		val negativeEntries =
			listOf(
				LedgerEntry("1", 10, StampLedgerReason.BASE_WORKOUT, "s1"),
				LedgerEntry("2", -25, StampLedgerReason.BASE_WORKOUT_REVERSAL, "s1"),
			)

		val balance = engine.calculateBalance(negativeEntries)
		val weeklyBase = engine.calculateWeeklyBaseStampsEarned(negativeEntries)

		assertEquals(0, balance)
		assertEquals(0, weeklyBase)
	}

	@Test
	fun clampReversalDeltaPreventsNegativeBalance() {
		val cases =
			listOf(
				Triple(10, 25, -10),
				Triple(10, 4, -4),
				Triple(10, 0, 0),
				Triple(0, 10, 0),
				Triple(-5, 10, 0),
			)

		val actuals =
			cases.map { (sessionTotalStamps, currentBalance, _) ->
				engine.clampReversalDelta(
					sessionTotalStamps = sessionTotalStamps,
					currentBalance = currentBalance,
				)
			}

		assertEquals(cases.map { it.third }, actuals)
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
	fun safeDeletionRestoresMuscleMemoryBonusRemaining() {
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
	}

	@Test
	fun safeDeletionCapsRestoredMuscleMemoryBonusAtTwo() {
		val bonusSession =
			listOf(
				LedgerEntry("b1", 10, StampLedgerReason.BASE_WORKOUT, "s2"),
				LedgerEntry("m2", 5, StampLedgerReason.MUSCLE_MEMORY_BONUS, "s2"),
			)

		val cappedAtTwo =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = bonusSession,
				currentBalance = 50,
				currentReturnBonusRemaining = 2,
			)

		assertEquals(2, cappedAtTwo.updatedReturnBonusRemaining)
	}

	@Test
	fun safeDeletionIsIdempotentWhenSessionAlreadyReversed() {
		val alreadyReversed =
			listOf(
				LedgerEntry("b1", 10, StampLedgerReason.BASE_WORKOUT, "s2"),
				LedgerEntry("m2", 5, StampLedgerReason.MUSCLE_MEMORY_BONUS, "s2"),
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
		val sessionEntries = emptyList<LedgerEntry>()

		val deletion =
			engine.calculateSessionDeletion(
				sessionLedgerEntries = sessionEntries,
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
