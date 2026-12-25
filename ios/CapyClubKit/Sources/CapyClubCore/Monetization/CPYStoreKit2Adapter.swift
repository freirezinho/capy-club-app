import CapyClubShared
import Foundation

// swiftlint:disable no_unchecked_sendable
/// StoreKit 2 implementation of ``CPYSubscriptionProvider``.
///
/// Invokes `AppStore.sync()` strictly on explicit `restorePurchases()` calls and delegates
/// entitlement resolution directly to KMP's ``CPYEntitlementResolver``.
public final class CPYStoreKit2Adapter: CPYSubscriptionProvider, @unchecked Sendable {
// swiftlint:enable no_unchecked_sendable
	private let catalog: CPYProductCatalog
	private let client: CPYStoreKitClient
	private let now: @Sendable () -> Date

	private let lock = NSLock()
	private var continuations: [UUID: AsyncStream<CPYEntitlementState>.Continuation] = [:]
	private var updatesTask: Task<Void, Never>?
	private var lastBroadcast: CPYEntitlementState?

	public init(
		catalog: CPYProductCatalog,
		client: CPYStoreKitClient = CPYStoreKit2Client(),
		now: @escaping @Sendable () -> Date = { Date() }
	) {
		self.catalog = catalog
		self.client = client
		self.now = now
	}

	deinit {
		lock.lock()
		let task = updatesTask
		let activeContinuations = Array(continuations.values)
		continuations.removeAll()
		lock.unlock()

		task?.cancel()
		activeContinuations.forEach { $0.finish() }
	}

	public func fetchOfferings() async -> CPYOfferingsResult {
		do {
			let offerings = try await client.fetchOfferings(for: catalog)
			let sorted = offerings.sorted { $0.planType.precedence < $1.planType.precedence }
			return CPYOfferingsResultSuccess(offerings: sorted)
		} catch {
			return CPYOfferingsResultFailure(reason: error.localizedDescription)
		}
	}

	public func isEligibleForIntroOffer(productId: String) async -> Bool {
		do {
			return try await client.isEligibleForIntroOffer(productId: productId)
		} catch {
			return false
		}
	}

	public func purchase(productId: String) async -> CPYPurchaseOutcome {
		do {
			let result = try await client.purchase(productId: productId)
			switch result {
			case .verified:
				let entitlement = await refreshEntitlements(forceBroadcast: false)
				return CPYPurchaseOutcomeSuccess(entitlement: entitlement)
			case .userCancelled:
				return CPYPurchaseOutcomeCancelled.shared
			case .pending:
				return CPYPurchaseOutcomePendingApproval.shared
			case let .unverified(reason):
				return CPYPurchaseOutcomeFailure(reason: reason)
			}
		} catch {
			return CPYPurchaseOutcomeFailure(reason: error.localizedDescription)
		}
	}

	public func restorePurchases() async -> CPYRestoreResult {
		do {
			try await client.syncAppStore()
			let entitlement = await refreshEntitlements(forceBroadcast: true)
			return CPYRestoreResultSuccess(entitlement: entitlement)
		} catch {
			return CPYRestoreResultFailure(reason: error.localizedDescription)
		}
	}

	public func observeEntitlements() -> AsyncStream<CPYEntitlementState> {
		let id = UUID()
		return AsyncStream { continuation in
			lock.lock()
			continuations[id] = continuation
			let shouldStart = updatesTask == nil
			if shouldStart {
				updatesTask = Task { [weak self] in
					await self?.listenForTransactionUpdates()
				}
			}
			lock.unlock()

			continuation.onTermination = { [weak self] _ in
				guard let self else { return }
				self.lock.lock()
				self.continuations.removeValue(forKey: id)
				self.lock.unlock()
			}

			Task { [weak self] in
				guard let self else { return }
				let current = await self.resolveCurrentEntitlement()
				continuation.yield(current)
			}
		}
	}

	public func startMonitoring() {
		lock.lock()
		defer { lock.unlock() }
		guard updatesTask == nil else { return }
		updatesTask = Task { [weak self] in
			await self?.listenForTransactionUpdates()
		}
	}

	@discardableResult
	public func refreshEntitlements(forceBroadcast: Bool = false) async -> CPYEntitlementState {
		let resolved = await resolveCurrentEntitlement()
		broadcast(resolved, force: forceBroadcast)
		return resolved
	}

	private func listenForTransactionUpdates() async {
		for await _ in client.transactionUpdates() {
			guard !Task.isCancelled else { break }
			await refreshEntitlements(forceBroadcast: false)
		}
	}

	private func resolveCurrentEntitlement() async -> CPYEntitlementState {
		let records = await client.currentEntitlementRecords(for: catalog)
		return CPYEntitlementResolver.shared.resolve(records: records, nowEpochMs: now().cpy.epochMs)
	}

	private func broadcast(_ state: CPYEntitlementState, force: Bool) {
		lock.lock()
		let changed = force || !Self.isEqual(lastBroadcast, state)
		if changed {
			lastBroadcast = state
		}
		let targets = changed ? Array(continuations.values) : []
		lock.unlock()

		targets.forEach { $0.yield(state) }
	}

	private static func isEqual(_ lhs: CPYEntitlementState?, _ rhs: CPYEntitlementState) -> Bool {
		guard let lhs else { return false }
		switch (onEnum(of: lhs), onEnum(of: rhs)) {
		case (.free, .free):
			return true
		case let (.pro(left), .pro(right)):
			return left.plan == right.plan && left.expirationEpochMs == right.expirationEpochMs
		default:
			return false
		}
	}
}
