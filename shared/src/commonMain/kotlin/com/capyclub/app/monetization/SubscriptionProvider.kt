package com.capyclub.app.monetization

fun interface SubscriptionUnsubscribe {
	fun cancel()
}

/**
 * Synchronous callback port; avoids `suspend`/`Flow` to keep KMP-to-Swift interop lightweight.
 */
interface SubscriptionProvider {
	fun currentEntitlement(): EntitlementState

	fun fetchOfferings(onResult: (OfferingsResult) -> Unit)

	fun isEligibleForIntroOffer(productId: String, onResult: (Boolean) -> Unit)

	fun purchase(productId: String, onResult: (PurchaseOutcome) -> Unit)

	fun restorePurchases(onResult: (RestoreResult) -> Unit)

	fun observeEntitlements(listener: (EntitlementState) -> Unit): SubscriptionUnsubscribe
}
