import Foundation

/// Presentation context describing how the paywall was triggered.
public struct CPYPaywallContext: CPYModel, Equatable {
	/// Entry point that opened the paywall (for example, `storefront` or `settings`).
	public let triggerSource: String
	/// Optional originating storefront tab identifier.
	public let sourceTab: String?
	/// Optional originating cosmetic item identifier.
	public let sourceItemId: String?
	/// Storefront pricing region tier identifier emitted in purchase telemetry.
	public let regionTier: String

	/// Creates a paywall presentation context.
	public init(
		triggerSource: String,
		sourceTab: String? = nil,
		sourceItemId: String? = nil,
		regionTier: String = "default"
	) {
		self.triggerSource = triggerSource
		self.sourceTab = sourceTab
		self.sourceItemId = sourceItemId
		self.regionTier = regionTier
	}
}

/// Analytics events emitted exclusively by the paywall scene.
public enum CPYPaywallAnalyticsEvent: Equatable, Sendable {
	/// Fired once storefront offerings finish loading and the paywall is visible.
	case paywallViewed(
		triggerSource: String,
		sourceTab: String?,
		sourceItemId: String?,
		isTrialEligible: Bool,
		partialSkuLoad: Bool
	)
	/// Fired when the user closes the paywall without completing a purchase.
	case paywallDismissed(duringSkeletonLoad: Bool, timeOnPaywallSec: Int)
	/// Fired when a purchase attempt finishes with a terminal result.
	case purchaseOutcome(outcome: String, plan: String, regionTier: String, trialReminderOptedIn: Bool)
	/// Fired when an explicit Restore Purchases attempt finishes.
	case restorePurchasesAttempted(result: String)

	/// Wire-format event name matching the shared analytics catalog.
	public var eventName: String {
		switch self {
		case .paywallViewed: return "paywall_viewed"
		case .paywallDismissed: return "paywall_dismissed"
		case .purchaseOutcome: return "purchase_outcome"
		case .restorePurchasesAttempted: return "restore_purchases_attempted"
		}
	}
}

/// Narrow analytics port consumed by the paywall interactor.
@MainActor
public protocol CPYPaywallAnalyticsTracking {
	/// Records a typed paywall analytics event.
	func track(_ event: CPYPaywallAnalyticsEvent)
}

/// Default no-op paywall analytics tracker used in tests and previews.
public struct CPYNoOpPaywallAnalytics: CPYPaywallAnalyticsTracking, Sendable {
	/// Creates a no-op paywall analytics tracker.
	public nonisolated init() {}

	/// Discards `event`.
	public nonisolated func track(_ event: CPYPaywallAnalyticsEvent) {}
}

/// Narrow notification scheduling port used by the paywall for opt-in trial reminders.
public protocol CPYNotificationScheduling: Sendable {
	/// Returns the current platform notification permission status.
	func permissionStatus() async -> CPYNotificationPermissionStatus
	/// Prompts the user for local notification permission and returns whether access was granted.
	func requestPermission() async -> Bool
	/// Schedules a 2-day pre-trial-end reminder when the user opted in and permission is granted.
	@discardableResult
	func scheduleTrialEndingReminder(
		optedIn: Bool,
		trialEndsAt: Date,
		now: Date,
		locale: Locale?
	) async throws -> CPYNotificationScheduleResult
}

extension CPYNotificationScheduler: CPYNotificationScheduling {}

/// Pure pricing calculation helpers for the paywall.
public enum CPYPaywallPricing {
	/// Computes the whole-percentage savings of an annual plan relative to 12 monthly payments.
	///
	/// Evaluates `1 - (annualPrice / (monthlyPrice * 12))` rounded to the nearest integer percent,
	/// returning `nil` when either price is non-positive or savings are not strictly above `0%`.
	public static func annualSavingsPercent(monthlyPrice: Decimal, annualPrice: Decimal) -> Int? {
		guard monthlyPrice > 0, annualPrice > 0 else { return nil }
		let yearlyMonthlyTotal = monthlyPrice * Decimal(12)
		guard yearlyMonthlyTotal > 0 else { return nil }
		var rawPercent = (Decimal(1) - (annualPrice / yearlyMonthlyTotal)) * Decimal(100)
		var rounded = Decimal()
		NSDecimalRound(&rounded, &rawPercent, 0, .plain)
		let percent = NSDecimalNumber(decimal: rounded).intValue
		return percent > 0 ? percent : nil
	}
}

/// Loading lifecycle state of the paywall offerings.
public enum CPYPaywallLoadState: Equatable, Sendable {
	/// Offerings are being fetched and skeleton placeholders are shown.
	case loading
	/// At least one storefront offering loaded and can be selected.
	case loaded
	/// Offerings could not be retrieved from the store.
	case error
}

/// Transient feedback banner displayed on the paywall.
public enum CPYPaywallStatusBanner: Equatable, Sendable {
	/// No banner is displayed.
	case none
	/// Purchase is awaiting external Ask to Buy approval.
	case pendingApproval
	/// Restore Purchases succeeded and activated Pro Pass.
	case restoreSuccess
	/// Restore Purchases finished with no active Pro entitlement.
	case restoreEmpty
	/// A purchase or restore failed with an explanatory message.
	case error(String)
}

/// Unformatted interactor state forwarded to the paywall presenter.
public struct CPYPaywallState: CPYModel, Equatable {
	/// Current offerings loading state.
	public var loadState: CPYPaywallLoadState
	/// Storefront offerings ordered for presentation.
	public var offerings: [CPYSubscriptionOffering]
	/// Product identifier of the currently selected plan, if any.
	public var selectedProductId: String?
	/// Whether the user is eligible for an introductory offer on the annual plan.
	public var isTrialEligible: Bool
	/// Whether the user opted in to the 2-day pre-trial-end reminder.
	public var isTrialReminderOptedIn: Bool
	/// Whether a purchase request is currently in flight.
	public var isPurchasing: Bool
	/// Whether a restore purchases request is currently in flight.
	public var isRestoring: Bool
	/// Active status banner displayed to the user.
	public var statusBanner: CPYPaywallStatusBanner
	/// Underlying error description when ``loadState`` is ``CPYPaywallLoadState/error``.
	public var loadErrorMessage: String?

	/// Creates a paywall state snapshot.
	public init(
		loadState: CPYPaywallLoadState = .loading,
		offerings: [CPYSubscriptionOffering] = [],
		selectedProductId: String? = nil,
		isTrialEligible: Bool = false,
		isTrialReminderOptedIn: Bool = false,
		isPurchasing: Bool = false,
		isRestoring: Bool = false,
		statusBanner: CPYPaywallStatusBanner = .none,
		loadErrorMessage: String? = nil
	) {
		self.loadState = loadState
		self.offerings = offerings
		self.selectedProductId = selectedProductId
		self.isTrialEligible = isTrialEligible
		self.isTrialReminderOptedIn = isTrialReminderOptedIn
		self.isPurchasing = isPurchasing
		self.isRestoring = isRestoring
		self.statusBanner = statusBanner
		self.loadErrorMessage = loadErrorMessage
	}
}

/// Display model for a single selectable subscription or lifetime card.
public struct CPYPaywallOfferingDisplayModel: CPYModel, Equatable {
	/// Store product identifier.
	public let productId: String
	/// Billing plan tier represented by this card.
	public let planType: CPYPlanType
	/// Localized plan title.
	public let title: String
	/// Store-localized formatted price string.
	public let priceText: String
	/// Localized billing cadence text.
	public let periodText: String
	/// Dynamic savings badge text when annual savings exceed `0%`, or `nil`.
	public let savingsBadgeText: String?
	/// Introductory free trial badge text when eligible, or `nil`.
	public let trialBadgeText: String?
	/// Whether this plan is currently selected.
	public let isSelected: Bool

	/// Creates a display model for a single offering card.
	public init(
		productId: String,
		planType: CPYPlanType,
		title: String,
		priceText: String,
		periodText: String,
		savingsBadgeText: String? = nil,
		trialBadgeText: String? = nil,
		isSelected: Bool = false
	) {
		self.productId = productId
		self.planType = planType
		self.title = title
		self.priceText = priceText
		self.periodText = periodText
		self.savingsBadgeText = savingsBadgeText
		self.trialBadgeText = trialBadgeText
		self.isSelected = isSelected
	}
}

/// Complete display view model rendered by ``CPYPaywallViewController``.
public struct CPYPaywallViewModel: CPYModel, Equatable {
	/// Current loading lifecycle state.
	public let loadState: CPYPaywallLoadState
	/// Pro Pass header pill copy.
	public let badgeText: String
	/// Headline title copy.
	public let title: String
	/// Supporting value-proposition subtitle copy.
	public let subtitle: String
	/// Accessibility label for the close (`×`) button.
	public let closeAccessibilityLabel: String
	/// Whether the close (`×`) button is interactive (always `true`).
	public let isCloseEnabled: Bool
	/// Formatted offering cards to render when loaded.
	public let offerings: [CPYPaywallOfferingDisplayModel]
	/// Whether the opt-in 2-day trial reminder row should be visible.
	public let showsTrialReminderToggle: Bool
	/// Current on/off value of the opt-in trial reminder switch.
	public let isTrialReminderEnabled: Bool
	/// Title for the opt-in trial reminder row.
	public let trialReminderTitle: String
	/// Supporting copy for the opt-in trial reminder row.
	public let trialReminderSubtitle: String
	/// Label for the primary purchase button.
	public let primaryCtaTitle: String
	/// Whether the primary purchase button is currently interactive.
	public let isPrimaryCtaEnabled: Bool
	/// Whether a purchase request is currently running.
	public let isPurchasing: Bool
	/// Active status banner kind.
	public let statusBanner: CPYPaywallStatusBanner
	/// Localized banner message corresponding to ``statusBanner``, or `nil`.
	public let statusBannerMessage: String?
	/// Label for the Restore Purchases button.
	public let restoreTitle: String
	/// Whether the Restore Purchases button is interactive.
	public let isRestoreEnabled: Bool
	/// Label for the Terms of Use link button.
	public let termsTitle: String
	/// Label for the Privacy Policy link button.
	public let privacyTitle: String
	/// Localized error message shown when ``loadState`` is ``CPYPaywallLoadState/error``.
	public let errorMessage: String?
	/// Label for the retry button in the error state.
	public let retryTitle: String
	/// Optional introductory trial pricing disclosure shown strictly when eligible.
	public let trialDisclosureText: String?
	/// Auto-renewal and cancellation legal disclosure text.
	public let subscriptionTermsText: String
	/// Lifetime Apple Account ownership and local-first storage legal disclosure text.
	public let lifetimeAndStorageNoticeText: String

	/// Creates a complete paywall view model.
	public init(
		loadState: CPYPaywallLoadState,
		badgeText: String,
		title: String,
		subtitle: String,
		closeAccessibilityLabel: String,
		isCloseEnabled: Bool,
		offerings: [CPYPaywallOfferingDisplayModel],
		showsTrialReminderToggle: Bool,
		isTrialReminderEnabled: Bool,
		trialReminderTitle: String,
		trialReminderSubtitle: String,
		primaryCtaTitle: String,
		isPrimaryCtaEnabled: Bool,
		isPurchasing: Bool,
		statusBanner: CPYPaywallStatusBanner,
		statusBannerMessage: String?,
		restoreTitle: String,
		isRestoreEnabled: Bool,
		termsTitle: String,
		privacyTitle: String,
		errorMessage: String?,
		retryTitle: String,
		trialDisclosureText: String?,
		subscriptionTermsText: String,
		lifetimeAndStorageNoticeText: String
	) {
		self.loadState = loadState
		self.badgeText = badgeText
		self.title = title
		self.subtitle = subtitle
		self.closeAccessibilityLabel = closeAccessibilityLabel
		self.isCloseEnabled = isCloseEnabled
		self.offerings = offerings
		self.showsTrialReminderToggle = showsTrialReminderToggle
		self.isTrialReminderEnabled = isTrialReminderEnabled
		self.trialReminderTitle = trialReminderTitle
		self.trialReminderSubtitle = trialReminderSubtitle
		self.primaryCtaTitle = primaryCtaTitle
		self.isPrimaryCtaEnabled = isPrimaryCtaEnabled
		self.isPurchasing = isPurchasing
		self.statusBanner = statusBanner
		self.statusBannerMessage = statusBannerMessage
		self.restoreTitle = restoreTitle
		self.isRestoreEnabled = isRestoreEnabled
		self.termsTitle = termsTitle
		self.privacyTitle = privacyTitle
		self.errorMessage = errorMessage
		self.retryTitle = retryTitle
		self.trialDisclosureText = trialDisclosureText
		self.subscriptionTermsText = subscriptionTermsText
		self.lifetimeAndStorageNoticeText = lifetimeAndStorageNoticeText
	}
}
