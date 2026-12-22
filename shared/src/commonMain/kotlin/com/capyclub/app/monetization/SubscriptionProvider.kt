package com.capyclub.app.monetization

fun interface SubscriptionUnsubscribe {
	fun cancel()
}

/**
 * Callback-based, Swift-friendly monetization port.
 *
 * Intentionally avoids `suspend` and `Flow` so KMP-to-Swift interop remains synchronous
 * and free of SKIE/coroutines protocol bridging overhead.
 */
interface SubscriptionProvider {
	fun currentEntitlement(): EntitlementState

	fun fetchOfferings(onResult: (OfferingsResult) -> Unit)

	fun isEligibleForIntroOffer(productId: String, onResult: (Boolean) -> Unit)

	fun purchase(productId: String, onResult: (PurchaseOutcome) -> Unit)

	fun restorePurchases(onResult: (RestoreResult) -> Unit)

	fun observeEntitlements(listener: (EntitlementState) -> Unit): SubscriptionUnsubscribe
}
