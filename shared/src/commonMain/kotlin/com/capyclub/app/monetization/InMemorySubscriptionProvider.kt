package com.capyclub.app.monetization

import kotlin.native.ObjCName

/**
 * In-memory [SubscriptionProvider] test double supporting deterministic overrides and observer notifications.
 *
 * @param initialOfferings Offerings returned by [fetchOfferings] until overridden.
 * @param initialEntitlement Initial entitlement state emitted to subscribers.
 * @param introOfferEligibility Per-product intro offer eligibility flags; unlisted products default to `false`.
 */
@ObjCName(name = "CPYInMemorySubscriptionProvider", swiftName = "CPYInMemorySubscriptionProvider", exact = true)
class InMemorySubscriptionProvider(
	initialOfferings: List<SubscriptionOffering> = emptyList(),
	initialEntitlement: EntitlementState = EntitlementState.Free,
	private val introOfferEligibility: Map<String, Boolean> = emptyMap(),
) : SubscriptionProvider {
	private var offeringsResult: OfferingsResult = OfferingsResult.Success(initialOfferings)
	private var entitlement: EntitlementState = initialEntitlement
	private var nextPurchaseOutcome: PurchaseOutcome? = null
	private var nextRestoreResult: RestoreResult? = null
	private val listeners = mutableListOf<(EntitlementState) -> Unit>()

	override fun currentEntitlement(): EntitlementState = entitlement

	override fun fetchOfferings(onResult: (OfferingsResult) -> Unit) {
		onResult(offeringsResult)
	}

	override fun isEligibleForIntroOffer(productId: String, onResult: (Boolean) -> Unit) {
		onResult(introOfferEligibility[productId] ?: false)
	}

	override fun purchase(productId: String, onResult: (PurchaseOutcome) -> Unit) {
		val overrideOutcome = nextPurchaseOutcome
		nextPurchaseOutcome = null
		if (overrideOutcome != null) {
			if (overrideOutcome is PurchaseOutcome.Success) {
				updateEntitlement(overrideOutcome.entitlement)
			}
			onResult(overrideOutcome)
			return
		}
		val available = (offeringsResult as? OfferingsResult.Success)?.offerings.orEmpty()
		val offering = available.firstOrNull { it.productId == productId }
		if (offering == null) {
			onResult(PurchaseOutcome.Failure("Unknown product: $productId"))
			return
		}
		val newState = EntitlementResolver.resolve(
			records = listOf(EntitlementRecord(productId = offering.productId, planType = offering.planType)),
			nowEpochMs = 0L,
		)
		updateEntitlement(newState)
		onResult(PurchaseOutcome.Success(newState))
	}

	override fun restorePurchases(onResult: (RestoreResult) -> Unit) {
		val overrideResult = nextRestoreResult
		nextRestoreResult = null
		if (overrideResult != null) {
			if (overrideResult is RestoreResult.Success) {
				updateEntitlement(overrideResult.entitlement)
			}
			onResult(overrideResult)
			return
		}
		onResult(RestoreResult.Success(entitlement))
	}

	override fun observeEntitlements(listener: (EntitlementState) -> Unit): SubscriptionUnsubscribe {
		listeners.add(listener)
		listener(entitlement)
		return SubscriptionUnsubscribe {
			listeners.remove(listener)
		}
	}

	fun setOfferingsResult(result: OfferingsResult) {
		offeringsResult = result
	}

	fun setNextPurchaseOutcome(outcome: PurchaseOutcome?) {
		nextPurchaseOutcome = outcome
	}

	fun setNextRestoreResult(result: RestoreResult?) {
		nextRestoreResult = result
	}

	fun updateEntitlement(newState: EntitlementState) {
		if (entitlement == newState) return
		entitlement = newState
		listeners.toList().forEach { it(newState) }
	}
}
