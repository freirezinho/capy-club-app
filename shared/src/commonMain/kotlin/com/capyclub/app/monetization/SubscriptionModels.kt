package com.capyclub.app.monetization

import com.capyclub.app.model.SubscriptionTier

/**
 * Billing plan tiers ordered by ascending entitlement priority.
 *
 * @property precedence Numeric tie-break weight; higher values win when multiple entitlements are active.
 */
enum class PlanType(val precedence: Int) {
	/** Monthly auto-renewing subscription. */
	MONTHLY(precedence = 1),

	/** Annual auto-renewing subscription. */
	ANNUAL(precedence = 2),

	/** Non-expiring one-time unlock. */
	LIFETIME(precedence = 3),
}

/**
 * Storefront offering presented on the paywall.
 *
 * @property productId Store product identifier.
 * @property planType Billing plan mapped from [productId].
 * @property formattedPrice Locale-formatted display price string.
 * @property priceDecimal Raw numeric price in major currency units.
 * @property currencyCode ISO 4217 currency code for [priceDecimal].
 * @property introOfferDays Length of an eligible free trial in days, or `null` when unavailable.
 */
data class SubscriptionOffering(
	val productId: String,
	val planType: PlanType,
	val formattedPrice: String,
	val priceDecimal: Double,
	val currencyCode: String,
	val introOfferDays: Int? = null,
)

/** Resolved subscription entitlement exposed to the domain and UI layers. */
sealed interface EntitlementState {
	/** Subscription tier corresponding to this state. */
	val tier: SubscriptionTier

	/** Whether this state grants Pro feature access. */
	val hasProAccess: Boolean
		get() = this is Pro

	/** No active Pro entitlement. */
	data object Free : EntitlementState {
		override val tier: SubscriptionTier = SubscriptionTier.FREE
	}

	/**
	 * Active Pro entitlement.
	 *
	 * @property plan Winning active plan type.
	 * @property expirationEpochMs Expiration timestamp in Unix epoch milliseconds, or `null` for non-expiring access.
	 */
	data class Pro(val plan: PlanType, val expirationEpochMs: Long? = null) : EntitlementState {
		override val tier: SubscriptionTier = SubscriptionTier.PRO
	}
}

/**
 * Normalized transaction snapshot consumed by [EntitlementResolver].
 *
 * @property productId Store product identifier.
 * @property planType Billing plan mapped from [productId].
 * @property expirationEpochMs Expiration timestamp in Unix epoch milliseconds, or `null` when non-expiring.
 * @property revocationEpochMs Revocation/refund timestamp in Unix epoch milliseconds; non-null invalidates the record.
 * @property isInGracePeriod Whether the subscription remains active under a billing grace period.
 */
data class EntitlementRecord(
	val productId: String,
	val planType: PlanType,
	val expirationEpochMs: Long? = null,
	val revocationEpochMs: Long? = null,
	val isInGracePeriod: Boolean = false,
)

/** Result of fetching storefront offerings. */
sealed interface OfferingsResult {
	/**
	 * Offerings loaded successfully.
	 *
	 * @property offerings Available storefront offerings.
	 */
	data class Success(val offerings: List<SubscriptionOffering>) : OfferingsResult

	/**
	 * Offerings request failed.
	 *
	 * @property reason Human-readable failure description.
	 */
	data class Failure(val reason: String) : OfferingsResult
}

/** Result of an explicit purchase restoration request. */
sealed interface RestoreResult {
	/**
	 * Restoration completed.
	 *
	 * @property entitlement Resolved entitlement state after synchronization.
	 */
	data class Success(val entitlement: EntitlementState) : RestoreResult

	/**
	 * Restoration failed.
	 *
	 * @property reason Human-readable failure description.
	 */
	data class Failure(val reason: String) : RestoreResult
}

/** Outcome of initiating a purchase flow. */
sealed interface PurchaseOutcome {
	/**
	 * Purchase verified and entitlements refreshed.
	 *
	 * @property entitlement Updated entitlement state after the purchase.
	 */
	data class Success(val entitlement: EntitlementState) : PurchaseOutcome

	/** User dismissed or cancelled the purchase flow. */
	data object Cancelled : PurchaseOutcome

	/** Purchase is awaiting external approval (for example, Ask to Buy). */
	data object PendingApproval : PurchaseOutcome

	/**
	 * Purchase failed or could not be verified.
	 *
	 * @property reason Human-readable failure description.
	 */
	data class Failure(val reason: String) : PurchaseOutcome
}
