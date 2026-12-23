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
		val anchor = StageAnchor(stageId = "3A", offsetX = 1.5, offsetY = -2.0)
		assertEquals(1.0, anchor.scale)
		assertEquals(0.0, anchor.rotationDeg)
		assertEquals(1, anchor.zIndex)
	}

	@Test
	fun assetRefDefaultsToNoAnchors() {
		val ref = CosmeticAssetRef("hat", source = CosmeticAssetSource.Bundled("hat_png"))
		assertEquals(emptyMap(), ref.anchorsByStageId)
		assertEquals(CosmeticAssetSource.Bundled("hat_png"), ref.source)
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
		assertEquals(listOf("FREE", "PRO"), SubscriptionTier.entries.map { it.name })
		assertEquals(
			listOf("HEAD", "SCENE", "WIDGET_FRAME", "CARD_THEME"),
			CosmeticCategory.entries.map { it.name },
		)
	}

	@Test
	fun databaseConfigMatchesTdd() {
		assertEquals(
			listOf("PRAGMA journal_mode = WAL", "PRAGMA busy_timeout = 5000"),
			DatabaseConfig.pragmaStatements,
		)
	}
}
