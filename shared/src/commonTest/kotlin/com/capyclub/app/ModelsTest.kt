package com.capyclub.app

import com.capyclub.app.db.DatabaseConfig
import com.capyclub.app.model.CosmeticAssetRef
import com.capyclub.app.model.CosmeticAssetSource
import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.CosmeticItem
import com.capyclub.app.model.CosmeticUnlockRequirement
import com.capyclub.app.model.StageAnchor
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WorkoutModality
import kotlin.test.Test
import kotlin.test.assertEquals

class ModelsTest {
	@Test
	fun stageAnchorDefaults() {
		val stageId = "3A"

		val anchor = StageAnchor(stageId = stageId, offsetX = 1.5, offsetY = -2.0)

		assertEquals(1.0, anchor.scale)
		assertEquals(0.0, anchor.rotationDeg)
		assertEquals(1, anchor.zIndex)
	}

	@Test
	fun assetRefDefaultsToNoAnchors() {
		val source = CosmeticAssetSource.Bundled("hat_png")

		val ref = CosmeticAssetRef("hat", source = source)

		assertEquals(emptyMap(), ref.anchorsByStageId)
		assertEquals(source, ref.source)
	}

	@Test
	fun cosmeticItemEntitlementIsIndependentOfStampCost() {
		val ref = CosmeticAssetRef("sunset", source = CosmeticAssetSource.Bundled("sunset"))
		val requirement = CosmeticUnlockRequirement.TierAndStamps(tier = SubscriptionTier.PRO, cost = 10)

		val item =
			CosmeticItem(
				"sunset",
				CosmeticCategory.SCENE,
				unlockRequirement = requirement,
				assetRef = ref,
			)

		assertEquals(requirement, item.unlockRequirement)
		assertEquals(false, item.isDefault)
	}

	@Test
	fun tiersAndCategoriesMatchTdd() {
		val expectedTiers = listOf("FREE", "PRO")
		val expectedCategories = listOf("HEAD", "SCENE", "WIDGET_FRAME", "CARD_THEME")

		val actualTiers = SubscriptionTier.entries.map { it.name }
		val actualCategories = CosmeticCategory.entries.map { it.name }

		assertEquals(expectedTiers, actualTiers)
		assertEquals(expectedCategories, actualCategories)
	}

	@Test
	fun databaseConfigMatchesTdd() {
		val expectedPragmas = listOf("PRAGMA journal_mode = WAL", "PRAGMA busy_timeout = 5000")

		val actualPragmas = DatabaseConfig.pragmaStatements

		assertEquals(expectedPragmas, actualPragmas)
	}

	@Test
	fun workoutModalityFromWireNameParsesValidAndFallsBackToOther() {
		val inputs = listOf("running", " WEIGHTLIFTING ", "YOGA", "unknown_sport", "")

		val parsed = inputs.map(WorkoutModality::fromWireName)

		assertEquals(
			listOf(
				WorkoutModality.RUNNING,
				WorkoutModality.WEIGHTLIFTING,
				WorkoutModality.YOGA,
				WorkoutModality.OTHER,
				WorkoutModality.OTHER,
			),
			parsed,
		)
	}

	@Test
	fun timeConstantsMatchExpectedMillis() {
		val expected = listOf(1_000L, 60_000L, 3_600_000L, 86_400_000L)

		val actual = listOf(
			TimeConstants.MILLIS_PER_SECOND,
			TimeConstants.MILLIS_PER_MINUTE,
			TimeConstants.MILLIS_PER_HOUR,
			TimeConstants.DAY_MS,
		)

		assertEquals(expected, actual)
	}

	@Test
	fun subscriptionTierSatisfiesRespectsRankOrdering() {
		val pairs = listOf(
			SubscriptionTier.FREE to SubscriptionTier.FREE,
			SubscriptionTier.FREE to SubscriptionTier.PRO,
			SubscriptionTier.PRO to SubscriptionTier.FREE,
			SubscriptionTier.PRO to SubscriptionTier.PRO,
		)

		val results = pairs.map { (actual, required) -> actual.satisfies(required) }

		assertEquals(listOf(true, false, true, true), results)
	}
}
