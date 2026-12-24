@testable import CapyClubUI
import Foundation
import Testing

private struct MockStoreError: LocalizedError {
	let message: String
	var errorDescription: String? { message }
}

private actor MockStoreKitClient: CPYStoreKitClient {
	var offerings: [CPYSubscriptionOffering] = []
	var offeringsError: Error?
	var introEligibility: [String: Bool] = [:]
	var introEligibilityError: Error?
	var purchaseResult: CPYStoreKitPurchaseResult = .verified
	var purchaseError: Error?
	var entitlementRecords: [CPYEntitlementRecord] = []
	var syncError: Error?
	private(set) var syncCallCount = 0
	private var updateContinuation: AsyncStream<Void>.Continuation?
	private lazy var updateStream: AsyncStream<Void> = AsyncStream { continuation in
		self.updateContinuation = continuation
	}

	func setOfferings(_ value: [CPYSubscriptionOffering], error: Error? = nil) {
		offerings = value
		offeringsError = error
	}

	func setIntroEligibility(_ map: [String: Bool], error: Error? = nil) {
		introEligibility = map
		introEligibilityError = error
	}

	func setPurchaseResult(_ value: CPYStoreKitPurchaseResult, error: Error? = nil) {
		purchaseResult = value
		purchaseError = error
	}

	func setEntitlementRecords(_ value: [CPYEntitlementRecord]) {
		entitlementRecords = value
	}

	func setSyncError(_ error: Error?) {
		syncError = error
	}

	func emitTransactionUpdate() {
		updateContinuation?.yield(())
	}

	func fetchOfferings(for catalog: CPYProductCatalog) async throws -> [CPYSubscriptionOffering] {
		if let offeringsError { throw offeringsError }
		return offerings
	}

	func isEligibleForIntroOffer(productId: String) async throws -> Bool {
		if let introEligibilityError { throw introEligibilityError }
		return introEligibility[productId] ?? false
	}

	func purchase(productId: String) async throws -> CPYStoreKitPurchaseResult {
		if let purchaseError { throw purchaseError }
		return purchaseResult
	}

	func currentEntitlementRecords(for catalog: CPYProductCatalog) async -> [CPYEntitlementRecord] {
		entitlementRecords
	}

	nonisolated func transactionUpdates() -> AsyncStream<Void> {
		AsyncStream { continuation in
			Task {
				for await _ in await self.getUpdateStream() {
					continuation.yield(())
				}
				continuation.finish()
			}
		}
	}

	private func getUpdateStream() -> AsyncStream<Void> {
		updateStream
	}

	func syncAppStore() async throws {
		syncCallCount += 1
		if let syncError { throw syncError }
	}
}

@Suite("CPYStoreKit2Adapter")
struct CPYStoreKit2AdapterTests {
	private let monthlyId = "com.capyclub.pro.monthly"
	private let annualId = "com.capyclub.pro.annual"
	private let lifetimeId = "com.capyclub.pro.lifetime"
	private let now = Date(timeIntervalSince1970: 1_700_000_000)

	private var catalog: CPYProductCatalog {
		CPYProductCatalog(
			plansByProductId: [
				monthlyId: .monthly,
				annualId: .annual,
				lifetimeId: .lifetime
			]
		)
	}

	@Test func resolverEmptyRecordsResolveToFree() {
		let records: [CPYEntitlementRecord] = []

		let state = CPYEntitlementResolver.resolve(records: records, now: now)

		#expect(state == .free)
	}

	@Test func resolverMonthlyRecordResolvesToMonthlyPro() {
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)

		let state = CPYEntitlementResolver.resolve(records: [monthly], now: now)

		#expect(state == .pro(plan: .monthly, expirationDate: future))
	}

	@Test func resolverAnnualPrecedesMonthly() {
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)

		let state = CPYEntitlementResolver.resolve(records: [monthly, annual], now: now)

		#expect(state == .pro(plan: .annual, expirationDate: future))
	}

	@Test func resolverLifetimePrecedesAnnualAndMonthly() {
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)
		let lifetime = CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)

		let state = CPYEntitlementResolver.resolve(records: [monthly, annual, lifetime], now: now)

		#expect(state == .pro(plan: .lifetime, expirationDate: nil))
	}

	@Test func resolverGracePeriodRetainsProAccess() {
		let past = now.addingTimeInterval(-3600)
		let grace = CPYEntitlementRecord(
			productId: annualId,
			planType: .annual,
			expirationDate: past,
			isInGracePeriod: true
		)

		let graceState = CPYEntitlementResolver.resolve(records: [grace], now: now)

		#expect(graceState == .pro(plan: .annual, expirationDate: past))
		#expect(graceState.tier == .pro)
		#expect(graceState.hasProAccess)
	}

	@Test func resolverRevokedLifetimeAloneResolvesToFree() {
		let past = now.addingTimeInterval(-3600)
		let revokedLifetime = CPYEntitlementRecord(
			productId: lifetimeId,
			planType: .lifetime,
			revocationDate: past
		)

		let state = CPYEntitlementResolver.resolve(records: [revokedLifetime], now: now)

		#expect(state == .free)
	}

	@Test func resolverRevokedLifetimeFallsBackToActiveAnnual() {
		let past = now.addingTimeInterval(-3600)
		let future = now.addingTimeInterval(3600)
		let revokedLifetime = CPYEntitlementRecord(
			productId: lifetimeId,
			planType: .lifetime,
			revocationDate: past
		)
		let activeAnnual = CPYEntitlementRecord(
			productId: annualId,
			planType: .annual,
			expirationDate: future
		)

		let state = CPYEntitlementResolver.resolve(records: [revokedLifetime, activeAnnual], now: now)

		#expect(state == .pro(plan: .annual, expirationDate: future))
	}

	@Test func purchaseUserCancelledReturnsCancelled() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.userCancelled)

		let cancelled = await adapter.purchase(productId: annualId)

		#expect(cancelled == .cancelled)
	}

	@Test func purchasePendingReturnsPendingApproval() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.pending)

		let pending = await adapter.purchase(productId: annualId)

		#expect(pending == .pendingApproval)
	}

	@Test func purchaseUnverifiedReturnsFailure() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.unverified("bad signature"))

		let failed = await adapter.purchase(productId: annualId)

		#expect(failed == .failure("bad signature"))
	}

	@Test func purchaseVerifiedReturnsSuccessWithoutSync() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let future = now.addingTimeInterval(86_400)
		await client.setPurchaseResult(.verified)
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)
		])

		let success = await adapter.purchase(productId: annualId)

		#expect(success == .success(.pro(plan: .annual, expirationDate: future)))
		let syncCount = await client.syncCallCount
		#expect(syncCount == 0)
	}

	@Test func restorePurchasesSyncsOnceAndReturnsEntitlement() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])

		let result = await adapter.restorePurchases()

		#expect(result == .success(.pro(plan: .lifetime, expirationDate: nil)))
		let syncCount = await client.syncCallCount
		#expect(syncCount == 1)
	}

	@Test func restorePurchasesReturnsFailureWhenSyncThrows() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setSyncError(MockStoreError(message: "sync failed"))

		let errorResult = await adapter.restorePurchases()

		#expect(errorResult == .failure("sync failed"))
	}

	@Test func fetchOfferingsSortsByPlanType() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setOfferings([
			CPYSubscriptionOffering(
				productId: lifetimeId,
				planType: .lifetime,
				formattedPrice: "$79.99",
				priceDecimal: 79.99,
				currencyCode: "USD"
			),
			CPYSubscriptionOffering(
				productId: monthlyId,
				planType: .monthly,
				formattedPrice: "$4.99",
				priceDecimal: 4.99,
				currencyCode: "USD"
			)
		])

		let offerings = await adapter.fetchOfferings()

		if case let .success(items) = offerings {
			#expect(items.map(\.planType) == [.monthly, .lifetime])
		} else {
			Issue.record("Expected offerings success")
		}
	}

	@Test func introEligibilityReturnsClientResult() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setIntroEligibility([annualId: true])

		let eligible = await adapter.isEligibleForIntroOffer(productId: annualId)

		#expect(eligible)
	}

	@Test func introEligibilityErrorFallsBackToFalse() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setIntroEligibility([:], error: MockStoreError(message: "unavailable"))

		let fallback = await adapter.isEligibleForIntroOffer(productId: annualId)

		#expect(!fallback)
	}

	@Test func observeEntitlementsEmitsInitialFreeState() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()

		let initial = await iterator.next()

		#expect(initial == .free)
	}

	@Test func observeEntitlementsEmitsUpdatedEntitlementOnTransactionUpdate() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()
		_ = await iterator.next()

		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])
		await client.emitTransactionUpdate()
		let updated = await iterator.next()

		#expect(updated == .pro(plan: .lifetime, expirationDate: nil))
	}

	@Test func observeEntitlementsEmitsFreeAfterRevocationUpdate() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()
		_ = await iterator.next()
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])
		await client.emitTransactionUpdate()
		_ = await iterator.next()

		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime, revocationDate: now)
		])
		await client.emitTransactionUpdate()
		let revoked = await iterator.next()

		#expect(revoked == .free)
	}
}
