import CapyClubShared
import Foundation
import StoreKit

/// Mapping between StoreKit product identifiers and KMP plan types.
public struct CPYProductCatalog: Equatable, Sendable {
	/// Dictionary mapping each store product identifier to its corresponding ``CPYPlanType``.
	public let plansByProductId: [String: CPYPlanType]

	/// All product identifiers registered in this catalog.
	public var productIds: [String] { Array(plansByProductId.keys) }

	public init(plansByProductId: [String: CPYPlanType]) {
		self.plansByProductId = plansByProductId
	}

	/// Returns the plan type associated with `productId`, or `nil` if unrecognized.
	public func planType(for productId: String) -> CPYPlanType? {
		plansByProductId[productId]
	}
}

/// Verification outcome returned by ``CPYStoreKitClient/purchase(productId:)``.
public enum CPYStoreKitPurchaseResult: Equatable, Sendable {
	/// Transaction passed verification and was finished.
	case verified
	/// User cancelled the purchase sheet.
	case userCancelled
	/// Purchase is pending external approval.
	case pending
	/// Product was missing or transaction failed verification with a human-readable reason.
	case unverified(String)
}

/// Thin abstraction over StoreKit 2 APIs to keep ``CPYStoreKit2Adapter`` unit-testable.
public protocol CPYStoreKitClient: Sendable {
	/// Loads localized offerings matching products registered in `catalog`.
	func fetchOfferings(for catalog: CPYProductCatalog) async throws -> [CPYSubscriptionOffering]
	/// Returns whether the user is eligible for an introductory offer on `productId`.
	func isEligibleForIntroOffer(productId: String) async throws -> Bool
	/// Initiates a purchase for `productId` and returns its verification result.
	func purchase(productId: String) async throws -> CPYStoreKitPurchaseResult
	/// Reads verified current entitlements matching `catalog`, including grace-period status.
	func currentEntitlementRecords(for catalog: CPYProductCatalog) async -> [CPYEntitlementRecord]
	/// Emits a signal whenever StoreKit delivers an updated transaction.
	func transactionUpdates() -> AsyncStream<Void>
	/// Forces a StoreKit account sync (`AppStore.sync()`).
	func syncAppStore() async throws
}

/// Production ``CPYStoreKitClient`` backed directly by StoreKit 2.
public final class CPYStoreKit2Client: CPYStoreKitClient {
	public init() {}

	public func fetchOfferings(for catalog: CPYProductCatalog) async throws -> [CPYSubscriptionOffering] {
		let products = try await Product.products(for: catalog.productIds)
		return products.compactMap { product -> CPYSubscriptionOffering? in
			guard let planType = catalog.planType(for: product.id) else { return nil }
			let introDays = Self.introOfferDays(for: product.subscription?.introductoryOffer)
			return CPYSubscriptionOffering(
				productId: product.id,
				planType: planType,
				formattedPrice: product.displayPrice,
				priceDecimal: NSDecimalNumber(decimal: product.price).doubleValue,
				currencyCode: product.priceFormatStyle.currencyCode,
				introOfferDays: introDays.cpy.kotlinInt
			)
		}
	}

	public func isEligibleForIntroOffer(productId: String) async throws -> Bool {
		let products = try await Product.products(for: [productId])
		guard let product = products.first, let subscription = product.subscription else {
			return false
		}
		return await subscription.isEligibleForIntroOffer
	}

	public func purchase(productId: String) async throws -> CPYStoreKitPurchaseResult {
		let products = try await Product.products(for: [productId])
		guard let product = products.first else {
			return .unverified("Product not found: \(productId)")
		}
		let result = try await product.purchase()
		switch result {
		case let .success(verification):
			switch verification {
			case let .verified(transaction):
				await transaction.finish()
				return .verified
			case let .unverified(_, error):
				return .unverified(error.localizedDescription)
			}
		case .userCancelled:
			return .userCancelled
		case .pending:
			return .pending
		@unknown default:
			return .unverified("Unknown StoreKit purchase result")
		}
	}

	public func currentEntitlementRecords(for catalog: CPYProductCatalog) async -> [CPYEntitlementRecord] {
		var records: [CPYEntitlementRecord] = []
		let gracePeriodProductIds = await activeGracePeriodProductIds(for: catalog)

		for await verification in Transaction.currentEntitlements {
			guard case let .verified(transaction) = verification,
				let planType = catalog.planType(for: transaction.productID) else {
				continue
			}
			records.append(
				CPYEntitlementRecord(
					productId: transaction.productID,
					planType: planType,
					expirationEpochMs: transaction.expirationDate.cpy.epochMsKotlinLong,
					revocationEpochMs: transaction.revocationDate.cpy.epochMsKotlinLong,
					isInGracePeriod: gracePeriodProductIds.contains(transaction.productID)
				)
			)
		}
		return records
	}

	public func transactionUpdates() -> AsyncStream<Void> {
		AsyncStream { continuation in
			let task = Task {
				for await result in Transaction.updates {
					if case let .verified(transaction) = result {
						await transaction.finish()
					}
					continuation.yield(())
				}
				continuation.finish()
			}
			continuation.onTermination = { _ in task.cancel() }
		}
	}

	public func syncAppStore() async throws {
		try await AppStore.sync()
	}

	private func activeGracePeriodProductIds(for catalog: CPYProductCatalog) async -> Set<String> {
		guard let products = try? await Product.products(for: catalog.productIds) else {
			return []
		}
		var inGrace = Set<String>()
		for product in products {
			guard let subscription = product.subscription,
				let statuses = try? await subscription.status else {
				continue
			}
			if statuses.contains(where: { $0.state == .inGracePeriod }) {
				inGrace.insert(product.id)
			}
		}
		return inGrace
	}

	private static func introOfferDays(for offer: Product.SubscriptionOffer?) -> Int? {
		guard let offer, offer.paymentMode == .freeTrial else { return nil }
		let period = offer.period
		switch period.unit {
		case .day: return period.value
		case .week: return period.value * 7
		case .month: return period.value * 30
		case .year: return period.value * 365
		@unknown default: return nil
		}
	}
}
