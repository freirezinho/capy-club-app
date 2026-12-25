import CapyClubShared
import Foundation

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
