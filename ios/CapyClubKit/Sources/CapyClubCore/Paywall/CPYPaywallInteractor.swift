import CapyClubShared
import CapyClubUI
import Foundation

/// VIP interactor coordinating KMP subscriptions, notification reminders, and privacy-safe paywall analytics.
@MainActor
public final class CPYPaywallInteractor: CPYInteractor<CPYPaywallPresentationLogic>, CPYPaywallBusinessLogic {
	private static let expectedSkuCount = CPYPlanType.allCases.count
	private static let millisPerDay: Int64 = 86_400_000

	private let context: CPYPaywallContext
	private let subscriptionProvider: CPYSubscriptionProvider
	private let notificationScheduler: CPYNotificationScheduler
	private let analytics: CPYAnalyticsProvider
	private let onDidUnlockPro: (@MainActor (CPYEntitlementState) -> Void)?
	private let locale: Locale?
	private let now: @Sendable () -> Date

	/// Latest pure UI paywall state forwarded to the presenter.
	public private(set) var state = CPYPaywallState()
	/// Raw KMP offerings loaded from ``CPYSubscriptionProvider``.
	public private(set) var offerings: [CPYSubscriptionOffering] = []

	private var appearedAt: Date?
	private var hasTrackedView = false
	private var hasDismissed = false
	private var activeTask: Task<Void, Never>?

	/// Creates a paywall interactor with injectable store, notification, KMP analytics, and clock dependencies.
	public init(
		context: CPYPaywallContext,
		subscriptionProvider: CPYSubscriptionProvider,
		notificationScheduler: CPYNotificationScheduler = CPYNotificationScheduler(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		onDidUnlockPro: (@MainActor (CPYEntitlementState) -> Void)? = nil,
		locale: Locale? = nil,
		now: @escaping @Sendable () -> Date = { Date() },
		presenter: CPYPaywallPresentationLogic? = nil
	) {
		self.context = context
		self.subscriptionProvider = subscriptionProvider
		self.notificationScheduler = notificationScheduler
		self.analytics = analytics
		self.onDidUnlockPro = onDidUnlockPro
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
		guard !state.isPurchasing, offerings.contains(where: { $0.productId == productId }) else { return }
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

		switch onEnum(of: result) {
		case let .success(success):
			if success.entitlement.hasProAccess {
				state.statusBanner = .restoreSuccess
				analytics.track(event: CPYAnalyticsEventRestorePurchasesAttempted(result: "success"))
				presenter?.present(state: state)
				emitProUnlocked(success.entitlement)
			} else {
				state.statusBanner = .restoreEmpty
				analytics.track(event: CPYAnalyticsEventRestorePurchasesAttempted(result: "no_active_entitlement"))
				presenter?.present(state: state)
			}
		case let .failure(failure):
			state.statusBanner = .error(failure.reason)
			analytics.track(event: CPYAnalyticsEventRestorePurchasesAttempted(result: "failure"))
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
			event: CPYAnalyticsEventPaywallDismissed(
				duringSkeletonLoad: state.loadState == .loading,
				timeOnPaywallSec: Int32(elapsed)
			)
		)
		presenter?.presentDismiss()
	}

	private var selectedOffering: CPYSubscriptionOffering? {
		guard let selectedId = state.selectedProductId else { return offerings.first }
		return offerings.first { $0.productId == selectedId }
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

		switch onEnum(of: result) {
		case let .success(success) where !success.offerings.isEmpty:
			let ordered = Self.orderOfferings(success.offerings)
			var trialEligible = false
			if let annual = ordered.first(where: { $0.planType == .annual }) {
				trialEligible = await subscriptionProvider.isEligibleForIntroOffer(productId: annual.productId)
			}
			guard !Task.isCancelled, !hasDismissed else { return }

			offerings = ordered
			state.loadState = .loaded
			state.offerings = ordered.map(Self.mapToPlanInput)
			state.isTrialEligible = trialEligible
			state.selectedProductId = Self.defaultSelectedProductId(from: ordered)
			state.loadErrorMessage = nil

			if !hasTrackedView {
				hasTrackedView = true
				analytics.track(
					event: CPYAnalyticsEventPaywallViewed(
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
			offerings = []
			state.offerings = []
			state.loadState = .error
			state.loadErrorMessage = nil
			presenter?.present(state: state)
		case let .failure(failure):
			offerings = []
			state.offerings = []
			state.loadState = .error
			state.loadErrorMessage = failure.reason
			presenter?.present(state: state)
		}
	}

	private func handlePurchaseOutcome(_ outcome: CPYPurchaseOutcome, for offering: CPYSubscriptionOffering) async {
		let trialDays = offering.introOfferDays.cpy.swiftInt
		let isAnnualTrial = offering.planType == .annual
			&& state.isTrialEligible
			&& (trialDays ?? 0) > 0
		let optedInForTrialReminder = isAnnualTrial && state.isTrialReminderOptedIn
		let planName = Self.mapPlanKind(offering.planType).accessibilityKey

		switch onEnum(of: outcome) {
		case let .success(success):
			let entitlement = success.entitlement
			analytics.track(
				event: CPYAnalyticsEventPurchaseOutcomeTracked(
					outcome: "success",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			if entitlement.hasProAccess, optedInForTrialReminder, let days = trialDays {
				await scheduleTrialReminderIfPossible(trialDays: days)
			}
			presenter?.present(state: state)
			if entitlement.hasProAccess {
				emitProUnlocked(entitlement)
			}
		case .cancelled:
			state.statusBanner = .none
			analytics.track(
				event: CPYAnalyticsEventPurchaseOutcomeTracked(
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
				event: CPYAnalyticsEventPurchaseOutcomeTracked(
					outcome: "pending_approval",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			presenter?.present(state: state)
		case let .failure(failure):
			state.statusBanner = .error(failure.reason)
			analytics.track(
				event: CPYAnalyticsEventPurchaseOutcomeTracked(
					outcome: "failure",
					plan: planName,
					regionTier: context.regionTier,
					trialReminderOptedIn: optedInForTrialReminder
				)
			)
			presenter?.present(state: state)
		}
	}

	private func emitProUnlocked(_ entitlement: CPYEntitlementState) {
		onDidUnlockPro?(entitlement)
		if case let .pro(pro) = onEnum(of: entitlement) {
			presenter?.presentProUnlocked(Self.mapPlanKind(pro.plan))
		}
	}

	private func scheduleTrialReminderIfPossible(trialDays: Int) async {
		if await notificationScheduler.permissionStatus() == .notDetermined {
			_ = await notificationScheduler.requestPermission()
		}
		let current = now()
		let trialEnd = Date.cpy.from(epochMs: current.cpy.epochMs + Int64(trialDays) * Self.millisPerDay)
		_ = try? await notificationScheduler.scheduleTrialEndingReminder(
			optedIn: true,
			trialEndsAt: trialEnd,
			now: current,
			locale: locale
		)
	}

	private static func mapToPlanInput(_ offering: CPYSubscriptionOffering) -> CPYPaywallPlanInput {
		CPYPaywallPlanInput(
			productId: offering.productId,
			planKind: mapPlanKind(offering.planType),
			formattedPrice: offering.formattedPrice,
			priceDecimal: Decimal(offering.priceDecimal),
			introOfferDays: offering.introOfferDays.cpy.swiftInt
		)
	}

	private static func mapPlanKind(_ planType: CPYPlanType) -> CPYPaywallPlanKind {
		switch planType {
		case .annual: return .annual
		case .monthly: return .monthly
		case .lifetime: return .lifetime
		}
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
