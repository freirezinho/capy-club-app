package com.capyclub.app.model

import kotlin.native.ObjCName

/**
 * User subscription tiers ordered by entitlement [rank].
 *
 * @property rank Monotonic entitlement level used to compare tier access.
 */
@ObjCName(name = "CPYSubscriptionTier", swiftName = "CPYSubscriptionTier", exact = true)
enum class SubscriptionTier(val rank: Int) {
	FREE(rank = 0),
	PRO(rank = 1),
	;

	/** Returns `true` when this tier meets or exceeds [required]. */
	fun satisfies(required: SubscriptionTier): Boolean = rank >= required.rank
}
