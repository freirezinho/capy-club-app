import Foundation

/// High-level subscription tier exposed to the UI layer.
public enum CPYSubscriptionTier: String, Equatable, Sendable, CaseIterable {
	/// Default tier without Pro access.
	case free = "FREE"
	/// Paid tier granting Pro access.
	case pro = "PRO"
}

/// Billing plan tiers ordered by ascending entitlement priority.
public enum CPYPlanType: String, Equatable, Comparable, Sendable, CaseIterable {
	/// Monthly auto-renewing subscription.
	case monthly = "MONTHLY"
	/// Annual auto-renewing subscription.
	case annual = "ANNUAL"
	/// Non-expiring one-time unlock.
	case lifetime = "LIFETIME"

	/// Numeric tie-break weight; higher values win when multiple entitlements are active.
	public var precedence: Int {
		switch self {
		case .monthly: return 1
		case .annual: return 2
		case .lifetime: return 3
		}
	}

	public static func < (lhs: CPYPlanType, rhs: CPYPlanType) -> Bool {
		lhs.precedence < rhs.precedence
	}
}

/// Storefront offering presented on the paywall.
public struct CPYSubscriptionOffering: Equatable, Sendable {
	/// Store product identifier.
	public let productId: String
	/// Billing plan mapped from ``productId``.
	public let planType: CPYPlanType
	/// Locale-formatted display price string.
	public let formattedPrice: String
	/// Raw numeric price in major currency units.
	public let priceDecimal: Double
	/// ISO 4217 currency code for ``priceDecimal``.
	public let currencyCode: String
	/// Length of an eligible free trial in days, or `nil` when unavailable.
	public let introOfferDays: Int?

	public init(
		productId: String,
		planType: CPYPlanType,
		formattedPrice: String,
		priceDecimal: Double,
		currencyCode: String,
		introOfferDays: Int? = nil
	) {
		self.productId = productId
		self.planType = planType
		self.formattedPrice = formattedPrice
		self.priceDecimal = priceDecimal
		self.currencyCode = currencyCode
		self.introOfferDays = introOfferDays
	}
}

/// Resolved subscription entitlement exposed to the domain and UI layers.
public enum CPYEntitlementState: Equatable, Sendable {
	/// No active Pro entitlement.
	case free
	/// Active Pro entitlement with its winning plan and optional expiration date (`nil` for non-expiring access).
	case pro(plan: CPYPlanType, expirationDate: Date?)

	/// Subscription tier corresponding to this state.
	public var tier: CPYSubscriptionTier {
		switch self {
		case .free: return .free
		case .pro: return .pro
		}
	}

	/// Whether this state grants Pro feature access.
	public var hasProAccess: Bool {
		if case .pro = self { return true }
		return false
	}
}

/// Normalized transaction snapshot consumed by ``CPYEntitlementResolver``.
public struct CPYEntitlementRecord: Equatable, Sendable {
	/// Store product identifier.
	public let productId: String
	/// Billing plan mapped from ``productId``.
	public let planType: CPYPlanType
	/// Expiration date, or `nil` when non-expiring.
	public let expirationDate: Date?
	/// Revocation or refund date; any non-nil value invalidates the record.
	public let revocationDate: Date?
	/// Whether the subscription remains active under a billing grace period.
	public let isInGracePeriod: Bool

	public init(
		productId: String,
		planType: CPYPlanType,
		expirationDate: Date? = nil,
		revocationDate: Date? = nil,
		isInGracePeriod: Bool = false
	) {
		self.productId = productId
		self.planType = planType
		self.expirationDate = expirationDate
		self.revocationDate = revocationDate
		self.isInGracePeriod = isInGracePeriod
	}
}

/// Result of fetching storefront offerings.
public enum CPYOfferingsResult: Equatable, Sendable {
	/// Offerings loaded successfully.
	case success([CPYSubscriptionOffering])
	/// Offerings request failed with a human-readable reason.
	case failure(String)
}

/// Result of an explicit purchase restoration request.
public enum CPYRestoreResult: Equatable, Sendable {
	/// Restoration completed with the resolved entitlement state.
	case success(CPYEntitlementState)
	/// Restoration failed with a human-readable reason.
	case failure(String)
}

/// Outcome of initiating a purchase flow.
public enum CPYPurchaseOutcome: Equatable, Sendable {
	/// Purchase verified and entitlements refreshed.
	case success(CPYEntitlementState)
	/// User dismissed or cancelled the purchase flow.
	case cancelled
	/// Purchase is awaiting external approval (for example, Ask to Buy).
	case pendingApproval
	/// Purchase failed or could not be verified with a human-readable reason.
	case failure(String)
}

/// Async Swift subscription port backed by StoreKit 2 or a test double.
public protocol CPYSubscriptionProvider: AnyObject, Sendable {
	/// Loads available storefront offerings.
	func fetchOfferings() async -> CPYOfferingsResult
	/// Checks introductory offer eligibility for the given product identifier.
	func isEligibleForIntroOffer(productId: String) async -> Bool
	/// Initiates a purchase flow for the given product identifier.
	func purchase(productId: String) async -> CPYPurchaseOutcome
	/// Restores prior purchases and returns the refreshed entitlement state.
	func restorePurchases() async -> CPYRestoreResult
	/// Returns an async stream emitting the current entitlement and subsequent changes.
	func observeEntitlements() -> AsyncStream<CPYEntitlementState>
}

/// Deterministic resolver that selects the winning active entitlement from raw records.
public enum CPYEntitlementResolver {
	/// Resolves the highest-priority active entitlement at `now`.
	///
	/// Revoked records are excluded. Lifetime, grace-period, and non-expiring records remain active;
	/// expiring records require `expirationDate > now`. Ties break by ``CPYPlanType`` precedence
	/// and then furthest expiration (`nil` treated as unbounded).
	public static func resolve(records: [CPYEntitlementRecord], now: Date = Date()) -> CPYEntitlementState {
		let active = records.filter { isActive($0, now: now) }
		guard let winner = active.max(by: isLowerPriority) else {
			return .free
		}
		return .pro(plan: winner.planType, expirationDate: winner.expirationDate)
	}

	private static func isActive(_ record: CPYEntitlementRecord, now: Date) -> Bool {
		if record.revocationDate != nil { return false }
		if record.planType == .lifetime { return true }
		if record.isInGracePeriod { return true }
		guard let expirationDate = record.expirationDate else { return true }
		return expirationDate > now
	}

	private static func isLowerPriority(_ lhs: CPYEntitlementRecord, _ rhs: CPYEntitlementRecord) -> Bool {
		if lhs.planType != rhs.planType {
			return lhs.planType < rhs.planType
		}
		let lhsExpiry = lhs.expirationDate ?? .distantFuture
		let rhsExpiry = rhs.expirationDate ?? .distantFuture
		return lhsExpiry < rhsExpiry
	}
}
