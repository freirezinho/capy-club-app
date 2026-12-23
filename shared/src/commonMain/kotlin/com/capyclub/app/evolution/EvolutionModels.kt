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
	val nodeId: String,
	val parentNodeId: String?,
	val stageNumber: Int,
	val pathTag: PathAffinity?,
	val requiredWorkouts: Int,
	val childNodeIds: List<String>,
)

sealed interface ArtGuardPolicy {
	data object Disabled : ArtGuardPolicy

	data class Enabled(val thresholdWorkouts: Int, val milestoneStage: String) : ArtGuardPolicy
}

data class EvolutionConfig(
	val rootNodeId: String = "1",
	val nodes: Map<String, EvolutionNode>,
	val recentWindowSize: Int = 6,
	val recentWeightMultiplier: Double = 1.5,
	val artGuardPolicy: ArtGuardPolicy =
		ArtGuardPolicy.Enabled(
			thresholdWorkouts = 36,
			milestoneStage = ART_GUARD_36_PLUS_STAGE,
		),
) {
	companion object {
		const val ART_GUARD_36_PLUS_STAGE: String = "36_plus_guard"
		const val COURTESY_SWITCH_WINDOW_MS: Long = 24L * 60L * 60L * 1000L
		const val FREE_SWITCH_COOLDOWN_MS: Long = 60L * 24L * 60L * 60L * 1000L
	}
}

object EvolutionPresets {
	fun v09DefaultConfig(): EvolutionConfig = EvolutionConfig(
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
					pathTag = PathAffinity.STRENGTH,
					requiredWorkouts = 12,
					childNodeIds = emptyList(),
				),
			"3B" to
				EvolutionNode(
					nodeId = "3B",
					parentNodeId = "2",
					stageNumber = 3,
					pathTag = PathAffinity.AGILITY,
					requiredWorkouts = 12,
					childNodeIds = emptyList(),
				),
		),
		artGuardPolicy =
		ArtGuardPolicy.Enabled(
			thresholdWorkouts = 36,
			milestoneStage = EvolutionConfig.ART_GUARD_36_PLUS_STAGE,
		),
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
	val activePath: PathAffinity?,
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

	data class LinearEvolution(val newNodeId: String, val newStageNumber: Int, val milestoneStage: String) :
		EvolutionOutcome

	data class BranchEvolution(
		val inference: StyleInferenceResult,
		val newStageNumber: Int,
		val pathTag: PathAffinity?,
		val milestoneStage: String,
		val courtesySwitchExpiresEpochMs: Long?,
	) : EvolutionOutcome

	data object DeferredBranchPending : EvolutionOutcome

	data class ArtGuardTriggered(val milestoneStage: String = EvolutionConfig.ART_GUARD_36_PLUS_STAGE) : EvolutionOutcome
}

sealed interface SwitchEligibility {
	data object AllowedInstantPro : SwitchEligibility

	data object AllowedCourtesy : SwitchEligibility

	data object AllowedFreeCooldownElapsed : SwitchEligibility

	data class BlockedCooldown(val nextEligibleEpochMs: Long) : SwitchEligibility

	data object NotEligibleNoBranch : SwitchEligibility
}
