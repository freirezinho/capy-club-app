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

	func testResolverPrecedenceLifetimeOverAnnualOverMonthly() {
		let future = now.addingTimeInterval(3600)
		let monthly = CPYEntitlementRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)
		let lifetime = CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)

		XCTAssertEqual(CPYEntitlementResolver.resolve(records: [], now: now), .free)
		XCTAssertEqual(
			CPYEntitlementResolver.resolve(records: [monthly], now: now),
			.pro(plan: .monthly, expirationDate: future)
		)
		XCTAssertEqual(
			CPYEntitlementResolver.resolve(records: [monthly, annual], now: now),
			.pro(plan: .annual, expirationDate: future)
		)
		XCTAssertEqual(
			CPYEntitlementResolver.resolve(records: [monthly, annual, lifetime], now: now),
			.pro(plan: .lifetime, expirationDate: nil)
		)
	}

	func testResolverGracePeriodAndRevocation() {
		let past = now.addingTimeInterval(-3600)
		let future = now.addingTimeInterval(3600)

		let grace = CPYEntitlementRecord(
			productId: annualId,
			planType: .annual,
			expirationDate: past,
			isInGracePeriod: true
		)
		let graceState = CPYEntitlementResolver.resolve(records: [grace], now: now)
		XCTAssertEqual(graceState, .pro(plan: .annual, expirationDate: past))
		XCTAssertEqual(graceState.tier, .pro)
		XCTAssertTrue(graceState.hasProAccess)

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
		XCTAssertEqual(CPYEntitlementResolver.resolve(records: [revokedLifetime], now: now), .free)
		XCTAssertEqual(
			CPYEntitlementResolver.resolve(records: [revokedLifetime, activeAnnual], now: now),
			.pro(plan: .annual, expirationDate: future)
		)
	}

	func testPurchaseOutcomesAndNoSyncOnPurchase() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })

		await client.setPurchaseResult(.userCancelled)
		let cancelled = await adapter.purchase(productId: annualId)
		XCTAssertEqual(cancelled, .cancelled)

		await client.setPurchaseResult(.pending)
		let pending = await adapter.purchase(productId: annualId)
		XCTAssertEqual(pending, .pendingApproval)

		await client.setPurchaseResult(.unverified("bad signature"))
		let failed = await adapter.purchase(productId: annualId)
		XCTAssertEqual(failed, .failure("bad signature"))

		let future = now.addingTimeInterval(86_400)
		await client.setPurchaseResult(.verified)
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: annualId, planType: .annual, expirationDate: future)
		])
		let success = await adapter.purchase(productId: annualId)
		XCTAssertEqual(success, .success(.pro(plan: .annual, expirationDate: future)))
		let syncCount = await client.syncCallCount
		XCTAssertEqual(syncCount, 0)
	}

	func testRestorePurchasesCallsSyncOnceAndHandlesFailure() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])

		let result = await adapter.restorePurchases()
		XCTAssertEqual(result, .success(.pro(plan: .lifetime, expirationDate: nil)))
		let syncCount = await client.syncCallCount
		XCTAssertEqual(syncCount, 1)

		await client.setSyncError(MockStoreError(message: "sync failed"))
		let errorResult = await adapter.restorePurchases()
		XCTAssertEqual(errorResult, .failure("sync failed"))
	}

	func testFetchOfferingsAndIntroEligibility() async {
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
			XCTAssertEqual(items.map(\.planType), [.monthly, .lifetime])
		} else {
			XCTFail("Expected offerings success")
		}

		await client.setIntroEligibility([annualId: true])
		let eligible = await adapter.isEligibleForIntroOffer(productId: annualId)
		XCTAssertTrue(eligible)
		await client.setIntroEligibility([:], error: MockStoreError(message: "unavailable"))
		let fallback = await adapter.isEligibleForIntroOffer(productId: annualId)
		XCTAssertFalse(fallback)
	}

	func testObserveEntitlementsEmitsTransactionUpdates() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()

		let initial = await iterator.next()
		XCTAssertEqual(initial, .free)

		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime)
		])
		await client.emitTransactionUpdate()

		let updated = await iterator.next()
		XCTAssertEqual(updated, .pro(plan: .lifetime, expirationDate: nil))

		await client.setEntitlementRecords([
			CPYEntitlementRecord(productId: lifetimeId, planType: .lifetime, revocationDate: now)
		])
		await client.emitTransactionUpdate()

		let revoked = await iterator.next()
		XCTAssertEqual(revoked, .free)
	}
}
