package com.capyclub.app.evolution

enum class PathAffinity {
	STRENGTH,
	AGILITY,
	NEUTRAL,
}

enum class WorkoutModality(val inferredAffinity: PathAffinity) {
	WEIGHTLIFTING(PathAffinity.STRENGTH),
	CALISTHENICS(PathAffinity.STRENGTH),
	CROSS_TRAINING(PathAffinity.STRENGTH),
	RUNNING(PathAffinity.AGILITY),
	WALKING(PathAffinity.AGILITY),
	CYCLING(PathAffinity.AGILITY),
	SWIMMING(PathAffinity.AGILITY),
	YOGA(PathAffinity.AGILITY),
	PILATES(PathAffinity.AGILITY),
	MOBILITY(PathAffinity.NEUTRAL),
	OTHER(PathAffinity.NEUTRAL),
}

data class EvolutionNode(
	/** e.g., "1", "2", "3A", "3B", "6A_POWER". */
	val nodeId: String,
	/** Forms a linked chain back to root "1". */
	val parentNodeId: String?,
	val stageNumber: Int,
	/** e.g., null, "STRENGTH", "AGILITY". */
	val pathTag: String?,
	val requiredWorkouts: Int,
	/** 0 = max, 1 = linear, 2+ = branch point. */
	val childNodeIds: List<String>,
)

data class EvolutionConfig(
	val rootNodeId: String = "1",
	val nodes: Map<String, EvolutionNode>,
	val recentWindowSize: Int = 6,
	val recentWeightMultiplier: Double = 1.5,
	/** v0.9 holds the mascot at 3A/3B at 36+ workouts until Stage 4 art ships; null disables the guard. */
	val artGuardWorkoutThreshold: Int? = 36,
	val artGuardMilestoneStage: String = ART_GUARD_36_PLUS_STAGE,
) {
	companion object {
		const val ART_GUARD_36_PLUS_STAGE: String = "36_plus_guard"
		const val COURTESY_SWITCH_WINDOW_MS: Long = 24L * 60L * 60L * 1000L
		const val FREE_SWITCH_COOLDOWN_MS: Long = 60L * 24L * 60L * 60L * 1000L
	}
}

object EvolutionPresets {
	/** Default v0.9 evolution tree: Stages 1, 2, 3A (Strength), and 3B (Agility). */
	fun v09DefaultConfig(): EvolutionConfig =
		EvolutionConfig(
			rootNodeId = "1",
			nodes =
				mapOf(
					"1" to
						EvolutionNode(
							nodeId = "1",
							parentNodeId = null,
							stageNumber = 1,
							pathTag = null,
							requiredWorkouts = 0,
							childNodeIds = listOf("2"),
						),
					"2" to
						EvolutionNode(
							nodeId = "2",
							parentNodeId = "1",
							stageNumber = 2,
							pathTag = null,
							requiredWorkouts = 3,
							childNodeIds = listOf("3A", "3B"),
						),
					"3A" to
						EvolutionNode(
							nodeId = "3A",
							parentNodeId = "2",
							stageNumber = 3,
							pathTag = PathAffinity.STRENGTH.name,
							requiredWorkouts = 12,
							childNodeIds = emptyList(),
						),
					"3B" to
						EvolutionNode(
							nodeId = "3B",
							parentNodeId = "2",
							stageNumber = 3,
							pathTag = PathAffinity.AGILITY.name,
							requiredWorkouts = 12,
							childNodeIds = emptyList(),
						),
				),
			artGuardWorkoutThreshold = 36,
			artGuardMilestoneStage = EvolutionConfig.ART_GUARD_36_PLUS_STAGE,
		)
}

data class SessionSummary(
	val modality: WorkoutModality?,
	val isMinimumDay: Boolean = false,
	val endedAtEpochMs: Long = 0L,
)

data class UserProfileState(
	val unlockedStageNumber: Int,
	val unlockedNodeId: String,
	val activePath: String?,
	/** Derived COUNT(*) FROM sessions WHERE deleted_at IS NULL. */
	val totalWorkouts: Int,
	val stage3BannerDeferred: Boolean = false,
	val guard36PlusShown: Boolean = false,
	val lastPathSwitchEpochMs: Long? = null,
	val courtesySwitchExpiresEpochMs: Long? = null,
)

data class StyleInferenceResult(
	val selectedNodeId: String,
	val scoresByNodeId: Map<String, Double>,
	val isTieOrNeutralFallback: Boolean,
)

sealed interface EvolutionOutcome {
	data object NoChange : EvolutionOutcome

	data class LinearEvolution(
		val newNodeId: String,
		val newStageNumber: Int,
		val milestoneStage: String,
	) : EvolutionOutcome

	data class BranchEvolution(
		val inference: StyleInferenceResult,
		val newStageNumber: Int,
		val pathTag: String?,
		val milestoneStage: String,
		val courtesySwitchExpiresEpochMs: Long?,
	) : EvolutionOutcome

	/** Returned when stage3BannerDeferred is true so inference is suppressed until revealed. */
	data object DeferredBranchPending : EvolutionOutcome

	/** Returned once when crossing the v0.9 36-workout art guard while holding at 3A/3B. */
	data class ArtGuardTriggered(
		val milestoneStage: String = EvolutionConfig.ART_GUARD_36_PLUS_STAGE,
	) : EvolutionOutcome
}

sealed interface SwitchEligibility {
	data object AllowedInstantPro : SwitchEligibility

	data object AllowedCourtesy : SwitchEligibility

	data object AllowedFreeCooldownElapsed : SwitchEligibility

	data class BlockedCooldown(val nextEligibleEpochMs: Long) : SwitchEligibility

	data object NotEligibleNoBranch : SwitchEligibility
}
