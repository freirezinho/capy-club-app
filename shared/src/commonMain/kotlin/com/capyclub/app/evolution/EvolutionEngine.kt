package com.capyclub.app.evolution

import com.capyclub.app.model.SubscriptionTier

interface EvolutionEngine {
	fun evaluateAfterLog(
		currentState: UserProfileState,
		recentSessions: List<SessionSummary>,
		config: EvolutionConfig,
	): EvolutionOutcome

	fun inferEvolutionPath(
		candidateNodes: List<EvolutionNode>,
		sessions: List<SessionSummary>,
		config: EvolutionConfig,
	): StyleInferenceResult

	fun canSwitchPath(
		currentState: UserProfileState,
		tier: SubscriptionTier,
		nowEpochMs: Long,
	): SwitchEligibility
}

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

		// Art guard applies only once the user is on a leaf node in the active config and hasn't deferred Stage 3.
		val threshold = config.artGuardWorkoutThreshold
		if (
			currentNode.childNodeIds.isEmpty() &&
			threshold != null &&
			currentState.totalWorkouts >= threshold &&
			!currentState.guard36PlusShown &&
			!currentState.stage3BannerDeferred
		) {
			return EvolutionOutcome.ArtGuardTriggered(milestoneStage = config.artGuardMilestoneStage)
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
				.filter { it.pathTag == affinity.name }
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

	/** Walks from [nodeId] back to the root following [EvolutionNode.parentNodeId] (cycle-safe). */
	fun lineageToRoot(
		nodeId: String,
		config: EvolutionConfig,
	): List<EvolutionNode> {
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
