import Foundation

/// StoreKit 2 implementation of `CPYSubscriptionProvider`.
///
/// Key guarantees:
/// - Listens to `Transaction.updates` and re-evaluates `currentEntitlements` using `LIFETIME > ANNUAL > MONTHLY`.
/// - Retains `pro` access during Billing Grace Periods.
/// - Revokes immediately when `revocationDate != nil`.
/// - Invokes `AppStore.sync()` strictly on explicit `restorePurchases()` calls.
public final class CPYStoreKit2Adapter: CPYSubscriptionProvider, @unchecked Sendable {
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
			return .success(sorted)
		} catch {
			return .failure(error.localizedDescription)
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
				return .success(entitlement)
			case .userCancelled:
				return .cancelled
			case .pending:
				return .pendingApproval
			case let .unverified(reason):
				return .failure(reason)
			}
		} catch {
			return .failure(error.localizedDescription)
		}
	}

	public func restorePurchases() async -> CPYRestoreResult {
		do {
			try await client.syncAppStore()
			let entitlement = await refreshEntitlements(forceBroadcast: true)
			return .success(entitlement)
		} catch {
			return .failure(error.localizedDescription)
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

	/// Explicitly begins listening to `Transaction.updates` if not already running.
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
		return CPYEntitlementResolver.resolve(records: records, now: now())
	}

	private func broadcast(_ state: CPYEntitlementState, force: Bool) {
		lock.lock()
		let changed = force || lastBroadcast != state
		if changed {
			lastBroadcast = state
		}
		let targets = changed ? Array(continuations.values) : []
		lock.unlock()

		targets.forEach { $0.yield(state) }
	}
}
