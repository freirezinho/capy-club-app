package com.capyclub.app

import com.capyclub.app.model.TimeConstants
import kotlin.native.ObjCName

@ObjCName(name = "CPYStampLedgerReason", swiftName = "CPYStampLedgerReason", exact = true)
enum class StampLedgerReason {
	BASE_WORKOUT,
	BASE_WORKOUT_REVERSAL,
	MUSCLE_MEMORY_TRIGGER,
	MUSCLE_MEMORY_BONUS,
	MUSCLE_MEMORY_REVERSAL,
	RESTED_RHYTHM_BONUS,
	COSMETIC_PURCHASE,
}

@ObjCName(name = "CPYMoodState", swiftName = "CPYMoodState", exact = true)
enum class MoodState {
	ACTIVE_GLOW,
	NORMAL,
	CHILLING,
	COZY,
}

/** Tunable rules governing workout stamp payouts, weekly bonuses, and Muscle Memory windows. */
@ObjCName(name = "CPYEconomyConfig", swiftName = "CPYEconomyConfig", exact = true)
data class EconomyConfig(
	/** Base stamps awarded per eligible workout before reaching [dailyBaseCap]. */
	val baseWorkoutStamps: Int = 10,
	/** Maximum number of workouts per calendar date that earn base stamps. */
	val dailyBaseCap: Int = 2,
	/** Weekly stamp target topped up by the rested rhythm bonus when weekly goals are met. */
	val weeklyTargetStamps: Int = 100,
	/** Minimum days since the previous workout required to trigger a Muscle Memory bonus. */
	val pauseReturnThresholdDays: Int = 14,
	/** Bonus stamps added per workout while a Muscle Memory window is active. */
	val muscleMemoryBonusPerWorkout: Int = 5,
	/** Total workouts (including the triggering session) covered by a Muscle Memory window. */
	val muscleMemoryDurationWorkouts: Int = 3,
)

/** Immutable entry recording a single signed change in a user's stamp ledger. */
@ObjCName(name = "CPYLedgerEntry", swiftName = "CPYLedgerEntry", exact = true)
data class LedgerEntry(
	/** Unique identifier for this ledger entry. */
	val id: String,
	/** Signed stamp delta; positive for awards and negative for reversals or purchases. */
	val delta: Int,
	/** Reason classifying this stamp adjustment. */
	val reason: StampLedgerReason,
	/** ID of the associated workout session, or `null` for non-session entries. */
	val referenceSessionId: String? = null,
	/** ISO week key (`YYYY-Www`) used for weekly accounting, or `null` when not applicable. */
	val weekKeyIso: String? = null,
	/** Creation timestamp in Unix epoch milliseconds. */
	val createdAtEpochMs: Long = 0L,
)

/** Weekly rested rhythm bonus award to persist in the stamp ledger. */
@ObjCName(name = "CPYRestedBonusOutcome", swiftName = "CPYRestedBonusOutcome", exact = true)
data class RestedBonusOutcome(
	/** Deterministic ledger ID ensuring at most one rested rhythm bonus per ISO week. */
	val ledgerId: String,
	/** ISO week key (`YYYY-Www`) for which the bonus is granted. */
	val weekKeyIso: String,
	/** Positive number of top-up stamps granted to reach the weekly target. */
	val bonusStamps: Int,
)

/** Outcome of evaluating the Muscle Memory return bonus for a workout session. */
@ObjCName(name = "CPYMuscleMemoryPayout", swiftName = "CPYMuscleMemoryPayout", exact = true)
sealed interface MuscleMemoryPayout {
	/** Bonus stamps granted by this Muscle Memory outcome; `0` when inactive. */
	val stamps: Int

	/** No Muscle Memory bonus applies to this workout. */
	data object None : MuscleMemoryPayout {
		override val stamps: Int = 0
	}

	/** Workout triggered a new Muscle Memory window after an extended pause. */
	data class Triggered(override val stamps: Int) : MuscleMemoryPayout

	/** Workout consumed one remaining slot in an active Muscle Memory window. */
	data class Bonus(override val stamps: Int) : MuscleMemoryPayout
}

/** Calculated stamp breakdown and updated bonus state for a newly logged workout. */
@ObjCName(name = "CPYStampPayoutBreakdown", swiftName = "CPYStampPayoutBreakdown", exact = true)
data class StampPayoutBreakdown(
	/** Base stamps earned for this workout (`0` when [dailyCapReached] is `true`). */
	val baseStamps: Int,
	/** `true` if the session date had already met [EconomyConfig.dailyBaseCap]. */
	val dailyCapReached: Boolean,
	/** Muscle Memory bonus outcome applied to this workout. */
	val muscleMemoryPayout: MuscleMemoryPayout,
	/** Non-negative count of subsequent workouts still eligible for Muscle Memory bonus stamps. */
	val updatedReturnBonusRemaining: Int,
	/** Weekly rested rhythm bonus triggered by this workout, or `null` if not eligible. */
	val restedBonusOutcome: RestedBonusOutcome?,
) {
	/** Total stamps awarded by this workout across base, Muscle Memory, and rested rhythm bonuses. */
	val totalStamps: Int
		get() = baseStamps + muscleMemoryPayout.stamps + (restedBonusOutcome?.bonusStamps ?: 0)
}

/** Single negative ledger adjustment reversing previously awarded session stamps. */
@ObjCName(name = "CPYLedgerReversal", swiftName = "CPYLedgerReversal", exact = true)
data class LedgerReversal(
	/** Negative stamp delta deducted from the balance. */
	val delta: Int,
	/** Reversal reason matching the category of the reversed stamps. */
	val reason: StampLedgerReason,
)

/** Recalculated ledger reversals and Muscle Memory state when deleting a workout session. */
@ObjCName(name = "CPYSessionDeletionRecalculation", swiftName = "CPYSessionDeletionRecalculation", exact = true)
data class SessionDeletionRecalculation(
	/** Net non-negative base and Muscle Memory stamps previously awarded to the session. */
	val sessionTotalStamps: Int,
	/** Non-positive total stamp deduction, clamped so the balance never drops below zero. */
	val reversalDelta: Int,
	/** Ordered reversal entries deducting base stamps before Muscle Memory stamps. */
	val reversalEntries: List<LedgerReversal>,
	/** Adjusted non-negative count of remaining Muscle Memory bonus workouts. */
	val updatedReturnBonusRemaining: Int,
	/** `true` when deleting an active trigger session clears the Muscle Memory window. */
	val shouldResetReturnBonus: Boolean,
)

/** Pure domain engine computing workout stamp payouts, weekly bonuses, mood states, and reversals. */
@ObjCName(name = "CPYEconomyAndPauseEngine", swiftName = "CPYEconomyAndPauseEngine", exact = true)
interface EconomyAndPauseEngine {
	/**
	 * Calculates the stamp payout and updated Muscle Memory counter for a newly logged workout.
	 *
	 * @param netActiveBasePayoutsOnSessionDate Net base workout payouts already counted on the session date.
	 * @param weeklyGoal Target distinct active days per week (`1..7`).
	 * @param distinctActiveDaysThisWeek Distinct active days logged in the current ISO week including this workout.
	 * @param hasConfirmedRestDay Whether the week contains at least one confirmed rest day.
	 * @param hasActiveRecoveryDay Whether the week contains at least one active recovery day (required when [weeklyGoal] is `7`).
	 * @param weeklyBaseStampsAlreadyEarned Base stamps already earned earlier in the week.
	 * @param restedBonusAlreadyAwardedThisWeek Whether the rested rhythm bonus was already issued this week.
	 * @param daysSincePreviousWorkout Whole days elapsed since the prior workout, or `null` if none exists.
	 * @param returnBonusRemaining Remaining Muscle Memory bonus workouts before this session.
	 * @param weekKeyIso ISO week key (`YYYY-Www`) for the workout date.
	 * @param config Economy rule configuration.
	 */
	fun calculateWorkoutPayout(
		netActiveBasePayoutsOnSessionDate: Int,
		weeklyGoal: Int,
		distinctActiveDaysThisWeek: Int,
		hasConfirmedRestDay: Boolean,
		hasActiveRecoveryDay: Boolean,
		weeklyBaseStampsAlreadyEarned: Int,
		restedBonusAlreadyAwardedThisWeek: Boolean,
		daysSincePreviousWorkout: Int?,
		returnBonusRemaining: Int,
		weekKeyIso: String = "",
		config: EconomyConfig = EconomyConfig(),
	): StampPayoutBreakdown

	/**
	 * Evaluates whether the weekly rested rhythm bonus should be awarded for [weekKeyIso].
	 * Returns `null` when already awarded, goal or rest criteria are unmet, or no top-up stamps remain.
	 */
	fun reconcileWeeklyBonus(
		weekKeyIso: String,
		weeklyGoal: Int,
		distinctActiveDaysInWeek: Int,
		hasConfirmedRestDay: Boolean,
		hasActiveRecoveryDay: Boolean,
		weeklyBaseStampsAlreadyEarned: Int,
		restedBonusAlreadyAwarded: Boolean,
		config: EconomyConfig = EconomyConfig(),
	): RestedBonusOutcome?

	/** Evaluates the companion mood state from Unix epoch millisecond timestamps. */
	fun evaluateMoodState(nowEpochMs: Long, lastWorkoutEpochMs: Long?): MoodState

	/** Sums base workout and base reversal ledger entries, clamped to a minimum of `0`. */
	fun calculateWeeklyBaseStampsEarned(entries: List<LedgerEntry>): Int

	/** Sums all ledger entry deltas, clamped to a minimum of `0`. */
	fun calculateBalance(entries: List<LedgerEntry>): Int

	/** Returns a non-positive reversal delta bounded by both [sessionTotalStamps] and [currentBalance]. */
	fun clampReversalDelta(sessionTotalStamps: Int, currentBalance: Int): Int

	/** Computes clamped reversal entries and Muscle Memory state adjustments for deleting a workout session. */
	fun calculateSessionDeletion(
		sessionLedgerEntries: List<LedgerEntry>,
		currentBalance: Int,
		currentReturnBonusRemaining: Int,
		config: EconomyConfig = EconomyConfig(),
	): SessionDeletionRecalculation

	companion object {
		const val TWO_HOURS_MS: Long = 2L * TimeConstants.MILLIS_PER_HOUR
		const val DAY_MS: Long = TimeConstants.DAY_MS
		const val CHILLING_THRESHOLD_DAYS: Long = 4L
		const val COZY_THRESHOLD_DAYS: Long = 14L

		/** Builds the deterministic ledger entry ID for the weekly rested rhythm bonus. */
		fun restedBonusLedgerId(weekKeyIso: String): String = "RESTED_BONUS:$weekKeyIso"
	}
}

@ObjCName(name = "CPYDefaultEconomyAndPauseEngine", swiftName = "CPYDefaultEconomyAndPauseEngine", exact = true)
class DefaultEconomyAndPauseEngine : EconomyAndPauseEngine {
	override fun calculateWorkoutPayout(
		netActiveBasePayoutsOnSessionDate: Int,
		weeklyGoal: Int,
		distinctActiveDaysThisWeek: Int,
		hasConfirmedRestDay: Boolean,
		hasActiveRecoveryDay: Boolean,
		weeklyBaseStampsAlreadyEarned: Int,
		restedBonusAlreadyAwardedThisWeek: Boolean,
		daysSincePreviousWorkout: Int?,
		returnBonusRemaining: Int,
		weekKeyIso: String,
		config: EconomyConfig,
	): StampPayoutBreakdown {
		val dailyCapReached = netActiveBasePayoutsOnSessionDate >= config.dailyBaseCap
		val baseStamps = if (dailyCapReached) 0 else config.baseWorkoutStamps

		val muscleMemoryPayout: MuscleMemoryPayout
		val updatedReturnBonusRemaining: Int
		when {
			daysSincePreviousWorkout != null && daysSincePreviousWorkout >= config.pauseReturnThresholdDays -> {
				muscleMemoryPayout = MuscleMemoryPayout.Triggered(config.muscleMemoryBonusPerWorkout)
				updatedReturnBonusRemaining = (config.muscleMemoryDurationWorkouts - 1).coerceAtLeast(0)
			}
			returnBonusRemaining > 0 -> {
				muscleMemoryPayout = MuscleMemoryPayout.Bonus(config.muscleMemoryBonusPerWorkout)
				updatedReturnBonusRemaining = returnBonusRemaining - 1
			}
			else -> {
				muscleMemoryPayout = MuscleMemoryPayout.None
				updatedReturnBonusRemaining = 0
			}
		}

		val restedBonusOutcome =
			reconcileWeeklyBonus(
				weekKeyIso = weekKeyIso,
				weeklyGoal = weeklyGoal,
				distinctActiveDaysInWeek = distinctActiveDaysThisWeek,
				hasConfirmedRestDay = hasConfirmedRestDay,
				hasActiveRecoveryDay = hasActiveRecoveryDay,
				weeklyBaseStampsAlreadyEarned = maxOf(0, weeklyBaseStampsAlreadyEarned) + baseStamps,
				restedBonusAlreadyAwarded = restedBonusAlreadyAwardedThisWeek,
				config = config,
			)

		return StampPayoutBreakdown(
			baseStamps = baseStamps,
			dailyCapReached = dailyCapReached,
			muscleMemoryPayout = muscleMemoryPayout,
			updatedReturnBonusRemaining = updatedReturnBonusRemaining,
			restedBonusOutcome = restedBonusOutcome,
		)
	}

	override fun reconcileWeeklyBonus(
		weekKeyIso: String,
		weeklyGoal: Int,
		distinctActiveDaysInWeek: Int,
		hasConfirmedRestDay: Boolean,
		hasActiveRecoveryDay: Boolean,
		weeklyBaseStampsAlreadyEarned: Int,
		restedBonusAlreadyAwarded: Boolean,
		config: EconomyConfig,
	): RestedBonusOutcome? {
		if (restedBonusAlreadyAwarded || weeklyGoal <= 0) return null
		if (distinctActiveDaysInWeek < weeklyGoal) return null

		val restConditionMet =
			if (weeklyGoal >= 7) hasActiveRecoveryDay else hasConfirmedRestDay
		if (!restConditionMet) return null

		val bonus = maxOf(0, config.weeklyTargetStamps - maxOf(0, weeklyBaseStampsAlreadyEarned))
		if (bonus == 0) return null

		return RestedBonusOutcome(
			ledgerId = EconomyAndPauseEngine.restedBonusLedgerId(weekKeyIso),
			weekKeyIso = weekKeyIso,
			bonusStamps = bonus,
		)
	}

	override fun evaluateMoodState(nowEpochMs: Long, lastWorkoutEpochMs: Long?): MoodState {
		if (lastWorkoutEpochMs == null) return MoodState.NORMAL
		val elapsedMs = maxOf(0L, nowEpochMs - lastWorkoutEpochMs)
		return when {
			elapsedMs < EconomyAndPauseEngine.TWO_HOURS_MS -> MoodState.ACTIVE_GLOW
			elapsedMs < EconomyAndPauseEngine.CHILLING_THRESHOLD_DAYS * EconomyAndPauseEngine.DAY_MS -> MoodState.NORMAL
			elapsedMs < EconomyAndPauseEngine.COZY_THRESHOLD_DAYS * EconomyAndPauseEngine.DAY_MS -> MoodState.CHILLING
			else -> MoodState.COZY
		}
	}

	override fun calculateWeeklyBaseStampsEarned(entries: List<LedgerEntry>): Int {
		val sum =
			entries
				.filter {
					it.reason == StampLedgerReason.BASE_WORKOUT ||
						it.reason == StampLedgerReason.BASE_WORKOUT_REVERSAL
				}
				.sumOf { it.delta }
		return maxOf(0, sum)
	}

	override fun calculateBalance(entries: List<LedgerEntry>): Int = maxOf(0, entries.sumOf { it.delta })

	override fun clampReversalDelta(sessionTotalStamps: Int, currentBalance: Int): Int =
		-minOf(maxOf(0, sessionTotalStamps), maxOf(0, currentBalance))

	override fun calculateSessionDeletion(
		sessionLedgerEntries: List<LedgerEntry>,
		currentBalance: Int,
		currentReturnBonusRemaining: Int,
		config: EconomyConfig,
	): SessionDeletionRecalculation {
		val baseTotal =
			maxOf(
				0,
				sessionLedgerEntries
					.filter {
						it.reason == StampLedgerReason.BASE_WORKOUT ||
							it.reason == StampLedgerReason.BASE_WORKOUT_REVERSAL
					}
					.sumOf { it.delta },
			)
		val muscleMemoryTotal =
			maxOf(
				0,
				sessionLedgerEntries
					.filter {
						it.reason == StampLedgerReason.MUSCLE_MEMORY_TRIGGER ||
							it.reason == StampLedgerReason.MUSCLE_MEMORY_BONUS ||
							it.reason == StampLedgerReason.MUSCLE_MEMORY_REVERSAL
					}
					.sumOf { it.delta },
			)
		val sessionTotalStamps = baseTotal + muscleMemoryTotal
		val reversalDelta = clampReversalDelta(sessionTotalStamps, currentBalance)

		var remainingToReverse = -reversalDelta
		val reversalEntries = mutableListOf<LedgerReversal>()
		val baseReversal = minOf(baseTotal, remainingToReverse)
		if (baseReversal > 0) {
			reversalEntries += LedgerReversal(-baseReversal, StampLedgerReason.BASE_WORKOUT_REVERSAL)
			remainingToReverse -= baseReversal
		}
		val muscleMemoryReversal = minOf(muscleMemoryTotal, remainingToReverse)
		if (muscleMemoryReversal > 0) {
			reversalEntries += LedgerReversal(-muscleMemoryReversal, StampLedgerReason.MUSCLE_MEMORY_REVERSAL)
		}

		val hasActiveTrigger =
			muscleMemoryTotal > 0 &&
				sessionLedgerEntries.any { it.reason == StampLedgerReason.MUSCLE_MEMORY_TRIGGER }
		val hasActiveBonus =
			muscleMemoryTotal > 0 &&
				sessionLedgerEntries.any { it.reason == StampLedgerReason.MUSCLE_MEMORY_BONUS }
		val maxRestoredBonus = (config.muscleMemoryDurationWorkouts - 1).coerceAtLeast(0)

		val updatedReturnBonusRemaining: Int
		val shouldResetReturnBonus: Boolean
		when {
			hasActiveTrigger -> {
				updatedReturnBonusRemaining = 0
				shouldResetReturnBonus = true
			}
			hasActiveBonus -> {
				updatedReturnBonusRemaining = minOf(maxRestoredBonus, maxOf(0, currentReturnBonusRemaining) + 1)
				shouldResetReturnBonus = false
			}
			else -> {
				updatedReturnBonusRemaining = maxOf(0, currentReturnBonusRemaining)
				shouldResetReturnBonus = false
			}
		}

		return SessionDeletionRecalculation(
			sessionTotalStamps = sessionTotalStamps,
			reversalDelta = reversalDelta,
			reversalEntries = reversalEntries,
			updatedReturnBonusRemaining = updatedReturnBonusRemaining,
			shouldResetReturnBonus = shouldResetReturnBonus,
		)
	}
}
