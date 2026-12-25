package com.capyclub.app.monetization

import kotlin.native.ObjCName

/** Cancellation handle returned by [SubscriptionProvider.observeEntitlements]. */
@ObjCName(name = "CPYSubscriptionUnsubscribe", swiftName = "CPYSubscriptionUnsubscribe", exact = true)
fun interface SubscriptionUnsubscribe {
	/** Unsubscribes the associated listener from further entitlement updates. */
	fun cancel()
}

/**
 * Synchronous callback port; avoids `suspend`/`Flow` to keep KMP-to-Swift interop lightweight.
 */
@ObjCName(name = "CPYSubscriptionProvider", swiftName = "CPYSubscriptionProvider", exact = true)
interface SubscriptionProvider {
	/** Returns the latest known entitlement state without performing I/O. */
	fun currentEntitlement(): EntitlementState

	/** Loads storefront offerings and delivers the result to [onResult]. */
	fun fetchOfferings(onResult: (OfferingsResult) -> Unit)

	/** Checks introductory offer eligibility for [productId] and delivers the result to [onResult]. */
	fun isEligibleForIntroOffer(productId: String, onResult: (Boolean) -> Unit)

	/** Initiates a purchase for [productId] and delivers the outcome to [onResult]. */
	fun purchase(productId: String, onResult: (PurchaseOutcome) -> Unit)

	/** Restores prior purchases and delivers the resolved result to [onResult]. */
	fun restorePurchases(onResult: (RestoreResult) -> Unit)

	/** Subscribes [listener] to entitlement state changes, emitting the current state immediately. */
	fun observeEntitlements(listener: (EntitlementState) -> Unit): SubscriptionUnsubscribe
}
