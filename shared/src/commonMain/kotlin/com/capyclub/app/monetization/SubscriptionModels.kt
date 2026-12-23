package com.capyclub.app.monetization

import com.capyclub.app.model.SubscriptionTier

enum class PlanType(val precedence: Int) {
	MONTHLY(precedence = 1),
	ANNUAL(precedence = 2),
	LIFETIME(precedence = 3),
}

data class SubscriptionOffering(
	val productId: String,
	val planType: PlanType,
	val formattedPrice: String,
	val priceDecimal: Double,
	val currencyCode: String,
	val introOfferDays: Int? = null,
)

sealed interface EntitlementState {
	val tier: SubscriptionTier
	val hasProAccess: Boolean
		get() = this is Pro

	data object Free : EntitlementState {
		override val tier: SubscriptionTier = SubscriptionTier.FREE
	}

	data class Pro(val plan: PlanType, val expirationEpochMs: Long? = null) : EntitlementState {
		override val tier: SubscriptionTier = SubscriptionTier.PRO
	}
}

data class EntitlementRecord(
	val productId: String,
	val planType: PlanType,
	val expirationEpochMs: Long? = null,
	val revocationEpochMs: Long? = null,
	val isInGracePeriod: Boolean = false,
)

sealed interface OfferingsResult {
	data class Success(val offerings: List<SubscriptionOffering>) : OfferingsResult

	data class Failure(val reason: String) : OfferingsResult
}

sealed interface RestoreResult {
	data class Success(val entitlement: EntitlementState) : RestoreResult

	data class Failure(val reason: String) : RestoreResult
}

sealed interface PurchaseOutcome {
	data class Success(val entitlement: EntitlementState) : PurchaseOutcome

	data object Cancelled : PurchaseOutcome

	data object PendingApproval : PurchaseOutcome

	data class Failure(val reason: String) : PurchaseOutcome
}
