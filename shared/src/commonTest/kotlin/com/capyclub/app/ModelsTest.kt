package com.capyclub.app

import com.capyclub.app.db.DatabaseConfig
import com.capyclub.app.model.CosmeticAssetRef
import com.capyclub.app.model.CosmeticAssetSource
import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.CosmeticItem
import com.capyclub.app.model.CosmeticUnlockRequirement
import com.capyclub.app.model.StageAnchor
import com.capyclub.app.model.SubscriptionTier
import kotlin.test.Test
import kotlin.test.assertEquals

class ModelsTest {
	@Test
	fun stageAnchorDefaults() {
		// Given
		val stageId = "3A"

		// When
		val anchor = StageAnchor(stageId = stageId, offsetX = 1.5, offsetY = -2.0)

		// Then
		assertEquals(1.0, anchor.scale)
		assertEquals(0.0, anchor.rotationDeg)
		assertEquals(1, anchor.zIndex)
	}

	@Test
	fun assetRefDefaultsToNoAnchors() {
		// Given
		val source = CosmeticAssetSource.Bundled("hat_png")

		// When
		val ref = CosmeticAssetRef("hat", source = source)

		// Then
		assertEquals(emptyMap(), ref.anchorsByStageId)
		assertEquals(source, ref.source)
	}

	@Test
	fun cosmeticItemEntitlementIsIndependentOfStampCost() {
		// Given
		val ref = CosmeticAssetRef("sunset", source = CosmeticAssetSource.Bundled("sunset"))
		val requirement = CosmeticUnlockRequirement.TierAndStamps(tier = SubscriptionTier.PRO, cost = 10)

		// When
		val item =
			CosmeticItem(
				"sunset",
				CosmeticCategory.SCENE,
				unlockRequirement = requirement,
				assetRef = ref,
			)

		// Then
		assertEquals(requirement, item.unlockRequirement)
		assertEquals(false, item.isDefault)
	}

	@Test
	fun tiersAndCategoriesMatchTdd() {
		// Given
		val expectedTiers = listOf("FREE", "PRO")
		val expectedCategories = listOf("HEAD", "SCENE", "WIDGET_FRAME", "CARD_THEME")

		// When
		val actualTiers = SubscriptionTier.entries.map { it.name }
		val actualCategories = CosmeticCategory.entries.map { it.name }

		// Then
		assertEquals(expectedTiers, actualTiers)
		assertEquals(expectedCategories, actualCategories)
	}

	@Test
	fun databaseConfigMatchesTdd() {
		// Given
		val expectedPragmas = listOf("PRAGMA journal_mode = WAL", "PRAGMA busy_timeout = 5000")

		// When
		val actualPragmas = DatabaseConfig.pragmaStatements

		// Then
		assertEquals(expectedPragmas, actualPragmas)
	}
}
