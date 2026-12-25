package com.capyclub.app.evolution

import com.capyclub.app.model.PathAffinity
import com.capyclub.app.model.SubscriptionTier
import kotlin.native.ObjCName

/** Pure domain engine for evolution progression, branch inference, and path-switch eligibility. */
@ObjCName(name = "CPYEvolutionEngine", swiftName = "CPYEvolutionEngine", exact = true)
interface EvolutionEngine {
	/** Evaluates whether [currentState] advances through [config] or triggers an art guard milestone. */
	fun evaluateAfterLog(
		currentState: UserProfileState,
		recentSessions: List<SessionSummary>,
		config: EvolutionConfig,
	): EvolutionOutcome

	/**
	 * Scores non-empty [candidateNodes] against [sessions] using the recency rules in [config].
	 *
	 * Ties and all-neutral histories fall back to the first candidate in [candidateNodes].
	 */
	fun inferEvolutionPath(
		candidateNodes: List<EvolutionNode>,
		sessions: List<SessionSummary>,
		config: EvolutionConfig,
	): StyleInferenceResult

	/** Evaluates whether a user with [currentState] and [tier] may switch paths at [nowEpochMs]. */
	fun canSwitchPath(currentState: UserProfileState, tier: SubscriptionTier, nowEpochMs: Long): SwitchEligibility
}

/** Default stateless implementation of [EvolutionEngine]. */
@ObjCName(name = "CPYDefaultEvolutionEngine", swiftName = "CPYDefaultEvolutionEngine", exact = true)
class DefaultEvolutionEngine : EvolutionEngine {
	override fun evaluateAfterLog(
		currentState: UserProfileState,
		recentSessions: List<SessionSummary>,
		config: EvolutionConfig,
	): EvolutionOutcome {
		val currentNode = config.nodes[currentState.unlockedNodeId] ?: return EvolutionOutcome.NoChange
		val reachableOutcome = walkForward(currentNode, currentState, recentSessions, config)
		if (reachableOutcome != EvolutionOutcome.NoChange) {
			return reachableOutcome
		}

		val artGuard = config.artGuardPolicy
		if (
			artGuard is ArtGuardPolicy.Enabled &&
			currentNode.childNodeIds.isEmpty() &&
			currentState.totalWorkouts >= artGuard.thresholdWorkouts &&
			!currentState.guard36PlusShown &&
			!currentState.stage3BannerDeferred
		) {
			return EvolutionOutcome.ArtGuardTriggered(milestoneStage = artGuard.milestoneStage)
		}

		return EvolutionOutcome.NoChange
	}

	override fun inferEvolutionPath(
		candidateNodes: List<EvolutionNode>,
		sessions: List<SessionSummary>,
		config: EvolutionConfig,
	): StyleInferenceResult {
		require(candidateNodes.isNotEmpty()) { "candidateNodes must not be empty" }

		val orderedSessions =
			if (sessions.any { it.endedAtEpochMs != sessions.first().endedAtEpochMs }) {
				sessions.sortedBy { it.endedAtEpochMs }
			} else {
				sessions
			}

		val scores = candidateNodes.associate { it.nodeId to 0.0 }.toMutableMap()
		val recentStartIndex = (orderedSessions.size - config.recentWindowSize).coerceAtLeast(0)

		orderedSessions.forEachIndexed { index, session ->
			val affinity =
				if (session.isMinimumDay || session.modality == null) {
					PathAffinity.NEUTRAL
				} else {
					session.modality.inferredAffinity
				}
			if (affinity == PathAffinity.NEUTRAL) {
				return@forEachIndexed
			}
			val weight = if (index >= recentStartIndex) config.recentWeightMultiplier else 1.0
			candidateNodes
				.filter { it.pathTag == affinity }
				.forEach { candidate ->
					scores[candidate.nodeId] = (scores[candidate.nodeId] ?: 0.0) + weight
				}
		}

		val maxScore = scores.values.max()
		val leaders = candidateNodes.filter { scores[it.nodeId] == maxScore }
		val isTieOrNeutral = maxScore == 0.0 || leaders.size > 1
		return StyleInferenceResult(
			selectedNodeId = leaders.first().nodeId,
			scoresByNodeId = scores.toMap(),
			isTieOrNeutralFallback = isTieOrNeutral,
		)
	}

	override fun canSwitchPath(
		currentState: UserProfileState,
		tier: SubscriptionTier,
		nowEpochMs: Long,
	): SwitchEligibility {
		if (currentState.activePath == null) {
			return SwitchEligibility.NotEligibleNoBranch
		}
		if (tier == SubscriptionTier.PRO) {
			return SwitchEligibility.AllowedInstantPro
		}

		val courtesyExpires = currentState.courtesySwitchExpiresEpochMs
		if (
			currentState.lastPathSwitchEpochMs == null &&
			courtesyExpires != null &&
			nowEpochMs <= courtesyExpires
		) {
			return SwitchEligibility.AllowedCourtesy
		}

		val lastSwitch = currentState.lastPathSwitchEpochMs
			?: return SwitchEligibility.AllowedFreeCooldownElapsed
		val nextEligible = lastSwitch + EvolutionConfig.FREE_SWITCH_COOLDOWN_MS
		return if (nowEpochMs >= nextEligible) {
			SwitchEligibility.AllowedFreeCooldownElapsed
		} else {
			SwitchEligibility.BlockedCooldown(nextEligibleEpochMs = nextEligible)
		}
	}

	/** Returns the ancestry chain from [nodeId] up to the root in [config], guarding against cycles. */
	fun lineageToRoot(nodeId: String, config: EvolutionConfig): List<EvolutionNode> {
		val visited = mutableSetOf<String>()
		val chain = mutableListOf<EvolutionNode>()
		var cursor = nodeId
		while (visited.add(cursor)) {
			val node = config.nodes[cursor] ?: break
			chain.add(node)
			val parent = node.parentNodeId ?: break
			cursor = parent
		}
		return chain
	}

	private fun walkForward(
		startNode: EvolutionNode,
		currentState: UserProfileState,
		recentSessions: List<SessionSummary>,
		config: EvolutionConfig,
	): EvolutionOutcome {
		var node = startNode
		var latestLinear: EvolutionNode? = null

		while (node.childNodeIds.isNotEmpty()) {
			val children = node.childNodeIds.mapNotNull { config.nodes[it] }
			if (children.isEmpty()) break

			if (children.size == 1) {
				val next = children.first()
				val qualifies =
					currentState.totalWorkouts >= next.requiredWorkouts &&
						next.stageNumber > currentState.unlockedStageNumber
				if (!qualifies) break
				latestLinear = next
				node = next
			} else {
				val qualifies =
					children.any {
						currentState.totalWorkouts >= it.requiredWorkouts &&
							it.stageNumber > currentState.unlockedStageNumber
					}
				if (!qualifies) break

				if (currentState.stage3BannerDeferred) {
					return EvolutionOutcome.DeferredBranchPending
				}

				val eligibleChildren =
					children.filter {
						currentState.totalWorkouts >= it.requiredWorkouts &&
							it.stageNumber > currentState.unlockedStageNumber
					}
				val inference = inferEvolutionPath(eligibleChildren, recentSessions, config)
				val chosen = config.nodes[inference.selectedNodeId] ?: eligibleChildren.first()
				return EvolutionOutcome.BranchEvolution(
					inference = inference,
					newStageNumber = chosen.stageNumber,
					pathTag = chosen.pathTag,
					milestoneStage = chosen.nodeId,
					courtesySwitchExpiresEpochMs = null,
				)
			}
		}

		return if (latestLinear != null) {
			EvolutionOutcome.LinearEvolution(
				newNodeId = latestLinear.nodeId,
				newStageNumber = latestLinear.stageNumber,
				milestoneStage = latestLinear.nodeId,
			)
		} else {
			EvolutionOutcome.NoChange
		}
	}
}
