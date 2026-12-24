import Foundation

/// Business logic contract for the paywall VIP scene.
@MainActor
public protocol CPYPaywallBusinessLogic: CPYBusinessLogic {
	/// Begins fetching storefront offerings and introductory offer eligibility.
	func loadPaywall()
	/// Selects the offering matching `productId`.
	func selectPlan(productId: String)
	/// Updates whether the user opted in to the 2-day pre-trial-end reminder.
	func setTrialReminderOptedIn(_ optedIn: Bool)
	/// Starts purchasing the currently selected offering.
	func purchaseSelectedPlan()
	/// Explicitly restores prior purchases via StoreKit.
	func restorePurchases()
	/// Dismisses the paywall and records dismissal telemetry.
	func dismissPaywall()
}

/// VIP interactor coordinating subscriptions, trial reminders, and paywall telemetry.
@MainActor
public final class CPYPaywallInteractor: CPYInteractor<CPYPaywallPresentationLogic>, CPYPaywallBusinessLogic {
	private static let expectedSkuCount = CPYPlanType.allCases.count

	private let context: CPYPaywallContext
	private let subscriptionProvider: CPYSubscriptionProvider
	private let notificationScheduler: CPYNotificationScheduling
	private let analytics: CPYPaywallAnalyticsTracking
	private let locale: Locale?
	private let now: @Sendable () -> Date

	/// Latest unformatted paywall state managed by this interactor.
	public private(set) var state = CPYPaywallState()

	private var appearedAt: Date?
	private var hasTrackedView = false
	private var hasDismissed = false
	private var activeTask: Task<Void, Never>?

	/// Creates a paywall interactor with injectable store, notification, analytics, and clock dependencies.
	public init(
		context: CPYPaywallContext,
		subscriptionProvider: CPYSubscriptionProvider,
		notificationScheduler: CPYNotificationScheduling = CPYNotificationScheduler(),
		analytics: CPYPaywallAnalyticsTracking = CPYNoOpPaywallAnalytics(),
		locale: Locale? = nil,
		now: @escaping @Sendable () -> Date = { Date() },
		presenter: CPYPaywallPresentationLogic? = nil
	) {
		self.context = context
		self.subscriptionProvider = subscriptionProvider
		self.notificationScheduler = notificationScheduler
		self.analytics = analytics
		self.locale = locale
		self.now = now
		super.init(presenter: presenter)
	}

	/// Presents the skeleton loading state immediately and starts fetching offerings asynchronously.
	public func loadPaywall() {
		prepareForLoad()
		activeTask?.cancel()
		activeTask = Task { [weak self] in
			await self?.performOfferingsFetch()
		}
	}

	/// Loads storefront offerings and introductory eligibility, awaiting completion.
	public func loadPaywallAsync() async {
		prepareForLoad()
		await performOfferingsFetch()
	}

	/// Selects the offering with `productId` when available and no purchase is in flight.
	public func selectPlan(productId: String) {
		guard !state.isPurchasing, state.offerings.contains(where: { $0.productId == productId }) else { return }
		state.selectedProductId = productId
		presenter?.present(state: state)
	}

	/// Updates the opt-in flag for the 2-day pre-trial-end reminder notification.
	public func setTrialReminderOptedIn(_ optedIn: Bool) {
		state.isTrialReminderOptedIn = optedIn
		presenter?.present(state: state)
	}

	/// Starts purchasing the selected offering asynchronously.
	public func purchaseSelectedPlan() {
		activeTask = Task { [weak self] in
			await self?.purchaseSelectedPlanAsync()
		}
	}

	/// Purchases the selected offering and awaits the terminal outcome.
	public func purchaseSelectedPlanAsync() async {
		guard state.loadState == .loaded,
			!state.isPurchasing,
			!state.isRestoring,
			let offering = selectedOffering else {
			return
		}

		state.isPurchasing = true
		state.statusBanner = .none
		presenter?.present(state: state)

		let outcome = await subscriptionProvider.purchase(productId: offering.productId)
		state.isPurchasing = false

		await handlePurchaseOutcome(outcome, for: offering)
	}

	/// Starts an explicit Restore Purchases flow asynchronously.
	public func restorePurchases() {
		activeTask = Task { [weak self] in
			await self?.restorePurchasesAsync()
		}
	}

	/// Restores prior purchases and awaits completion.
	public func restorePurchasesAsync() async {
		guard !state.isPurchasing, !state.isRestoring else { return }

		state.isRestoring = true
		state.statusBanner = .none
		presenter?.present(state: state)

		let result = await subscriptionProvider.restorePurchases()
		state.isRestoring = false

		switch result {
		case let .success(entitlement) where entitlement.hasProAccess:
			state.statusBanner = .restoreSuccess
			analytics.track(.restorePurchasesAttempted(result: "success"))
			presenter?.present(state: state)
			presenter?.presentProUnlocked(entitlement)
		case .success:
			state.statusBanner = .restoreEmpty
			analytics.track(.restorePurchasesAttempted(result: "no_active_entitlement"))
			presenter?.present(state: state)
		case let .failure(reason):
			state.statusBanner = .error(reason)
			analytics.track(.restorePurchasesAttempted(result: "failure"))
			presenter?.present(state: state)
		}
	}

	/// Dismisses the paywall immediately (even during skeleton load) and tracks dismissal telemetry.
	public func dismissPaywall() {
		guard !hasDismissed else { return }
		hasDismissed = true
		activeTask?.cancel()
		activeTask = nil

		let elapsed = max(0, Int(now().timeIntervalSince(appearedAt ?? now())))
		analytics.track(
			.paywallDismissed(
				duringSkeletonLoad: state.loadState == .loading,
				timeOnPaywallSec: elapsed
			)
		)
		presenter?.presentDismiss()
	}

	private var selectedOffering: CPYSubscriptionOffering? {
		guard let selectedId = state.selectedProductId else { return state.offerings.first }
		return state.offerings.first { $0.productId == selectedId }
	}

	private func prepareForLoad() {
		if appearedAt == nil {
			appearedAt = now()
		}
		state.loadState = .loading
		state.loadErrorMessage = nil
		state.statusBanner = .none
		presenter?.present(state: state)
	}

	private func performOfferingsFetch() async {
		let result = await subscriptionProvider.fetchOfferings()
		guard !Task.isCancelled, !hasDismissed else { return }

		switch result {
		case let .success(rawOfferings) where !rawOfferings.isEmpty:
			let ordered = Self.orderOfferings(rawOfferings)
			var trialEligible = false
			if let annual = ordered.first(where: { $0.planType == .annual }) {
				trialEligible = await subscriptionProvider.isEligibleForIntroOffer(productId: annual.productId)
			}
			guard !Task.isCancelled, !hasDismissed else { return }

			state.loadState = .loaded
			state.offerings = ordered
			state.isTrialEligible = trialEligible
			state.selectedProductId = Self.defaultSelectedProductId(from: ordered)
			state.loadErrorMessage = nil

			if !hasTrackedView {
				hasTrackedView = true
				analytics.track(
					.paywallViewed(
						triggerSource: context.triggerSource,
						sourceTab: context.sourceTab,
						sourceItemId: context.sourceItemId,
						isTrialEligible: trialEligible,
						partialSkuLoad: ordered.count < Self.expectedSkuCount
					)
				)
			}
			presenter?.present(state: state)
		case .success:
			state.loadState = .error
			state.loadErrorMessage = nil
			presenter?.present(state: state)
		case let .failure(reason):
			state.loadState = .error
			state.loadErrorMessage = reason
			presenter?.present(state: state)
		}
	}

	private func handlePurchaseOutcome(_ outcome: CPYPurchaseOutcome, for offering: CPYSubscriptionOffering) async {
		let isAnnualTrial = offering.planType == .annual
			&& state.isTrialEligible
			&& (offering.introOfferDays ?? 0) > 0
		let optedInForTrialReminder = isAnnualTrial && state.isTrialReminderOptedIn
		let planName = offering.planType.rawValue.lowercased()

		switch outcome {
		case let .success(entitlement):
			analytics.track(
				.purchaseOutcome(
					outcome: "success",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			if entitlement.hasProAccess, optedInForTrialReminder, let trialDays = offering.introOfferDays {
				await scheduleTrialReminderIfPossible(trialDays: trialDays)
			}
			presenter?.present(state: state)
			if entitlement.hasProAccess {
				presenter?.presentProUnlocked(entitlement)
			}
		case .cancelled:
			state.statusBanner = .none
			analytics.track(
				.purchaseOutcome(
					outcome: "cancelled",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			presenter?.present(state: state)
		case .pendingApproval:
			state.statusBanner = .pendingApproval
			analytics.track(
				.purchaseOutcome(
					outcome: "pending_approval",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			presenter?.present(state: state)
		case let .failure(reason):
			state.statusBanner = .error(reason)
			analytics.track(
				.purchaseOutcome(
					outcome: "failure",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			presenter?.present(state: state)
		}
	}

	private func scheduleTrialReminderIfPossible(trialDays: Int) async {
		if await notificationScheduler.permissionStatus() == .notDetermined {
			_ = await notificationScheduler.requestPermission()
		}
		let current = now()
		let trialEnd = current.addingTimeInterval(TimeInterval(trialDays) * CPYNotificationScheduler.secondsPerDay)
		_ = try? await notificationScheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: current,
			locale: locale
		)
	}

	private static func orderOfferings(_ offerings: [CPYSubscriptionOffering]) -> [CPYSubscriptionOffering] {
		offerings.sorted { displayOrder($0.planType) < displayOrder($1.planType) }
	}

	private static func displayOrder(_ planType: CPYPlanType) -> Int {
		switch planType {
		case .annual: return 0
		case .monthly: return 1
		case .lifetime: return 2
		}
	}

	private static func defaultSelectedProductId(from offerings: [CPYSubscriptionOffering]) -> String? {
		offerings.first { $0.planType == .annual }?.productId ?? offerings.first?.productId
	}
}
