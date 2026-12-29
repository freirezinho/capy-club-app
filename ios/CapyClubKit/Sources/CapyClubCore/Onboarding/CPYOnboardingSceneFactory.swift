import CapyClubShared
import CapyClubUI
import Foundation

/// Assembles the complete 3-step onboarding VIP scene connecting ``CapyClubCore`` logic to ``CapyClubUI`` views.
@MainActor
public enum CPYOnboardingSceneFactory {
	/// Builds a ``CPYOnboardingViewController`` wired with ``CPYOnboardingInteractor``,
	/// ``CPYOnboardingPresenter``, and ``CPYOnboardingRouter``.
	public static func makeViewController(
		databaseExecutor: CPYSerialDatabaseExecutor,
		healthAuthorizer: CPYOnboardingHealthAuthorizing = CPYNoOpOnboardingHealthAuthorizer(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		widgetSnapshotBuilder: CPYBuildWidgetSnapshotUseCase? = nil,
		widgetSnapshotHook: CPYWidgetSnapshotHook? = nil,
		defaultMascotName: String? = nil,
		callbacks: CPYOnboardingRouterCallbacks = CPYOnboardingRouterCallbacks(),
		onDidComplete: (@MainActor (CPYOnboardingCompletion) -> Void)? = nil,
		locale: Locale? = nil,
		calendar: Calendar = .current,
		now: @escaping @Sendable () -> Date = { Date() },
		autoStart: Bool = true
	) -> CPYOnboardingViewController {
		let controller = CPYOnboardingViewController(autoStartOnViewDidLoad: autoStart)
		let presenter = CPYOnboardingPresenter(locale: locale)
		let interactor = CPYOnboardingInteractor(
			databaseExecutor: databaseExecutor,
			healthAuthorizer: healthAuthorizer,
			analytics: analytics,
			widgetSnapshotBuilder: widgetSnapshotBuilder,
			widgetSnapshotHook: widgetSnapshotHook,
			defaultMascotName: defaultMascotName,
			locale: locale,
			calendar: calendar,
			now: now,
			onDidComplete: onDidComplete,
			presenter: presenter
		)
		let router = CPYOnboardingRouter(callbacks: callbacks)

		presenter.viewController = controller
		router.attach(to: controller)
		controller.interactor = interactor
		controller.router = router
		return controller
	}
}
