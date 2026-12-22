package com.capyclub.app.monetization

import com.capyclub.app.model.SubscriptionTier
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class MonetizationTest {
	private val now = 1_000_000L
	private val future = 2_000_000L
	private val past = 500_000L

	@Test
	fun emptyRecordsResolveToFree() {
		val state = EntitlementResolver.resolve(emptyList(), now)
		assertEquals(EntitlementState.FREE, state)
		assertFalse(state.hasProAccess)
	}

	@Test
	fun precedenceIsLifetimeOverAnnualOverMonthly() {
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)
		val annual = EntitlementRecord("a", PlanType.ANNUAL, expirationEpochMs = future)
		val lifetime = EntitlementRecord("l", PlanType.LIFETIME, expirationEpochMs = null)

		assertEquals(PlanType.MONTHLY, EntitlementResolver.resolve(listOf(monthly), now).activePlan)
		assertEquals(PlanType.ANNUAL, EntitlementResolver.resolve(listOf(monthly, annual), now).activePlan)
		assertEquals(PlanType.LIFETIME, EntitlementResolver.resolve(listOf(monthly, annual, lifetime), now).activePlan)
	}

	@Test
	fun gracePeriodRetainsProAccessAfterExpiration() {
		val record = EntitlementRecord(
			productId = "annual",
			planType = PlanType.ANNUAL,
			expirationEpochMs = past,
			isInGracePeriod = true,
		)
		val state = EntitlementResolver.resolve(listOf(record), now)
		assertEquals(SubscriptionTier.PRO, state.tier)
		assertEquals(PlanType.ANNUAL, state.activePlan)
		assertTrue(state.hasProAccess)
	}

	@Test
	fun revocationImmediatelyRevokesAndFallsBack() {
		val revokedLifetime = EntitlementRecord(
			productId = "lifetime",
			planType = PlanType.LIFETIME,
			revocationEpochMs = past,
		)
		val activeAnnual = EntitlementRecord(
			productId = "annual",
			planType = PlanType.ANNUAL,
			expirationEpochMs = future,
		)
		assertEquals(
			EntitlementState.FREE,
			EntitlementResolver.resolve(listOf(revokedLifetime), now),
		)
		val fallback = EntitlementResolver.resolve(listOf(revokedLifetime, activeAnnual), now)
		assertEquals(SubscriptionTier.PRO, fallback.tier)
		assertEquals(PlanType.ANNUAL, fallback.activePlan)
	}

	@Test
	fun expiredWithoutGracePeriodResolvesToFree() {
		val expired = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = past, isInGracePeriod = false)
		assertEquals(EntitlementState.FREE, EntitlementResolver.resolve(listOf(expired), now))
	}

	@Test
	fun samePlanTiePicksLatestExpiration() {
		val earlier = EntitlementRecord("m1", PlanType.MONTHLY, expirationEpochMs = future)
		val later = EntitlementRecord("m2", PlanType.MONTHLY, expirationEpochMs = future + 1000L)
		val state = EntitlementResolver.resolve(listOf(earlier, later), now)
		assertEquals(future + 1000L, state.expirationEpochMs)
	}

	@Test
	fun inMemoryProviderEmitsUpdatesAndUnsubscribes() {
		val offering = SubscriptionOffering(
			productId = "com.capyclub.pro.annual",
			planType = PlanType.ANNUAL,
			formattedPrice = "$29.99",
			priceDecimal = 29.99,
			currencyCode = "USD",
			introOfferDays = 7,
		)
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)

		val observed = mutableListOf<EntitlementState>()
		val handle = provider.observeEntitlements { observed.add(it) }
		assertEquals(listOf(EntitlementState.FREE), observed)

		var eligible = false
		provider.isEligibleForIntroOffer(offering.productId) { eligible = it }
		assertTrue(eligible)

		var purchaseOutcome: PurchaseOutcome? = null
		provider.purchase(offering.productId) { purchaseOutcome = it }
		assertTrue(purchaseOutcome is PurchaseOutcome.Success)
		assertEquals(SubscriptionTier.PRO, provider.currentEntitlement().tier)
		assertEquals(2, observed.size)

		handle.cancel()
		provider.updateEntitlement(EntitlementState.FREE)
		assertEquals(2, observed.size)
	}
}
