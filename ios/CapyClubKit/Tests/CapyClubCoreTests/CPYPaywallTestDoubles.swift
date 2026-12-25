import CapyClubCore
import CapyClubShared
@testable import CapyClubUI
import Foundation
import UIKit
import UserNotifications

@MainActor
func simulateTap(on control: UIControl) {
	control.enumerateEventHandlers { action, _, event, _ in
		if event.contains(.primaryActionTriggered) || event.contains(.touchUpInside) {
			action?.performWithSender(control, target: nil)
		}
	}
}

actor FakePaywallSubscriptionProvider: CapyClubCore.CPYSubscriptionProvider {
	var offeringsResult: CPYOfferingsResult = CPYOfferingsResultSuccess(offerings: [])
	var introEligibility: [String: Bool] = [:]
	var purchaseOutcome: CPYPurchaseOutcome = CPYPurchaseOutcomeCancelled.shared
	var restoreResult: CPYRestoreResult = CPYRestoreResultSuccess(entitlement: CPYEntitlementStateFree.shared)
	private(set) var purchasedProductIds: [String] = []
	private(set) var restoreCallCount = 0

	func setOfferings(_ result: CPYOfferingsResult) {
		offeringsResult = result
	}

	func setIntroEligibility(_ map: [String: Bool]) {
		introEligibility = map
	}

	func setPurchaseOutcome(_ outcome: CPYPurchaseOutcome) {
		purchaseOutcome = outcome
	}

	func setRestoreResult(_ result: CPYRestoreResult) {
		restoreResult = result
	}

	func fetchOfferings() async -> CPYOfferingsResult {
		offeringsResult
	}

	func isEligibleForIntroOffer(productId: String) async -> Bool {
		introEligibility[productId] ?? false
	}

	func purchase(productId: String) async -> CPYPurchaseOutcome {
		purchasedProductIds.append(productId)
		return purchaseOutcome
	}

	func restorePurchases() async -> CPYRestoreResult {
		restoreCallCount += 1
		return restoreResult
	}

	nonisolated func observeEntitlements() -> AsyncStream<CPYEntitlementState> {
		AsyncStream { continuation in
			continuation.yield(CPYEntitlementStateFree.shared)
			continuation.finish()
		}
	}
}

actor SpyPaywallNotificationCenterClient: CPYNotificationCenterClient {
	var status: CPYNotificationPermissionStatus = .granted
	var grantedOnRequest = true
	private(set) var requestPermissionCount = 0
	private(set) var addedRequests: [UNNotificationRequest] = []

	func setStatus(_ newStatus: CPYNotificationPermissionStatus) {
		status = newStatus
	}

	func authorizationStatus() async -> CPYNotificationPermissionStatus {
		status
	}

	func requestAuthorization() async -> Bool {
		requestPermissionCount += 1
		status = grantedOnRequest ? .granted : .denied
		return grantedOnRequest
	}

	func add(_ request: UNNotificationRequest) async throws {
		addedRequests.append(request)
	}

	nonisolated func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {}

	nonisolated func removeAllPendingNotificationRequests() {}

	func pendingNotificationIdentifiers() async -> [String] {
		addedRequests.map(\.identifier)
	}
}

final class SpyPaywallAnalytics: CPYAnalyticsProvider {
	private(set) var events: [CPYAnalyticsEvent] = []

	func track(event: CPYAnalyticsEvent) {
		events.append(event)
	}

	func setUserProperties(properties: [String: CPYAnalyticsValue]) {}

	func resetAnonymousId() {}
}

enum PaywallFixtures {
	static let annualId = "com.capyclub.pro.annual"
	static let monthlyId = "com.capyclub.pro.monthly"
	static let lifetimeId = "com.capyclub.pro.lifetime"
	static let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

	static let fullOfferings: [CPYSubscriptionOffering] = [
		CPYSubscriptionOffering(
			productId: monthlyId,
			planType: .monthly,
			formattedPrice: "$4.99",
			priceDecimal: 4.99,
			currencyCode: "USD",
			introOfferDays: nil
		),
		CPYSubscriptionOffering(
			productId: annualId,
			planType: .annual,
			formattedPrice: "$29.99",
			priceDecimal: 29.99,
			currencyCode: "USD",
			introOfferDays: KotlinInt(int: 7)
		),
		CPYSubscriptionOffering(
			productId: lifetimeId,
			planType: .lifetime,
			formattedPrice: "$79.99",
			priceDecimal: 79.99,
			currencyCode: "USD",
			introOfferDays: nil
		)
	]

	static let context = CPYPaywallContext(
		triggerSource: "storefront",
		sourceTab: "head",
		sourceItemId: "crown_gold",
		regionTier: "tier_1"
	)
}
