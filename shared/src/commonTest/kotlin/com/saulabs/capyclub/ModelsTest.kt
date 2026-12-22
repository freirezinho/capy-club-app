package com.saulabs.capyclub

import com.saulabs.capyclub.db.DatabaseConfig
import com.saulabs.capyclub.model.CosmeticAssetRef
import com.saulabs.capyclub.model.CosmeticCategory
import com.saulabs.capyclub.model.CosmeticItem
import com.saulabs.capyclub.model.StageAnchor
import com.saulabs.capyclub.model.SubscriptionTier
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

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
        val ref = CosmeticAssetRef("hat", bundledResourceName = "hat_png", cachedAppGroupRelPath = null)
        assertEquals(emptyMap(), ref.anchorsByStageId)
        assertNull(ref.cachedAppGroupRelPath)
    }

    @Test
    fun cosmeticItemEntitlementIsIndependentOfStampCost() {
        val ref = CosmeticAssetRef("sunset", "sunset", null)
        val item =
            CosmeticItem(
                "sunset",
                CosmeticCategory.SCENE,
                stampCost = 10,
                requiredTier = SubscriptionTier.PRO,
                assetRef = ref,
            )
        assertEquals(10, item.stampCost)
        assertEquals(SubscriptionTier.PRO, item.requiredTier)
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
