@testable import CapyClubCore
import CapyClubShared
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

	private func makeRecord(
		productId: String,
		planType: CPYPlanType,
		expirationDate: Date? = nil,
		revocationDate: Date? = nil,
		isInGracePeriod: Bool = false
	) -> CPYEntitlementRecord {
		CPYEntitlementRecord(
			productId: productId,
			planType: planType,
			expirationEpochMs: expirationDate.cpy.epochMsKotlinLong,
			revocationEpochMs: revocationDate.cpy.epochMsKotlinLong,
			isInGracePeriod: isInGracePeriod
		)
	}

	private func expectFree(_ state: CPYEntitlementState?) {
		guard let state else {
			Issue.record("Expected .free, got nil")
			return
		}
		if case .free = onEnum(of: state) {
			return
		}
		Issue.record("Expected .free, got \(state)")
	}

	private func expectPro(
		_ state: CPYEntitlementState?,
		plan expectedPlan: CPYPlanType,
		expirationDate expectedExpiry: Date?
	) {
		guard let state else {
			Issue.record("Expected .pro, got nil")
			return
		}
		guard case let .pro(pro) = onEnum(of: state) else {
			Issue.record("Expected .pro, got \(state)")
			return
		}
		#expect(pro.plan == expectedPlan)
		#expect(pro.expirationEpochMs.cpy.swiftInt64 == expectedExpiry?.cpy.epochMs)
	}

	@Test func resolverEmptyRecordsResolveToFree() {
		let records: [CPYEntitlementRecord] = []

		let state = CPYEntitlementResolver.shared.resolve(records: records, nowEpochMs: now.cpy.epochMs)

		expectFree(state)
	}

	@Test func resolverMonthlyRecordResolvesToMonthlyPro() {
		let future = now.addingTimeInterval(3_600)
		let monthly = makeRecord(productId: monthlyId, planType: .monthly, expirationDate: future)

		let state = CPYEntitlementResolver.shared.resolve(records: [monthly], nowEpochMs: now.cpy.epochMs)

		expectPro(state, plan: .monthly, expirationDate: future)
	}

	@Test func resolverAnnualPrecedesMonthly() {
		let future = now.addingTimeInterval(3_600)
		let monthly = makeRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = makeRecord(productId: annualId, planType: .annual, expirationDate: future)

		let state = CPYEntitlementResolver.shared.resolve(records: [monthly, annual], nowEpochMs: now.cpy.epochMs)

		expectPro(state, plan: .annual, expirationDate: future)
	}

	@Test func resolverLifetimePrecedesAnnualAndMonthly() {
		let future = now.addingTimeInterval(3_600)
		let monthly = makeRecord(productId: monthlyId, planType: .monthly, expirationDate: future)
		let annual = makeRecord(productId: annualId, planType: .annual, expirationDate: future)
		let lifetime = makeRecord(productId: lifetimeId, planType: .lifetime)

		let state = CPYEntitlementResolver.shared.resolve(
			records: [monthly, annual, lifetime],
			nowEpochMs: now.cpy.epochMs
		)

		expectPro(state, plan: .lifetime, expirationDate: nil)
	}

	@Test func resolverGracePeriodRetainsProAccess() {
		let past = now.addingTimeInterval(-3_600)
		let grace = makeRecord(productId: annualId, planType: .annual, expirationDate: past, isInGracePeriod: true)

		let graceState = CPYEntitlementResolver.shared.resolve(records: [grace], nowEpochMs: now.cpy.epochMs)

		expectPro(graceState, plan: .annual, expirationDate: past)
		#expect(graceState.tier == .pro)
		#expect(graceState.hasProAccess)
	}

	@Test func resolverRevokedLifetimeAloneResolvesToFree() {
		let past = now.addingTimeInterval(-3_600)
		let revokedLifetime = makeRecord(productId: lifetimeId, planType: .lifetime, revocationDate: past)

		let state = CPYEntitlementResolver.shared.resolve(records: [revokedLifetime], nowEpochMs: now.cpy.epochMs)

		expectFree(state)
	}

	@Test func resolverRevokedLifetimeFallsBackToActiveAnnual() {
		let past = now.addingTimeInterval(-3_600)
		let future = now.addingTimeInterval(3_600)
		let revokedLifetime = makeRecord(productId: lifetimeId, planType: .lifetime, revocationDate: past)
		let activeAnnual = makeRecord(productId: annualId, planType: .annual, expirationDate: future)

		let state = CPYEntitlementResolver.shared.resolve(
			records: [revokedLifetime, activeAnnual],
			nowEpochMs: now.cpy.epochMs
		)

		expectPro(state, plan: .annual, expirationDate: future)
	}

	@Test func purchaseUserCancelledReturnsCancelled() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.userCancelled)

		let cancelled = await adapter.purchase(productId: annualId)

		guard case .cancelled = onEnum(of: cancelled) else {
			Issue.record("Expected .cancelled, got \(cancelled)")
			return
		}
	}

	@Test func purchasePendingReturnsPendingApproval() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.pending)

		let pending = await adapter.purchase(productId: annualId)

		guard case .pendingApproval = onEnum(of: pending) else {
			Issue.record("Expected .pendingApproval, got \(pending)")
			return
		}
	}

	@Test func purchaseUnverifiedReturnsFailure() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setPurchaseResult(.unverified("bad signature"))

		let failed = await adapter.purchase(productId: annualId)

		guard case let .failure(failure) = onEnum(of: failed) else {
			Issue.record("Expected .failure, got \(failed)")
			return
		}
		#expect(failure.reason == "bad signature")
	}

	@Test func purchaseVerifiedReturnsSuccessWithoutSync() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let future = now.addingTimeInterval(86_400)
		await client.setPurchaseResult(.verified)
		await client.setEntitlementRecords([
			makeRecord(productId: annualId, planType: .annual, expirationDate: future)
		])

		let outcome = await adapter.purchase(productId: annualId)

		guard case let .success(success) = onEnum(of: outcome) else {
			Issue.record("Expected .success, got \(outcome)")
			return
		}
		expectPro(success.entitlement, plan: .annual, expirationDate: future)
		let syncCount = await client.syncCallCount
		#expect(syncCount == 0)
	}

	@Test func restorePurchasesSyncsOnceAndReturnsEntitlement() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setEntitlementRecords([
			makeRecord(productId: lifetimeId, planType: .lifetime)
		])

		let result = await adapter.restorePurchases()

		guard case let .success(success) = onEnum(of: result) else {
			Issue.record("Expected .success, got \(result)")
			return
		}
		expectPro(success.entitlement, plan: .lifetime, expirationDate: nil)
		let syncCount = await client.syncCallCount
		#expect(syncCount == 1)
	}

	@Test func restorePurchasesReturnsFailureWhenSyncThrows() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		await client.setSyncError(MockStoreError(message: "sync failed"))

		let errorResult = await adapter.restorePurchases()

		guard case let .failure(failure) = onEnum(of: errorResult) else {
			Issue.record("Expected .failure, got \(errorResult)")
			return
		}
		#expect(failure.reason == "sync failed")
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
				currencyCode: "USD",
				introOfferDays: nil
			),
			CPYSubscriptionOffering(
				productId: monthlyId,
				planType: .monthly,
				formattedPrice: "$4.99",
				priceDecimal: 4.99,
				currencyCode: "USD",
				introOfferDays: nil
			)
		])

		let offerings = await adapter.fetchOfferings()

		guard case let .success(success) = onEnum(of: offerings) else {
			Issue.record("Expected offerings success, got \(offerings)")
			return
		}
		#expect(success.offerings.map(\.planType) == [.monthly, .lifetime])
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

		expectFree(initial)
	}

	@Test func observeEntitlementsEmitsUpdatedEntitlementOnTransactionUpdate() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()
		_ = await iterator.next()

		await client.setEntitlementRecords([
			makeRecord(productId: lifetimeId, planType: .lifetime)
		])
		await client.emitTransactionUpdate()
		let updated = await iterator.next()

		expectPro(updated, plan: .lifetime, expirationDate: nil)
	}

	@Test func observeEntitlementsEmitsFreeAfterRevocationUpdate() async {
		let client = MockStoreKitClient()
		let adapter = CPYStoreKit2Adapter(catalog: catalog, client: client, now: { [now] in now })
		let stream = adapter.observeEntitlements()
		var iterator = stream.makeAsyncIterator()
		_ = await iterator.next()
		await client.setEntitlementRecords([
			makeRecord(productId: lifetimeId, planType: .lifetime)
		])
		await client.emitTransactionUpdate()
		_ = await iterator.next()

		await client.setEntitlementRecords([
			makeRecord(productId: lifetimeId, planType: .lifetime, revocationDate: now)
		])
		await client.emitTransactionUpdate()
		let revoked = await iterator.next()

		expectFree(revoked)
	}
}
