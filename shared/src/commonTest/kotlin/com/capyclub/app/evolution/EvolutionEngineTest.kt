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
		// Given
		val modalities = WorkoutModality.entries

		// When
		val affinities = modalities.associateWith { it.inferredAffinity }

		// Then
		assertEquals(PathAffinity.STRENGTH, affinities[WorkoutModality.WEIGHTLIFTING])
		assertEquals(PathAffinity.STRENGTH, affinities[WorkoutModality.CALISTHENICS])
		assertEquals(PathAffinity.STRENGTH, affinities[WorkoutModality.CROSS_TRAINING])
		assertEquals(PathAffinity.AGILITY, affinities[WorkoutModality.RUNNING])
		assertEquals(PathAffinity.AGILITY, affinities[WorkoutModality.WALKING])
		assertEquals(PathAffinity.AGILITY, affinities[WorkoutModality.CYCLING])
		assertEquals(PathAffinity.AGILITY, affinities[WorkoutModality.SWIMMING])
		assertEquals(PathAffinity.AGILITY, affinities[WorkoutModality.YOGA])
		assertEquals(PathAffinity.AGILITY, affinities[WorkoutModality.PILATES])
		assertEquals(PathAffinity.NEUTRAL, affinities[WorkoutModality.MOBILITY])
		assertEquals(PathAffinity.NEUTRAL, affinities[WorkoutModality.OTHER])
	}

	@Test
	fun stage1WithTwoWorkoutsDoesNotEvolve() {
		// Given
		val atTwo =
			UserProfileState(
				unlockedStageNumber = 1,
				unlockedNodeId = "1",
				activePath = null,
				totalWorkouts = 2,
			)

		// When
		val outcome = engine.evaluateAfterLog(atTwo, emptyList(), config)

		// Then
		assertEquals(EvolutionOutcome.NoChange, outcome)
	}

	@Test
	fun stage1WithThreeWorkoutsEvolvesToStage2() {
		// Given
		val atThree =
			UserProfileState(
				unlockedStageNumber = 1,
				unlockedNodeId = "1",
				activePath = null,
				totalWorkouts = 3,
			)

		// When
		val outcome = engine.evaluateAfterLog(atThree, emptyList(), config)

		// Then
		assertIs<EvolutionOutcome.LinearEvolution>(outcome)
		assertEquals("2", outcome.newNodeId)
		assertEquals(2, outcome.newStageNumber)
		assertEquals("2", outcome.milestoneStage)
	}

	@Test
	fun batchClaimJumpingFromStage1To12ReachesStage3Branch() {
		// Given
		val state =
			UserProfileState(
				unlockedStageNumber = 1,
				unlockedNodeId = "1",
				activePath = null,
				totalWorkouts = 12,
			)
		val sessions = List(12) { SessionSummary(WorkoutModality.WEIGHTLIFTING) }

		// When
		val outcome = engine.evaluateAfterLog(state, sessions, config)

		// Then
		assertIs<EvolutionOutcome.BranchEvolution>(outcome)
		assertEquals("3A", outcome.inference.selectedNodeId)
		assertEquals(3, outcome.newStageNumber)
		assertEquals(PathAffinity.STRENGTH, outcome.pathTag)
	}

	@Test
	fun stage3BranchSelectsAgilityWithRecencyWeighting() {
		// Given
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

		// When
		val outcome = engine.evaluateAfterLog(state, sessions.reversed(), config)

		// Then
		assertIs<EvolutionOutcome.BranchEvolution>(outcome)
		assertEquals("3B", outcome.inference.selectedNodeId)
		assertEquals(6.0, outcome.inference.scoresByNodeId["3A"])
		assertEquals(9.0, outcome.inference.scoresByNodeId["3B"])
		assertFalse(outcome.inference.isTieOrNeutralFallback)
	}

	@Test
	fun neutralModalitiesAndMinimumDaysScoreZero() {
		// Given
		val sessions =
			List(4) { SessionSummary(WorkoutModality.MOBILITY) } +
				List(4) { SessionSummary(WorkoutModality.OTHER) } +
				List(2) { SessionSummary(null) } +
				List(2) { SessionSummary(WorkoutModality.WEIGHTLIFTING, isMinimumDay = true) }
		val candidates = listOf(config.nodes.getValue("3A"), config.nodes.getValue("3B"))

		// When
		val result = engine.inferEvolutionPath(candidates, sessions, config)

		// Then
		assertEquals(0.0, result.scoresByNodeId["3A"])
		assertEquals(0.0, result.scoresByNodeId["3B"])
		assertTrue(result.isTieOrNeutralFallback)
		assertEquals("3A", result.selectedNodeId)
	}

	@Test
	fun exactTieSetsFallbackFlag() {
		// Given
		val sessions =
			List(3) { SessionSummary(WorkoutModality.WEIGHTLIFTING) } +
				List(3) { SessionSummary(WorkoutModality.RUNNING) }
		// All 6 are in the recent window -> 3 * 1.5 = 4.5 each.
		val candidates = listOf(config.nodes.getValue("3A"), config.nodes.getValue("3B"))

		// When
		val result = engine.inferEvolutionPath(candidates, sessions, config)

		// Then
		assertEquals(4.5, result.scoresByNodeId["3A"])
		assertEquals(4.5, result.scoresByNodeId["3B"])
		assertTrue(result.isTieOrNeutralFallback)
	}

	@Test
	fun stage3DoesNotRetriggerAfterDeletion() {
		// Given
		val afterStage3Delete =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 12,
			)
		val sessions = List(12) { SessionSummary(WorkoutModality.RUNNING) }

		// When
		val outcome = engine.evaluateAfterLog(afterStage3Delete, sessions, config)

		// Then
		assertEquals(EvolutionOutcome.NoChange, outcome)
	}

	@Test
	fun stage2DoesNotRetriggerAfterDeletion() {
		// Given
		val afterStage2Delete =
			UserProfileState(
				unlockedStageNumber = 2,
				unlockedNodeId = "2",
				activePath = null,
				totalWorkouts = 3,
			)

		// When
		val outcome = engine.evaluateAfterLog(afterStage2Delete, emptyList(), config)

		// Then
		assertEquals(EvolutionOutcome.NoChange, outcome)
	}

	@Test
	fun deferredStage3At15WorkoutsSuppressesInference() {
		// Given
		val deferredAt15 =
			UserProfileState(
				unlockedStageNumber = 2,
				unlockedNodeId = "2",
				activePath = null,
				totalWorkouts = 15,
				stage3BannerDeferred = true,
			)
		val sessions = List(15) { SessionSummary(WorkoutModality.RUNNING) }

		// When
		val outcome = engine.evaluateAfterLog(deferredAt15, sessions, config)

		// Then
		assertEquals(EvolutionOutcome.DeferredBranchPending, outcome)
	}

	@Test
	fun deferredStage3At40WorkoutsSuppressesArtGuard() {
		// Given
		val deferredAt40 =
			UserProfileState(
				unlockedStageNumber = 2,
				unlockedNodeId = "2",
				activePath = null,
				totalWorkouts = 40,
				stage3BannerDeferred = true,
			)
		val sessions = List(40) { SessionSummary(WorkoutModality.RUNNING) }

		// When
		val outcome = engine.evaluateAfterLog(deferredAt40, sessions, config)

		// Then
		assertEquals(EvolutionOutcome.DeferredBranchPending, outcome)
	}

	@Test
	fun stage3At35WorkoutsDoesNotTriggerArtGuard() {
		// Given
		val at35 =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 35,
			)

		// When
		val outcome = engine.evaluateAfterLog(at35, emptyList(), config)

		// Then
		assertEquals(EvolutionOutcome.NoChange, outcome)
	}

	@Test
	fun stage3At36WorkoutsTriggersArtGuard() {
		// Given
		val at36 =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 36,
			)

		// When
		val triggered = engine.evaluateAfterLog(at36, emptyList(), config)

		// Then
		assertIs<EvolutionOutcome.ArtGuardTriggered>(triggered)
		assertEquals(EvolutionConfig.ART_GUARD_36_PLUS_STAGE, triggered.milestoneStage)
	}

	@Test
	fun artGuardAlreadyShownDoesNotRetriggerAt50Workouts() {
		// Given
		val alreadyShown =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 50,
				guard36PlusShown = true,
			)

		// When
		val outcome = engine.evaluateAfterLog(alreadyShown, emptyList(), config)

		// Then
		assertEquals(EvolutionOutcome.NoChange, outcome)
	}

	@Test
	fun lineageToRootTraversesExtendedTreeToRoot() {
		// Given
		val extendedConfig = extendedStage4Config()

		// When
		val lineage = engine.lineageToRoot("4A", extendedConfig).map { it.nodeId }

		// Then
		assertEquals(listOf("4A", "3A", "2", "1"), lineage)
	}

	@Test
	fun extendedTreeBeyondStage3EvolvesLinearlyToStage4() {
		// Given
		val extendedConfig = extendedStage4Config()
		val state =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 36,
			)

		// When
		val outcome = engine.evaluateAfterLog(state, emptyList(), extendedConfig)

		// Then
		assertIs<EvolutionOutcome.LinearEvolution>(outcome)
		assertEquals("4A", outcome.newNodeId)
		assertEquals(4, outcome.newStageNumber)
	}

	@Test
	fun lineageToRootStopsOnCycles() {
		// Given
		val cyclicConfig =
			EvolutionConfig(
				nodes =
				mapOf(
					"A" to EvolutionNode("A", "B", 1, null, 0, listOf("B")),
					"B" to EvolutionNode("B", "A", 2, null, 3, listOf("A")),
				),
			)

		// When
		val lineage = engine.lineageToRoot("A", cyclicConfig).map { it.nodeId }

		// Then
		assertEquals(listOf("A", "B"), lineage)
	}

	@Test
	fun pathSwitchBeforeBranchIsNotEligible() {
		// Given
		val now = 1_000_000_000L
		val preBranch = UserProfileState(2, "2", activePath = null, totalWorkouts = 5)

		// When
		val freeEligibility = engine.canSwitchPath(preBranch, SubscriptionTier.FREE, now)
		val proEligibility = engine.canSwitchPath(preBranch, SubscriptionTier.PRO, now)

		// Then
		assertEquals(SwitchEligibility.NotEligibleNoBranch, freeEligibility)
		assertEquals(SwitchEligibility.NotEligibleNoBranch, proEligibility)
	}

	@Test
	fun pathSwitchDuringCourtesyWindowAllowsFreeAndPro() {
		// Given
		val now = 1_000_000_000L
		val onCourtesy =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 12,
				courtesySwitchExpiresEpochMs = now + DAY_MS,
			)

		// When
		val freeEligibility = engine.canSwitchPath(onCourtesy, SubscriptionTier.FREE, now)
		val proEligibility = engine.canSwitchPath(onCourtesy, SubscriptionTier.PRO, now)

		// Then
		assertEquals(SwitchEligibility.AllowedCourtesy, freeEligibility)
		assertEquals(SwitchEligibility.AllowedInstantPro, proEligibility)
	}

	@Test
	fun pathSwitchWithinCooldownBlocksFreeAndAllowsPro() {
		// Given
		val now = 1_000_000_000L
		val afterSwitch =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 12,
				courtesySwitchExpiresEpochMs = now + DAY_MS,
				lastPathSwitchEpochMs = now,
			)
		val checkAt = now + 10L * DAY_MS

		// When
		val freeEligibility = engine.canSwitchPath(afterSwitch, SubscriptionTier.FREE, checkAt)
		val proEligibility = engine.canSwitchPath(afterSwitch, SubscriptionTier.PRO, checkAt)

		// Then
		assertIs<SwitchEligibility.BlockedCooldown>(freeEligibility)
		assertEquals(now + EvolutionConfig.FREE_SWITCH_COOLDOWN_MS, freeEligibility.nextEligibleEpochMs)
		assertEquals(SwitchEligibility.AllowedInstantPro, proEligibility)
	}

	@Test
	fun pathSwitchAfterCooldownElapsedAllowsFree() {
		// Given
		val now = 1_000_000_000L
		val afterSwitch =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 12,
				courtesySwitchExpiresEpochMs = now + DAY_MS,
				lastPathSwitchEpochMs = now,
			)

		// When
		val eligibility =
			engine.canSwitchPath(afterSwitch, SubscriptionTier.FREE, now + EvolutionConfig.FREE_SWITCH_COOLDOWN_MS)

		// Then
		assertEquals(SwitchEligibility.AllowedFreeCooldownElapsed, eligibility)
	}

	@Test
	fun pathSwitchAfterExpiredCourtesyWithoutPriorSwitchAllowsFree() {
		// Given
		val now = 1_000_000_000L
		val expiredCourtesyNoSwitch =
			UserProfileState(
				unlockedStageNumber = 3,
				unlockedNodeId = "3A",
				activePath = PathAffinity.STRENGTH,
				totalWorkouts = 12,
				courtesySwitchExpiresEpochMs = now - 1L,
			)

		// When
		val eligibility = engine.canSwitchPath(expiredCourtesyNoSwitch, SubscriptionTier.FREE, now)

		// Then
		assertEquals(SwitchEligibility.AllowedFreeCooldownElapsed, eligibility)
	}

	private fun extendedStage4Config(): EvolutionConfig {
		val extendedNodes =
			config.nodes.toMutableMap().apply {
				put("3A", getValue("3A").copy(childNodeIds = listOf("4A")))
				put(
					"4A",
					EvolutionNode(
						nodeId = "4A",
						parentNodeId = "3A",
						stageNumber = 4,
						pathTag = PathAffinity.STRENGTH,
						requiredWorkouts = 36,
						childNodeIds = emptyList(),
					),
				)
			}
		return config.copy(
			nodes = extendedNodes,
			artGuardPolicy = ArtGuardPolicy.Disabled,
		)
	}

	private companion object {
		const val DAY_MS = 24L * 60L * 60L * 1000L
	}
}
