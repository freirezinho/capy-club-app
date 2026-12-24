@testable import CapyClubUI
import Foundation
import UIKit

@MainActor
func simulateTap(on control: UIControl) {
	control.enumerateEventHandlers { action, _, event, _ in
		if event.contains(.primaryActionTriggered) || event.contains(.touchUpInside) {
			action?.performWithSender(control, target: nil)
		}
	}
}

actor FakePaywallSubscriptionProvider: CPYSubscriptionProvider {
	var offeringsResult: CPYOfferingsResult = .success([])
	var introEligibility: [String: Bool] = [:]
	var purchaseOutcome: CPYPurchaseOutcome = .cancelled
	var restoreResult: CPYRestoreResult = .success(.free)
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
			continuation.yield(.free)
			continuation.finish()
		}
	}
}

actor SpyPaywallNotificationScheduler: CPYNotificationScheduling {
	struct ScheduledCall: Equatable, Sendable {
		let optedIn: Bool
		let trialEndsAt: Date
		let now: Date
		let localeIdentifier: String?
	}

	var status: CPYNotificationPermissionStatus = .granted
	var grantedOnRequest = true
	private(set) var requestPermissionCount = 0
	private(set) var scheduledCalls: [ScheduledCall] = []

	func setPermissionStatus(_ newStatus: CPYNotificationPermissionStatus) {
		status = newStatus
	}

	func permissionStatus() async -> CPYNotificationPermissionStatus {
		status
	}

	func requestPermission() async -> Bool {
		requestPermissionCount += 1
		status = grantedOnRequest ? .granted : .denied
		return grantedOnRequest
	}

	func scheduleTrialEndingReminder(
		optedIn: Bool,
		trialEndsAt: Date,
		now: Date,
		locale: Locale?
	) async throws -> CPYNotificationScheduleResult {
		scheduledCalls.append(
			ScheduledCall(
				optedIn: optedIn,
				trialEndsAt: trialEndsAt,
				now: now,
				localeIdentifier: locale?.identifier
			)
		)
		return .skippedNotOptedIn
	}
}

@MainActor
final class SpyPaywallAnalytics: CPYPaywallAnalyticsTracking {
	private(set) var events: [CPYPaywallAnalyticsEvent] = []

	func track(_ event: CPYPaywallAnalyticsEvent) {
		events.append(event)
	}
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
			currencyCode: "USD"
		),
		CPYSubscriptionOffering(
			productId: annualId,
			planType: .annual,
			formattedPrice: "$29.99",
			priceDecimal: 29.99,
			currencyCode: "USD",
			introOfferDays: 7
		),
		CPYSubscriptionOffering(
			productId: lifetimeId,
			planType: .lifetime,
			formattedPrice: "$79.99",
			priceDecimal: 79.99,
			currencyCode: "USD"
		)
	]

	static let context = CPYPaywallContext(
		triggerSource: "storefront",
		sourceTab: "head",
		sourceItemId: "crown_gold",
		regionTier: "tier_1"
	)
}
