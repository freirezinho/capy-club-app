package com.saulabs.capyclub.model

data class CosmeticItem(
    val id: String,
    val category: CosmeticCategory,
    /** Null if not purchasable with Club Stamps. */
    val stampCost: Int?,
    /** Null if unlockable via stamps/default. */
    val requiredTier: SubscriptionTier?,
    val assetRef: CosmeticAssetRef,
    val isDefault: Boolean = false,
)
