package com.capyclub.app.evolution

import com.capyclub.app.model.PathAffinity
import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WorkoutModality
import kotlin.native.ObjCName

/**
 * A single node in the evolution tree.
 *
 * @property nodeId Unique identifier for this node within an [EvolutionConfig].
 * @property parentNodeId Identifier of the parent node, or `null` for the root node.
 * @property stageNumber Positive progression stage index; child nodes must have a higher stage than their parent.
 * @property pathTag Path affinity represented by this node, or `null` for pre-branch linear stages.
 * @property requiredWorkouts Cumulative workout count required to unlock this node.
 * @property childNodeIds Ordered identifiers of direct child nodes; empty for leaf nodes.
 */
@ObjCName(name = "CPYEvolutionNode", swiftName = "CPYEvolutionNode", exact = true)
data class EvolutionNode(
	val nodeId: String,
	val parentNodeId: String?,
	val stageNumber: Int,
	val pathTag: PathAffinity?,
	val requiredWorkouts: Int,
	val childNodeIds: List<String>,
)

/** Controls whether the post-branch art guard milestone can trigger at leaf nodes. */
@ObjCName(name = "CPYArtGuardPolicy", swiftName = "CPYArtGuardPolicy", exact = true)
sealed interface ArtGuardPolicy {
	/** Disables the art guard milestone check. */
	data object Disabled : ArtGuardPolicy

	/**
	 * Enables the art guard milestone check once a user reaches [thresholdWorkouts] at a leaf node.
	 *
	 * @property thresholdWorkouts Minimum cumulative workout count required to trigger the milestone.
	 * @property milestoneStage Identifier emitted in [EvolutionOutcome.ArtGuardTriggered].
	 */
	data class Enabled(val thresholdWorkouts: Int, val milestoneStage: String) : ArtGuardPolicy
}

/**
 * Configuration defining an evolution tree and path-inference weighting rules.
 *
 * @property rootNodeId Identifier of the starting node inside [nodes].
 * @property nodes All nodes belonging to the evolution tree, keyed by [EvolutionNode.nodeId].
 * @property recentWindowSize Number of most recent sessions weighted by [recentWeightMultiplier].
 * @property recentWeightMultiplier Score multiplier applied to sessions within the recent window.
 * @property artGuardPolicy Policy governing the post-branch art guard milestone check.
 */
@ObjCName(name = "CPYEvolutionConfig", swiftName = "CPYEvolutionConfig", exact = true)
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
		const val COURTESY_SWITCH_WINDOW_MS: Long = TimeConstants.DAY_MS
		const val FREE_SWITCH_COOLDOWN_MS: Long = 60L * TimeConstants.DAY_MS
	}
}

/** Built-in evolution tree configurations. */
@ObjCName(name = "CPYEvolutionPresets", swiftName = "CPYEvolutionPresets", exact = true)
object EvolutionPresets {
	/** Returns the default v0.9 3-stage evolution tree with Strength and Agility branches. */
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

/**
 * Minimal workout session snapshot used for evolution path inference.
 *
 * @property modality Logged workout modality, or `null` if unspecified (treated as neutral).
 * @property isMinimumDay Whether the session counts as a minimum-day check-in (treated as neutral).
 * @property endedAtEpochMs Completion timestamp in Unix epoch milliseconds.
 */
@ObjCName(name = "CPYSessionSummary", swiftName = "CPYSessionSummary", exact = true)
data class SessionSummary(
	val modality: WorkoutModality?,
	val isMinimumDay: Boolean = false,
	val endedAtEpochMs: Long = 0L,
)

/**
 * Snapshot of a user's evolution progression and path-switching state.
 *
 * @property unlockedStageNumber Highest unlocked evolution stage number.
 * @property unlockedNodeId Identifier of the currently unlocked [EvolutionNode].
 * @property activePath Active branch affinity, or `null` before a branch is unlocked.
 * @property totalWorkouts Cumulative logged workout count.
 * @property stage3BannerDeferred Whether the user deferred the branch-reveal prompt.
 * @property guard36PlusShown Whether the art guard milestone prompt has already been shown.
 * @property lastPathSwitchEpochMs Timestamp of the last completed path switch in Unix epoch milliseconds, or `null` if never switched.
 * @property courtesySwitchExpiresEpochMs Expiration timestamp for the one-time courtesy switch in Unix epoch milliseconds, or `null` if unavailable.
 */
@ObjCName(name = "CPYUserProfileState", swiftName = "CPYUserProfileState", exact = true)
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

/**
 * Result of scoring candidate branch nodes against a user's workout history.
 *
 * @property selectedNodeId Identifier of the chosen candidate node.
 * @property scoresByNodeId Weighted inference scores keyed by candidate [EvolutionNode.nodeId].
 * @property isTieOrNeutralFallback Whether the selection fell back to candidate ordering due to a tie or all-neutral history.
 */
@ObjCName(name = "CPYStyleInferenceResult", swiftName = "CPYStyleInferenceResult", exact = true)
data class StyleInferenceResult(
	val selectedNodeId: String,
	val scoresByNodeId: Map<String, Double>,
	val isTieOrNeutralFallback: Boolean,
)

/** Outcome produced when evaluating a user's evolution state after logging a workout. */
@ObjCName(name = "CPYEvolutionOutcome", swiftName = "CPYEvolutionOutcome", exact = true)
sealed interface EvolutionOutcome {
	/** No evolution threshold or milestone was newly reached. */
	data object NoChange : EvolutionOutcome

	/**
	 * Progression advanced along a single linear child node.
	 *
	 * @property newNodeId Identifier of the newly reached node.
	 * @property newStageNumber Stage number of [newNodeId].
	 * @property milestoneStage Milestone identifier emitted for this transition.
	 */
	data class LinearEvolution(val newNodeId: String, val newStageNumber: Int, val milestoneStage: String) :
		EvolutionOutcome

	/**
	 * Progression reached a branching stage and selected a path via style inference.
	 *
	 * @property inference Weighted scoring result used to select the branch node.
	 * @property newStageNumber Stage number of the selected branch node.
	 * @property pathTag Path affinity of the selected branch node, or `null` if untagged.
	 * @property milestoneStage Milestone identifier emitted for this transition.
	 * @property courtesySwitchExpiresEpochMs Courtesy switch window expiration in Unix epoch milliseconds, or `null` if unset.
	 */
	data class BranchEvolution(
		val inference: StyleInferenceResult,
		val newStageNumber: Int,
		val pathTag: PathAffinity?,
		val milestoneStage: String,
		val courtesySwitchExpiresEpochMs: Long?,
	) : EvolutionOutcome

	/** A branch evolution is eligible, but remains deferred until the user resumes the reveal flow. */
	data object DeferredBranchPending : EvolutionOutcome

	/**
	 * The user reached the post-branch art guard threshold at a leaf node.
	 *
	 * @property milestoneStage Milestone identifier configured on the active [ArtGuardPolicy.Enabled].
	 */
	data class ArtGuardTriggered(val milestoneStage: String = EvolutionConfig.ART_GUARD_36_PLUS_STAGE) : EvolutionOutcome
}

/** Eligibility decision for switching the user's active evolution path. */
@ObjCName(name = "CPYSwitchEligibility", swiftName = "CPYSwitchEligibility", exact = true)
sealed interface SwitchEligibility {
	/** Pro subscribers may switch immediately without cooldown. */
	data object AllowedInstantPro : SwitchEligibility

	/** Free users may switch once within the active courtesy window. */
	data object AllowedCourtesy : SwitchEligibility

	/** Free users may switch because no switch is on cooldown or the cooldown period has elapsed. */
	data object AllowedFreeCooldownElapsed : SwitchEligibility

	/**
	 * Switching is blocked until the free-tier cooldown expires.
	 *
	 * @property nextEligibleEpochMs Unix epoch timestamp in milliseconds when switching becomes eligible again.
	 */
	data class BlockedCooldown(val nextEligibleEpochMs: Long) : SwitchEligibility

	/** Switching is not applicable because the user has not unlocked a branch path yet. */
	data object NotEligibleNoBranch : SwitchEligibility
}
