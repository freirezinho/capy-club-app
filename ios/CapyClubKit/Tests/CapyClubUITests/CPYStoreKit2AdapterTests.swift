import XCTest
@testable import CapyClubUI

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

final class CPYStoreKit2AdapterTests: XCTestCase {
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

	func testResolverEmptyRecordsResolveToFree() {
		// Given
		let records: [CPYEntitlementRecord] = []

		// When
		let state = CPYEntitlementResolver.resolve(records: records, now: now)

		// Then
		XCTAssertEqual(state, .free)
	}

	func testResolverMonthlyRecordResolvesToMonthlyPro() {
		// Given
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)

		// When
		let state = CPYEntitlementResolver.resolve(records: [monthly], now: now)

		// Then
		XCTAssertEqual(state, .pro(plan: .monthly, expirationDate: future))
	}

	func testResolverAnnualPrecedesMonthly() {
		// Given
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)

		// When
		let state = CPYEntitlementResolver.resolve(records: [monthly, annual], now: now)

		// Then
		XCTAssertEqual(state, .pro(plan: .annual, expirationDate: future))
	}

	func testResolverLifetimePrecedesAnnualAndMonthly() {
		// Given
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)
		let lifetime = CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)

		// When
		let state = CPYEntitlementResolver.resolve(records: [monthly, annual, lifetime], now: now)

		// Then
		XCTAssertEqual(state, .pro(plan: .lifetime, expirationDate: nil))
	}

	func testResolverGracePeriodRetainsProAccess() {
		// Given
		let past = now.addingTimeInterval(-3600)
		let grace = CPYEntitlementRecord(
			productId: annualId,
			planType: .annual,
			expirationDate: past,
			isInGracePeriod: true
		)

		// When
		let graceState = CPYEntitlementResolver.resolve(records: [grace], now: now)

		// Then
		XCTAssertEqual(graceState, .pro(plan: .annual, expirationDate: past))
		XCTAssertEqual(graceState.tier, .pro)
		XCTAssertTrue(graceState.hasProAccess)
	}

	func testResolverRevokedLifetimeAloneResolvesToFree() {
		// Given
		let past = now.addingTimeInterval(-3600)
		let revokedLifetime = CPYEntitlementRecord(
			productId: lifetimeId,
			planType: .lifetime,
			revocationDate: past
		)

		// When
		let state = CPYEntitlementResolver.resolve(records: [revokedLifetime], now: now)

		// Then
		XCTAssertEqual(state, .free)
	}

	func testResolverRevokedLifetimeFallsBackToActiveAnnual() {
		// Given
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

		// When
		let state = CPYEntitlementResolver.resolve(records: [revokedLifetime, activeAnnual], now: now)

		// Then
		XCTAssertEqual(state, .pro(plan: .annual, expirationDate: future))
	}

	func testPurchaseUserCancelledReturnsCancelled() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.userCancelled)

		// When
		let cancelled = await adapter.purchase(productId: annualId)

		// Then
		XCTAssertEqual(cancelled, .cancelled)
	}

	func testPurchasePendingReturnsPendingApproval() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.pending)

		// When
		let pending = await adapter.purchase(productId: annualId)

		// Then
		XCTAssertEqual(pending, .pendingApproval)
	}

	func testPurchaseUnverifiedReturnsFailure() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.unverified("bad signature"))

		// When
		let failed = await adapter.purchase(productId: annualId)

		// Then
		XCTAssertEqual(failed, .failure("bad signature"))
	}

	func testPurchaseVerifiedReturnsSuccessWithoutSync() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let future = now.addingTimeInterval(86_400)
		await client.setPurchaseResult(.verified)
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)
		])

		// When
		let success = await adapter.purchase(productId: annualId)

		// Then
		XCTAssertEqual(success, .success(.pro(plan: .annual, expirationDate: future)))
		let syncCount = await client.syncCallCount
		XCTAssertEqual(syncCount, 0)
	}

	func testRestorePurchasesSyncsOnceAndReturnsEntitlement() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])

		// When
		let result = await adapter.restorePurchases()

		// Then
		XCTAssertEqual(result, .success(.pro(plan: .lifetime, expirationDate: nil)))
		let syncCount = await client.syncCallCount
		XCTAssertEqual(syncCount, 1)
	}

	func testRestorePurchasesReturnsFailureWhenSyncThrows() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setSyncError(MockStoreError(message: "sync failed"))

		// When
		let errorResult = await adapter.restorePurchases()

		// Then
		XCTAssertEqual(errorResult, .failure("sync failed"))
	}

	func testFetchOfferingsSortsByPlanType() async {
		// Given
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

		// When
		let offerings = await adapter.fetchOfferings()

		// Then
		if case let .success(items) = offerings {
			XCTAssertEqual(items.map(\.planType), [.monthly, .lifetime])
		} else {
			XCTFail("Expected offerings success")
		}
	}

	func testIntroEligibilityReturnsClientResult() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setIntroEligibility([annualId: true])

		// When
		let eligible = await adapter.isEligibleForIntroOffer(productId: annualId)

		// Then
		XCTAssertTrue(eligible)
	}

	func testIntroEligibilityErrorFallsBackToFalse() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setIntroEligibility([:], error: MockStoreError(message: "unavailable"))

		// When
		let fallback = await adapter.isEligibleForIntroOffer(productId: annualId)

		// Then
		XCTAssertFalse(fallback)
	}

	func testObserveEntitlementsEmitsInitialFreeState() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()

		// When
		let initial = await iterator.next()

		// Then
		XCTAssertEqual(initial, .free)
	}

	func testObserveEntitlementsEmitsUpdatedEntitlementOnTransactionUpdate() async {
		// Given
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()
		_ = await iterator.next()

		// When
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])
		await client.emitTransactionUpdate()
		let updated = await iterator.next()

		// Then
		XCTAssertEqual(updated, .pro(plan: .lifetime, expirationDate: nil))
	}

	func testObserveEntitlementsEmitsFreeAfterRevocationUpdate() async {
		// Given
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

		// When
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime, revocationDate: now)
		])
		await client.emitTransactionUpdate()
		let revoked = await iterator.next()

		// Then
		XCTAssertEqual(revoked, .free)
	}
}
