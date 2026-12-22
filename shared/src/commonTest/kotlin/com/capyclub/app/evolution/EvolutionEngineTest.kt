package com.capyclub.app.evolution

import com.capyclub.app.model.SubscriptionTier
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue

class EvolutionEngineTest {
	private val engine = DefaultEvolutionEngine()
	private val config = EvolutionPresets.v09DefaultConfig()

	@Test
	fun workoutModalityAffinityMappingsMatchTdd() {
		assertEquals(PathAffinity.STRENGTH, WorkoutModality.WEIGHTLIFTING.inferredAffinity)
		assertEquals(PathAffinity.STRENGTH, WorkoutModality.CALISTHENICS.inferredAffinity)
		assertEquals(PathAffinity.STRENGTH, WorkoutModality.CROSS_TRAINING.inferredAffinity)
		assertEquals(PathAffinity.AGILITY, WorkoutModality.RUNNING.inferredAffinity)
		assertEquals(PathAffinity.AGILITY, WorkoutModality.WALKING.inferredAffinity)
		assertEquals(PathAffinity.AGILITY, WorkoutModality.CYCLING.inferredAffinity)
		assertEquals(PathAffinity.AGILITY, WorkoutModality.SWIMMING.inferredAffinity)
		assertEquals(PathAffinity.AGILITY, WorkoutModality.YOGA.inferredAffinity)
		assertEquals(PathAffinity.AGILITY, WorkoutModality.PILATES.inferredAffinity)
		assertEquals(PathAffinity.NEUTRAL, WorkoutModality.MOBILITY.inferredAffinity)
		assertEquals(PathAffinity.NEUTRAL, WorkoutModality.OTHER.inferredAffinity)
	}

	@Test
	fun stage1ToStage2LinearProgression() {
		val atTwo =
			UserProfileState(
				unlockedStageNumber = 1,
				unlockedNodeId = "1",
				activePath = null,
				totalWorkouts = 2,
			)
		assertEquals(EvolutionOutcome.NoChange, engine.evaluateAfterLog(atTwo, emptyList(), config))

		val atThree = atTwo.copy(totalWorkouts = 3)
		val outcome = engine.evaluateAfterLog(atThree, emptyList(), config)
		assertIs<EvolutionOutcome.LinearEvolution>(outcome)
		assertEquals("2", outcome.newNodeId)
		assertEquals(2, outcome.newStageNumber)
		assertEquals("2", outcome.milestoneStage)
	}

	@Test
	fun batchClaimJumpingFromStage1To12ReachesStage3Branch() {
		val state =
			UserProfileState(
				unlockedStageNumber = 1,
				unlockedNodeId = "1",
				activePath = null,
				totalWorkouts = 12,
			)
		val sessions = List(12) { SessionSummary(WorkoutModality.WEIGHTLIFTING) }
		val outcome = engine.evaluateAfterLog(state, sessions, config)
		assertIs<EvolutionOutcome.BranchEvolution>(outcome)
		assertEquals("3A", outcome.inference.selectedNodeId)
		assertEquals(3, outcome.newStageNumber)
		assertEquals(PathAffinity.STRENGTH.name, outcome.pathTag)
	}

	@Test
	fun stage3BranchSelectsAgilityWithRecencyWeighting() {
		// First 6 Strength (6 * 1.0 = 6.0), most recent 6 Agility (6 * 1.5 = 9.0).
		val sessions =
			List(6) { index -> SessionSummary(WorkoutModality.WEIGHTLIFTING, endedAtEpochMs = index.toLong()) } +
				List(6) { index -> SessionSummary(WorkoutModality.RUNNING, endedAtEpochMs = (index + 6).toLong()) }
		val state =
			UserProfileState(
				unlockedStageNumber = 2,
				unlockedNodeId = "2",
				activePath = null,
				totalWorkouts = 12,
			)
		val outcome = engine.evaluateAfterLog(state, sessions.reversed(), config)
		assertIs<EvolutionOutcome.BranchEvolution>(outcome)
		assertEquals("3B", outcome.inference.selectedNodeId)
		assertEquals(6.0, outcome.inference.scoresByNodeId["3A"])
		assertEquals(9.0, outcome.inference.scoresByNodeId["3B"])
		assertFalse(outcome.inference.isTieOrNeutralFallback)
	}

	@Test
	fun neutralModalitiesAndMinimumDaysScoreZero() {
		val sessions =
			List(4) { SessionSummary(WorkoutModality.MOBILITY) } +
				List(4) { SessionSummary(WorkoutModality.OTHER) } +
				List(2) { SessionSummary(null) } +
				List(2) { SessionSummary(WorkoutModality.WEIGHTLIFTING, isMinimumDay = true) }
		val candidates = listOf(config.nodes.getValue("3A"), config.nodes.getValue("3B"))
		val result = engine.inferEvolutionPath(candidates, sessions, config)
		assertEquals(0.0, result.scoresByNodeId["3A"])
		assertEquals(0.0, result.scoresByNodeId["3B"])
		assertTrue(result.isTieOrNeutralFallback)
		assertEquals("3A", result.selectedNodeId)
	}

	@Test
	fun exactTieSetsFallbackFlag() {
		val sessions =
			List(3) { SessionSummary(WorkoutModality.WEIGHTLIFTING) } +
				List(3) { SessionSummary(WorkoutModality.RUNNING) }
		// All 6 are in the recent window -> 3 * 1.5 = 4.5 each.
		val candidates = listOf(config.nodes.getValue("3A"), config.nodes.getValue("3B"))
		val result = engine.inferEvolutionPath(candidates, sessions, config)
		assertEquals(4.5, result.scoresByNodeId["3A"])
		assertEquals(4.5, result.scoresByNodeId["3B"])
		assertTrue(result.isTieOrNeutralFallback)
	}

	@Test
	fun nonRetriggerGuardAfterDeletion() {
		val afterStage3Delete =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH.name,
				totalWorkouts = 12,
			)
		val sessions = List(12) { SessionSummary(WorkoutModality.RUNNING) }
		assertEquals(EvolutionOutcome.NoChange, engine.evaluateAfterLog(afterStage3Delete, sessions, config))

		val afterStage2Delete =
			UserProfileState(
				unlockedStageNumber = 2,
				unlockedNodeId = "2",
				activePath = null,
				totalWorkouts = 3,
			)
		assertEquals(EvolutionOutcome.NoChange, engine.evaluateAfterLog(afterStage2Delete, emptyList(), config))
	}

	@Test
	fun deferredStage3SuppressesInferenceAndArtGuard() {
		val deferredAt15 =
			UserProfileState(
				unlockedStageNumber = 2,
				unlockedNodeId = "2",
				activePath = null,
				totalWorkouts = 15,
				stage3BannerDeferred = true,
			)
		assertEquals(
			EvolutionOutcome.DeferredBranchPending,
			engine.evaluateAfterLog(deferredAt15, List(15) { SessionSummary(WorkoutModality.RUNNING) }, config),
		)

		val deferredAt40 = deferredAt15.copy(totalWorkouts = 40)
		assertEquals(
			EvolutionOutcome.DeferredBranchPending,
			engine.evaluateAfterLog(deferredAt40, List(40) { SessionSummary(WorkoutModality.RUNNING) }, config),
		)
	}

	@Test
	fun artGuard36PlusTriggersOnceAndHoldsMascotAtStage3() {
		val at35 =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH.name,
				totalWorkouts = 35,
			)
		assertEquals(EvolutionOutcome.NoChange, engine.evaluateAfterLog(at35, emptyList(), config))

		val at36 = at35.copy(totalWorkouts = 36)
		val triggered = engine.evaluateAfterLog(at36, emptyList(), config)
		assertIs<EvolutionOutcome.ArtGuardTriggered>(triggered)
		assertEquals(EvolutionConfig.ART_GUARD_36_PLUS_STAGE, triggered.milestoneStage)

		val alreadyShown = at36.copy(guard36PlusShown = true, totalWorkouts = 50)
		assertEquals(EvolutionOutcome.NoChange, engine.evaluateAfterLog(alreadyShown, emptyList(), config))
	}

	@Test
	fun linkedListLineageTraversalAndExtendedTreeBeyondStage3() {
		val extendedNodes =
			config.nodes.toMutableMap().apply {
				put("3A", getValue("3A").copy(childNodeIds = listOf("4A")))
				put(
					"4A",
					EvolutionNode(
						nodeId = "4A",
						parentNodeId = "3A",
						stageNumber = 4,
						pathTag = PathAffinity.STRENGTH.name,
						requiredWorkouts = 36,
						childNodeIds = emptyList(),
					),
				)
			}
		val extendedConfig =
			config.copy(
				nodes = extendedNodes,
				artGuardWorkoutThreshold = null,
			)

		assertEquals(
			listOf("4A", "3A", "2", "1"),
			engine.lineageToRoot("4A", extendedConfig).map { it.nodeId },
		)

		val state =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH.name,
				totalWorkouts = 36,
			)
		val outcome = engine.evaluateAfterLog(state, emptyList(), extendedConfig)
		assertIs<EvolutionOutcome.LinearEvolution>(outcome)
		assertEquals("4A", outcome.newNodeId)
		assertEquals(4, outcome.newStageNumber)
	}

	@Test
	fun lineageToRootStopsOnCycles() {
		val cyclicConfig =
			EvolutionConfig(
				nodes =
					mapOf(
						"A" to EvolutionNode("A", "B", 1, null, 0, listOf("B")),
						"B" to EvolutionNode("B", "A", 2, null, 3, listOf("A")),
					),
			)
		assertEquals(listOf("A", "B"), engine.lineageToRoot("A", cyclicConfig).map { it.nodeId })
	}

	@Test
	fun pathSwitchEligibilityRules() {
		val dayMs = 24L * 60L * 60L * 1000L
		val now = 1_000_000_000L

		val preBranch = UserProfileState(2, "2", activePath = null, totalWorkouts = 5)
		assertEquals(SwitchEligibility.NotEligibleNoBranch, engine.canSwitchPath(preBranch, SubscriptionTier.FREE, now))
		assertEquals(SwitchEligibility.NotEligibleNoBranch, engine.canSwitchPath(preBranch, SubscriptionTier.PRO, now))

		val onCourtesy =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH.name,
				totalWorkouts = 12,
				courtesySwitchExpiresEpochMs = now + dayMs,
			)
		assertEquals(SwitchEligibility.AllowedCourtesy, engine.canSwitchPath(onCourtesy, SubscriptionTier.FREE, now))
		assertEquals(SwitchEligibility.AllowedInstantPro, engine.canSwitchPath(onCourtesy, SubscriptionTier.PRO, now))

		val afterSwitch = onCourtesy.copy(lastPathSwitchEpochMs = now)
		val blocked = engine.canSwitchPath(afterSwitch, SubscriptionTier.FREE, now + 10L * dayMs)
		assertIs<SwitchEligibility.BlockedCooldown>(blocked)
		assertEquals(now + EvolutionConfig.FREE_SWITCH_COOLDOWN_MS, blocked.nextEligibleEpochMs)
		assertEquals(
			SwitchEligibility.AllowedInstantPro,
			engine.canSwitchPath(afterSwitch, SubscriptionTier.PRO, now + 10L * dayMs),
		)

		assertEquals(
			SwitchEligibility.AllowedFreeCooldownElapsed,
			engine.canSwitchPath(afterSwitch, SubscriptionTier.FREE, now + EvolutionConfig.FREE_SWITCH_COOLDOWN_MS),
		)

		val expiredCourtesyNoSwitch = onCourtesy.copy(courtesySwitchExpiresEpochMs = now - 1L)
		assertEquals(
			SwitchEligibility.AllowedFreeCooldownElapsed,
			engine.canSwitchPath(expiredCourtesyNoSwitch, SubscriptionTier.FREE, now),
		)
	}
}
