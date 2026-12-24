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
		val records = emptyList<EntitlementRecord>()

		val state = EntitlementResolver.resolve(records, now)

		assertEquals(EntitlementState.Free, state)
		assertFalse(state.hasProAccess)
	}

	@Test
	fun monthlyRecordResolvesToMonthlyPro() {
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)

		val state = EntitlementResolver.resolve(listOf(monthly), now)

		assertEquals(
			EntitlementState.Pro(plan = PlanType.MONTHLY, expirationEpochMs = future),
			state,
		)
	}

	@Test
	fun annualPrecedesMonthly() {
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)
		val annual = EntitlementRecord("a", PlanType.ANNUAL, expirationEpochMs = future)

		val state = EntitlementResolver.resolve(listOf(monthly, annual), now)

		assertEquals(
			EntitlementState.Pro(plan = PlanType.ANNUAL, expirationEpochMs = future),
			state,
		)
	}

	@Test
	fun lifetimePrecedesAnnualAndMonthly() {
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)
		val annual = EntitlementRecord("a", PlanType.ANNUAL, expirationEpochMs = future)
		val lifetime = EntitlementRecord("l", PlanType.LIFETIME, expirationEpochMs = null)

		val state = EntitlementResolver.resolve(listOf(monthly, annual, lifetime), now)

		assertEquals(
			EntitlementState.Pro(plan = PlanType.LIFETIME, expirationEpochMs = null),
			state,
		)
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

		assertEquals(EntitlementState.Pro(plan = PlanType.ANNUAL, expirationEpochMs = past), state)
		assertEquals(SubscriptionTier.PRO, state.tier)
		assertTrue(state.hasProAccess)
	}

	@Test
	fun revokedLifetimeAloneResolvesToFree() {
		val revokedLifetime = EntitlementRecord(
			productId = "lifetime",
			planType = PlanType.LIFETIME,
			revocationEpochMs = past,
		)

		val state = EntitlementResolver.resolve(listOf(revokedLifetime), now)

		assertEquals(EntitlementState.Free, state)
	}

	@Test
	fun revokedLifetimeFallsBackToActiveAnnual() {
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

		val fallback = EntitlementResolver.resolve(listOf(revokedLifetime, activeAnnual), now)

		assertEquals(EntitlementState.Pro(plan = PlanType.ANNUAL, expirationEpochMs = future), fallback)
		assertEquals(SubscriptionTier.PRO, fallback.tier)
	}

	@Test
	fun expiredWithoutGracePeriodResolvesToFree() {
		val expired = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = past, isInGracePeriod = false)

		val state = EntitlementResolver.resolve(listOf(expired), now)

		assertEquals(EntitlementState.Free, state)
	}

	@Test
	fun samePlanTiePicksLatestExpiration() {
		val earlier = EntitlementRecord("m1", PlanType.MONTHLY, expirationEpochMs = future)
		val later = EntitlementRecord("m2", PlanType.MONTHLY, expirationEpochMs = future + 1000L)

		val state = EntitlementResolver.resolve(listOf(earlier, later), now)

		assertEquals(EntitlementState.Pro(plan = PlanType.MONTHLY, expirationEpochMs = future + 1000L), state)
	}

	@Test
	fun inMemoryProviderEmitsInitialFreeStateToObserver() {
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(annualOffering()),
			introOfferEligibility = mapOf("com.capyclub.pro.annual" to true),
		)
		val observed = mutableListOf<EntitlementState>()

		provider.observeEntitlements { observed.add(it) }

		assertEquals(listOf<EntitlementState>(EntitlementState.Free), observed)
	}

	@Test
	fun inMemoryProviderReportsConfiguredIntroOfferEligibility() {
		val offering = annualOffering()
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)
		var eligible = false

		provider.isEligibleForIntroOffer(offering.productId) { eligible = it }

		assertTrue(eligible)
	}

	@Test
	fun inMemoryProviderPurchaseUpdatesEntitlementAndNotifiesObserver() {
		val offering = annualOffering()
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)
		val observed = mutableListOf<EntitlementState>()
		provider.observeEntitlements { observed.add(it) }
		var purchaseOutcome: PurchaseOutcome? = null

		provider.purchase(offering.productId) { purchaseOutcome = it }

		assertTrue(purchaseOutcome is PurchaseOutcome.Success)
		assertEquals(SubscriptionTier.PRO, provider.currentEntitlement().tier)
		assertEquals(2, observed.size)
	}

	@Test
	fun inMemoryProviderStopsNotifyingAfterCancel() {
		val offering = annualOffering()
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)
		val observed = mutableListOf<EntitlementState>()
		val handle = provider.observeEntitlements { observed.add(it) }
		provider.purchase(offering.productId) {}

		handle.cancel()
		provider.updateEntitlement(EntitlementState.Free)

		assertEquals(2, observed.size)
	}

	private fun annualOffering() = SubscriptionOffering(
		productId = "com.capyclub.pro.annual",
		planType = PlanType.ANNUAL,
		formattedPrice = "$29.99",
		priceDecimal = 29.99,
		currencyCode = "USD",
		introOfferDays = 7,
	)
}
