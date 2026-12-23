import Foundation

public enum CPYSubscriptionTier: String, Equatable, Sendable, CaseIterable {
	case free = "FREE"
	case pro = "PRO"
}

public enum CPYPlanType: String, Equatable, Comparable, Sendable, CaseIterable {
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

	public static func < (lhs: CPYPlanType, rhs: CPYPlanType) -> Bool {
		lhs.precedence < rhs.precedence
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

public enum CPYEntitlementState: Equatable, Sendable {
	case free
	case pro(plan: CPYPlanType, expirationDate: Date?)

	public var tier: CPYSubscriptionTier {
		switch self {
		case .free: return .free
		case .pro: return .pro
		}
	}

	public var hasProAccess: Bool {
		if case .pro = self { return true }
		return false
	}
}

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

public protocol CPYSubscriptionProvider: AnyObject, Sendable {
	func fetchOfferings() async -> CPYOfferingsResult
	func isEligibleForIntroOffer(productId: String) async -> Bool
	func purchase(productId: String) async -> CPYPurchaseOutcome
	func restorePurchases() async -> CPYRestoreResult
	func observeEntitlements() -> AsyncStream<CPYEntitlementState>
}

public enum CPYEntitlementResolver {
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
