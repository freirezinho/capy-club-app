import Foundation

/// Subscription tier mirroring shared KMP `SubscriptionTier`.
public enum CPYSubscriptionTier: String, Equatable, Sendable, CaseIterable {
	case free = "FREE"
	case pro = "PRO"
}

/// Subscription plan type ordered by entitlement precedence (`lifetime > annual > monthly`).
public enum CPYPlanType: String, Equatable, Sendable, CaseIterable {
	case monthly = "MONTHLY"
	case annual = "ANNUAL"
	case lifetime = "LIFETIME"

	public var precedence: Int {
		switch self {
		case .monthly: return 1
		case .annual: return 2
		case .lifetime: return 3
		}
	}
}

public struct CPYSubscriptionOffering: Equatable, Sendable {
	public let productId: String
	public let planType: CPYPlanType
	public let formattedPrice: String
	public let priceDecimal: Double
	public let currencyCode: String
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

public struct CPYEntitlementState: Equatable, Sendable {
	public let tier: CPYSubscriptionTier
	public let activePlan: CPYPlanType?
	public let expirationDate: Date?

	public var hasProAccess: Bool { tier != .free }

	public static let free = CPYEntitlementState(tier: .free, activePlan: nil, expirationDate: nil)

	public init(tier: CPYSubscriptionTier, activePlan: CPYPlanType?, expirationDate: Date?) {
		self.tier = tier
		self.activePlan = activePlan
		self.expirationDate = expirationDate
	}
}

/// Raw entitlement snapshot mapped from StoreKit 2 (or any other store adapter).
public struct CPYEntitlementRecord: Equatable, Sendable {
	public let productId: String
	public let planType: CPYPlanType
	public let expirationDate: Date?
	public let revocationDate: Date?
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

public enum CPYOfferingsResult: Equatable, Sendable {
	case success([CPYSubscriptionOffering])
	case failure(String)
}

public enum CPYRestoreResult: Equatable, Sendable {
	case success(CPYEntitlementState)
	case failure(String)
}

public enum CPYPurchaseOutcome: Equatable, Sendable {
	case success(CPYEntitlementState)
	case cancelled
	case pendingApproval
	case failure(String)
}

/// Platform-native async monetization port matching TDD Section 3.2.4.
public protocol CPYSubscriptionProvider: AnyObject, Sendable {
	func fetchOfferings() async -> CPYOfferingsResult
	func isEligibleForIntroOffer(productId: String) async -> Bool
	func purchase(productId: String) async -> CPYPurchaseOutcome
	func restorePurchases() async -> CPYRestoreResult
	func observeEntitlements() -> AsyncStream<CPYEntitlementState>
}

/// Deterministic entitlement resolver shared by adapters and tests.
///
/// Rules:
/// - Revoked records (`revocationDate != nil`) are excluded immediately.
/// - `lifetime` records never expire unless revoked.
/// - Grace-period records retain `pro` access even after `expirationDate`.
/// - Precedence is strictly `lifetime > annual > monthly`.
/// - Ties within the same plan prefer non-expiring or latest `expirationDate`.
public enum CPYEntitlementResolver {
	public static func resolve(records: [CPYEntitlementRecord], now: Date = Date()) -> CPYEntitlementState {
		let active = records.filter { isActive($0, now: now) }
		guard let winner = active.max(by: isLowerPriority) else {
			return .free
		}
		return CPYEntitlementState(
			tier: .pro,
			activePlan: winner.planType,
			expirationDate: winner.expirationDate
		)
	}

	private static func isActive(_ record: CPYEntitlementRecord, now: Date) -> Bool {
		if record.revocationDate != nil { return false }
		if record.planType == .lifetime { return true }
		if record.isInGracePeriod { return true }
		guard let expirationDate = record.expirationDate else { return true }
		return expirationDate > now
	}

	private static func isLowerPriority(_ lhs: CPYEntitlementRecord, _ rhs: CPYEntitlementRecord) -> Bool {
		if lhs.planType.precedence != rhs.planType.precedence {
			return lhs.planType.precedence < rhs.planType.precedence
		}
		let lhsExpiry = lhs.expirationDate ?? .distantFuture
		let rhsExpiry = rhs.expirationDate ?? .distantFuture
		return lhsExpiry < rhsExpiry
	}
}
