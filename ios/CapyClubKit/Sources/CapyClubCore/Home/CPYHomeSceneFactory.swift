import CapyClubShared
import CapyClubUI
import Foundation

/// Assembles the complete Home VIP scene connecting ``CapyClubCore`` logic to ``CapyClubUI`` views.
@MainActor
public enum CPYHomeSceneFactory {
	/// Builds a ``CPYHomeViewController`` wired with ``CPYHomeInteractor``,
	/// ``CPYHomePresenter``, and ``CPYHomeRouter``.
	public static func makeViewController(
		completeWorkoutUseCase: CPYCompleteWorkoutUseCase,
		deleteSessionUseCase: CPYDeleteSessionUseCase,
		reconcileWeeklyBonusUseCase: CPYReconcileWeeklyBonusUseCase,
		changeBus: CPYDomainChangeBus = CPYDomainChangeBus(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		initialState: CPYHomeState = CPYHomeState(),
		callbacks: CPYHomeRouterCallbacks = CPYHomeRouterCallbacks(),
		undoWindowSeconds: TimeInterval = CPYHomeInteractor.defaultUndoWindowSeconds,
		now: @escaping @Sendable () -> Date = { Date() },
		timeZoneProvider: @escaping @Sendable () -> TimeZone = { .current },
		subscriptionTierProvider: @escaping @MainActor () -> CPYSubscriptionTier = { .free },
		stampBalanceProvider: @escaping @MainActor () -> Int = { 0 },
		onExternalBatchClaim: (@MainActor (String) -> Void)? = nil,
		locale: Locale? = nil,
		autoLoad: Bool = true
	) -> CPYHomeViewController {
		let controller = CPYHomeViewController(autoLoadOnViewDidLoad: autoLoad)
		let presenter = CPYHomePresenter(locale: locale)
		let router = CPYHomeRouter(callbacks: callbacks)
		let interactor = CPYHomeInteractor(
			completeWorkoutUseCase: completeWorkoutUseCase,
			deleteSessionUseCase: deleteSessionUseCase,
			reconcileWeeklyBonusUseCase: reconcileWeeklyBonusUseCase,
			changeBus: changeBus,
			analytics: analytics,
			initialState: initialState,
			undoWindowSeconds: undoWindowSeconds,
			now: now,
			timeZoneProvider: timeZoneProvider,
			subscriptionTierProvider: subscriptionTierProvider,
			stampBalanceProvider: stampBalanceProvider,
			onExternalBatchClaim: onExternalBatchClaim,
			onOpenProPass: { [weak router] in router?.route(to: .proPass) },
			locale: locale,
			presenter: presenter
		)
		presenter.viewController = controller
		router.attach(to: controller)
		controller.interactor = interactor
		controller.router = router
		return controller
	}
}
