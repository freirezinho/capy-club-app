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
		// Given
		val records = emptyList<EntitlementRecord>()

		// When
		val state = EntitlementResolver.resolve(records, now)

		// Then
		assertEquals(EntitlementState.Free, state)
		assertFalse(state.hasProAccess)
	}

	@Test
	fun monthlyRecordResolvesToMonthlyPro() {
		// Given
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)

		// When
		val state = EntitlementResolver.resolve(listOf(monthly), now)

		// Then
		assertEquals(
			EntitlementState.Pro(plan = PlanType.MONTHLY, expirationEpochMs = future),
			state,
		)
	}

	@Test
	fun annualPrecedesMonthly() {
		// Given
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)
		val annual = EntitlementRecord("a", PlanType.ANNUAL, expirationEpochMs = future)

		// When
		val state = EntitlementResolver.resolve(listOf(monthly, annual), now)

		// Then
		assertEquals(
			EntitlementState.Pro(plan = PlanType.ANNUAL, expirationEpochMs = future),
			state,
		)
	}

	@Test
	fun lifetimePrecedesAnnualAndMonthly() {
		// Given
		val monthly = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = future)
		val annual = EntitlementRecord("a", PlanType.ANNUAL, expirationEpochMs = future)
		val lifetime = EntitlementRecord("l", PlanType.LIFETIME, expirationEpochMs = null)

		// When
		val state = EntitlementResolver.resolve(listOf(monthly, annual, lifetime), now)

		// Then
		assertEquals(
			EntitlementState.Pro(plan = PlanType.LIFETIME, expirationEpochMs = null),
			state,
		)
	}

	@Test
	fun gracePeriodRetainsProAccessAfterExpiration() {
		// Given
		val record = EntitlementRecord(
			productId = "annual",
			planType = PlanType.ANNUAL,
			expirationEpochMs = past,
			isInGracePeriod = true,
		)

		// When
		val state = EntitlementResolver.resolve(listOf(record), now)

		// Then
		assertEquals(EntitlementState.Pro(plan = PlanType.ANNUAL, expirationEpochMs = past), state)
		assertEquals(SubscriptionTier.PRO, state.tier)
		assertTrue(state.hasProAccess)
	}

	@Test
	fun revokedLifetimeAloneResolvesToFree() {
		// Given
		val revokedLifetime = EntitlementRecord(
			productId = "lifetime",
			planType = PlanType.LIFETIME,
			revocationEpochMs = past,
		)

		// When
		val state = EntitlementResolver.resolve(listOf(revokedLifetime), now)

		// Then
		assertEquals(EntitlementState.Free, state)
	}

	@Test
	fun revokedLifetimeFallsBackToActiveAnnual() {
		// Given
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

		// When
		val fallback = EntitlementResolver.resolve(listOf(revokedLifetime, activeAnnual), now)

		// Then
		assertEquals(EntitlementState.Pro(plan = PlanType.ANNUAL, expirationEpochMs = future), fallback)
		assertEquals(SubscriptionTier.PRO, fallback.tier)
	}

	@Test
	fun expiredWithoutGracePeriodResolvesToFree() {
		// Given
		val expired = EntitlementRecord("m", PlanType.MONTHLY, expirationEpochMs = past, isInGracePeriod = false)

		// When
		val state = EntitlementResolver.resolve(listOf(expired), now)

		// Then
		assertEquals(EntitlementState.Free, state)
	}

	@Test
	fun samePlanTiePicksLatestExpiration() {
		// Given
		val earlier = EntitlementRecord("m1", PlanType.MONTHLY, expirationEpochMs = future)
		val later = EntitlementRecord("m2", PlanType.MONTHLY, expirationEpochMs = future + 1000L)

		// When
		val state = EntitlementResolver.resolve(listOf(earlier, later), now)

		// Then
		assertEquals(EntitlementState.Pro(plan = PlanType.MONTHLY, expirationEpochMs = future + 1000L), state)
	}

	@Test
	fun inMemoryProviderEmitsInitialFreeStateToObserver() {
		// Given
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(annualOffering()),
			introOfferEligibility = mapOf("com.capyclub.pro.annual" to true),
		)
		val observed = mutableListOf<EntitlementState>()

		// When
		provider.observeEntitlements { observed.add(it) }

		// Then
		assertEquals(listOf<EntitlementState>(EntitlementState.Free), observed)
	}

	@Test
	fun inMemoryProviderReportsConfiguredIntroOfferEligibility() {
		// Given
		val offering = annualOffering()
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)
		var eligible = false

		// When
		provider.isEligibleForIntroOffer(offering.productId) { eligible = it }

		// Then
		assertTrue(eligible)
	}

	@Test
	fun inMemoryProviderPurchaseUpdatesEntitlementAndNotifiesObserver() {
		// Given
		val offering = annualOffering()
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)
		val observed = mutableListOf<EntitlementState>()
		provider.observeEntitlements { observed.add(it) }
		var purchaseOutcome: PurchaseOutcome? = null

		// When
		provider.purchase(offering.productId) { purchaseOutcome = it }

		// Then
		assertTrue(purchaseOutcome is PurchaseOutcome.Success)
		assertEquals(SubscriptionTier.PRO, provider.currentEntitlement().tier)
		assertEquals(2, observed.size)
	}

	@Test
	fun inMemoryProviderStopsNotifyingAfterCancel() {
		// Given
		val offering = annualOffering()
		val provider = InMemorySubscriptionProvider(
			initialOfferings = listOf(offering),
			introOfferEligibility = mapOf(offering.productId to true),
		)
		val observed = mutableListOf<EntitlementState>()
		val handle = provider.observeEntitlements { observed.add(it) }
		provider.purchase(offering.productId) {}

		// When
		handle.cancel()
		provider.updateEntitlement(EntitlementState.Free)

		// Then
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
