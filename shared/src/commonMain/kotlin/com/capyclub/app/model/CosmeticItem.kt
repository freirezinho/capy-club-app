package com.capyclub.app.model

import kotlin.native.ObjCName

/**
 * Condition required for a user to unlock a cosmetic item.
 */
@ObjCName(name = "CPYCosmeticUnlockRequirement", swiftName = "CPYCosmeticUnlockRequirement", exact = true)
sealed interface CosmeticUnlockRequirement {
	/** Available to all users without spending stamps or holding a subscription. */
	data object Default : CosmeticUnlockRequirement

	/**
	 * Unlocked by spending stamps.
	 *
	 * @property cost Stamp cost required to unlock the item.
	 */
	data class Stamps(val cost: Int) : CosmeticUnlockRequirement

	/**
	 * Unlocked by an active subscription tier.
	 *
	 * @property tier Minimum subscription tier required.
	 */
	data class Tier(val tier: SubscriptionTier) : CosmeticUnlockRequirement

	/**
	 * Unlocked by both an active subscription tier and a stamp cost.
	 *
	 * @property tier Minimum subscription tier required.
	 * @property cost Stamp cost required in addition to the tier.
	 */
	data class TierAndStamps(val tier: SubscriptionTier, val cost: Int) : CosmeticUnlockRequirement
}

/**
 * Catalog entry describing a wearables or habitat cosmetic item.
 *
 * @property id Unique cosmetic item identifier.
 * @property category Slot or group the item occupies when equipped.
 * @property unlockRequirement Condition that must be met to unlock the item.
 * @property assetRef Visual asset source and per-stage anchor configuration.
 * @property isDefault Whether the item is equipped or available by default for new profiles.
 */
@ObjCName(name = "CPYCosmeticItem", swiftName = "CPYCosmeticItem", exact = true)
data class CosmeticItem(
	val id: String,
	val category: CosmeticCategory,
	val unlockRequirement: CosmeticUnlockRequirement,
	val assetRef: CosmeticAssetRef,
	val isDefault: Boolean = false,
)
