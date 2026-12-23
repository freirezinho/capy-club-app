package com.capyclub.app.model

sealed interface CosmeticUnlockRequirement {
	data object Default : CosmeticUnlockRequirement
	data class Stamps(val cost: Int) : CosmeticUnlockRequirement
	data class Tier(val tier: SubscriptionTier) : CosmeticUnlockRequirement
	data class TierAndStamps(val tier: SubscriptionTier, val cost: Int) : CosmeticUnlockRequirement
}

data class CosmeticItem(
	val id: String,
	val category: CosmeticCategory,
	val unlockRequirement: CosmeticUnlockRequirement,
	val assetRef: CosmeticAssetRef,
	val isDefault: Boolean = false,
)
