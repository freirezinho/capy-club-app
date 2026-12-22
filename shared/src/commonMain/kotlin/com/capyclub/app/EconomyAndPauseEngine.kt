package com.capyclub.app

enum class StampLedgerReason {
	BASE_WORKOUT,
	BASE_WORKOUT_REVERSAL,
	MUSCLE_MEMORY_TRIGGER,
	MUSCLE_MEMORY_BONUS,
	MUSCLE_MEMORY_REVERSAL,
	RESTED_RHYTHM_BONUS,
	COSMETIC_PURCHASE,
}

enum class MoodState {
	/** Within 2 hours of the last logged workout. */
	ACTIVE_GLOW,

	/** 0–3 days since the last workout (or no workout logged yet). */
	NORMAL,

	/** 4–13 days since the last workout. */
	CHILLING,

	/** 14+ days since the last workout (Cozy / Onsen). */
	COZY,
}

data class EconomyConfig(
	val baseWorkoutStamps: Int = 10,
	val dailyBaseCap: Int = 2,
	val weeklyTargetStamps: Int = 100,
	val pauseReturnThresholdDays: Int = 14,
	val muscleMemoryBonusPerWorkout: Int = 5,
	val muscleMemoryDurationWorkouts: Int = 3,
)

data class LedgerEntry(
	val id: String,
	val delta: Int,
	val reason: StampLedgerReason,
	val referenceSessionId: String? = null,
	val weekKeyIso: String? = null,
	val createdAtEpochMs: Long = 0L,
)

data class RestedBonusOutcome(
	val ledgerId: String,
	val weekKeyIso: String,
	val bonusStamps: Int,
)

data class StampPayoutBreakdown(
	val baseStamps: Int,
	val dailyCapReached: Boolean,
	val muscleMemoryStamps: Int,
	val muscleMemoryReason: StampLedgerReason?,
	val updatedReturnBonusRemaining: Int,
	val restedBonusOutcome: RestedBonusOutcome?,
) {
	val totalStamps: Int
		get() = baseStamps + muscleMemoryStamps + (restedBonusOutcome?.bonusStamps ?: 0)
}

data class LedgerReversal(
	val delta: Int,
	val reason: StampLedgerReason,
)

data class SessionDeletionRecalculation(
	val sessionTotalStamps: Int,
	val reversalDelta: Int,
	val reversalEntries: List<LedgerReversal>,
	val updatedReturnBonusRemaining: Int,
	val shouldResetReturnBonus: Boolean,
)

interface EconomyAndPauseEngine {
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

	fun evaluateMoodState(
		nowEpochMs: Long,
		lastWorkoutEpochMs: Long?,
	): MoodState

	fun calculateWeeklyBaseStampsEarned(entries: List<LedgerEntry>): Int

	fun calculateBalance(entries: List<LedgerEntry>): Int

	fun clampReversalDelta(
		sessionTotalStamps: Int,
		currentBalance: Int,
	): Int

	fun calculateSessionDeletion(
		sessionLedgerEntries: List<LedgerEntry>,
		currentBalance: Int,
		currentReturnBonusRemaining: Int,
		config: EconomyConfig = EconomyConfig(),
	): SessionDeletionRecalculation

	companion object {
		const val TWO_HOURS_MS: Long = 2L * 60L * 60L * 1000L
		const val DAY_MS: Long = 24L * 60L * 60L * 1000L
		const val CHILLING_THRESHOLD_DAYS: Long = 4L
		const val COZY_THRESHOLD_DAYS: Long = 14L

		fun restedBonusLedgerId(weekKeyIso: String): String = "RESTED_BONUS:$weekKeyIso"
	}
}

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

		val muscleMemoryStamps: Int
		val muscleMemoryReason: StampLedgerReason?
		val updatedReturnBonusRemaining: Int
		when {
			daysSincePreviousWorkout != null && daysSincePreviousWorkout >= config.pauseReturnThresholdDays -> {
				muscleMemoryStamps = config.muscleMemoryBonusPerWorkout
				muscleMemoryReason = StampLedgerReason.MUSCLE_MEMORY_TRIGGER
				updatedReturnBonusRemaining = (config.muscleMemoryDurationWorkouts - 1).coerceAtLeast(0)
			}
			returnBonusRemaining > 0 -> {
				muscleMemoryStamps = config.muscleMemoryBonusPerWorkout
				muscleMemoryReason = StampLedgerReason.MUSCLE_MEMORY_BONUS
				updatedReturnBonusRemaining = returnBonusRemaining - 1
			}
			else -> {
				muscleMemoryStamps = 0
				muscleMemoryReason = null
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
			muscleMemoryStamps = muscleMemoryStamps,
			muscleMemoryReason = muscleMemoryReason,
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

	override fun evaluateMoodState(
		nowEpochMs: Long,
		lastWorkoutEpochMs: Long?,
	): MoodState {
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

	override fun clampReversalDelta(
		sessionTotalStamps: Int,
		currentBalance: Int,
	): Int = -minOf(maxOf(0, sessionTotalStamps), maxOf(0, currentBalance))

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
