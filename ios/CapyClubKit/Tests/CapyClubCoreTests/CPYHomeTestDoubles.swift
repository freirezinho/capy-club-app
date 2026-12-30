import CapyClubCore
import CapyClubShared
import CapyClubUI
import Foundation

final class CPYHomeNoOpSnapshotHook: CPYWidgetSnapshotHook {
	func onSnapshotUpdated(snapshot: CPYWidgetSnapshot) {}
}

final class CPYHomeAnalyticsSpy: CPYAnalyticsProvider {
	private(set) var events: [CPYAnalyticsEvent] = []
	private(set) var userProperties: [String: CPYAnalyticsValue] = [:]

	func track(event: CPYAnalyticsEvent) {
		events.append(event)
	}

	func setUserProperties(properties: [String: CPYAnalyticsValue]) {
		userProperties.merge(properties) { _, new in new }
	}

	func resetAnonymousId() {
		userProperties.removeAll()
	}
}

@MainActor
final class CPYHomePresenterSpy: CPYHomePresentationLogic {
	private(set) var presentedStates: [CPYHomeState] = []

	func present(state: CPYHomeState) {
		presentedStates.append(state)
	}
}

@MainActor
final class CPYHomeDatabaseHarness {
	let database: CapyClubDatabase
	let executor: CPYSerialDatabaseExecutor
	let changeBus = CPYDomainChangeBus()
	let analytics = CPYHomeAnalyticsSpy()
	let presenter = CPYHomePresenterSpy()
	let snapshotBuilder: CPYBuildWidgetSnapshotUseCase
	let completeWorkoutUseCase: CPYCompleteWorkoutUseCase
	let deleteSessionUseCase: CPYDeleteSessionUseCase
	let reconcileWeeklyBonusUseCase: CPYReconcileWeeklyBonusUseCase

	init(weeklyGoal: Int32 = 1, onboardedDateIso: String = "2026-12-01", baseDate: Date) {
		let factory = CPYDatabaseFactory()
		let dbName = "capy-home-test-\(UUID().uuidString).sqlite"
		let db = factory.create(path: dbName)
		let exec = CPYSerialDatabaseExecutor(database: db)
		let economyEngine = CPYDefaultEconomyAndPauseEngine()
		let economyConfig = CPYEconomyConfig(
			baseWorkoutStamps: 10,
			dailyBaseCap: 2,
			weeklyTargetStamps: 60,
			pauseReturnThresholdDays: 7,
			muscleMemoryBonusPerWorkout: 5,
			muscleMemoryDurationWorkouts: 3
		)
		let ingestionConfig = Self.defaultIngestionConfig()
		let catalog = CPYInMemoryCosmeticCatalog(items: [])
		let hook = CPYHomeNoOpSnapshotHook()
		let builder = CPYBuildWidgetSnapshotUseCase(
			executor: exec,
			economyEngine: economyEngine,
			cosmeticCatalog: catalog,
			defaultMascotName: "Boba",
			defaultWeeklyGoal: weeklyGoal
		)

		let engines = CPYCompleteWorkoutEngines(
			ingestionEngine: CPYDefaultWorkoutIngestionEngine(config: ingestionConfig),
			evolutionEngine: CPYDefaultEvolutionEngine(),
			economyEngine: economyEngine,
			evolutionConfig: CPYEvolutionPresets.shared.v09DefaultConfig(),
			economyConfig: economyConfig
		)

		self.database = db
		self.executor = exec
		self.snapshotBuilder = builder
		self.completeWorkoutUseCase = CPYCompleteWorkoutUseCase(
			executor: exec,
			widgetSnapshotBuilder: builder,
			engines: engines,
			changeBus: changeBus,
			widgetSnapshotHook: hook
		)
		self.deleteSessionUseCase = CPYDeleteSessionUseCase(
			executor: exec,
			widgetSnapshotBuilder: builder,
			economyEngine: economyEngine,
			economyConfig: economyConfig,
			changeBus: changeBus,
			widgetSnapshotHook: hook
		)
		self.reconcileWeeklyBonusUseCase = CPYReconcileWeeklyBonusUseCase(
			executor: exec,
			widgetSnapshotBuilder: builder,
			economyEngine: economyEngine,
			economyConfig: economyConfig,
			changeBus: changeBus,
			widgetSnapshotHook: hook
		)

		Self.seedProfile(in: db, weeklyGoal: weeklyGoal, onboardedDateIso: onboardedDateIso, baseDate: baseDate)
	}

	private static func defaultIngestionConfig() -> CPYIngestionConfig {
		CPYIngestionConfig(
			minLiveWorkoutDurationSeconds: 180,
			adaptiveCapMinSeconds: 1_800,
			adaptiveCapMaxSeconds: 14_400,
			adaptiveCapDefaultSeconds: 5_400,
			adaptiveCapMinHistoryCount: 5,
			adaptiveCapMultiplier: 2.0,
			defaultDailyStepThreshold: 5_000,
			minAutoWalkDurationSeconds: 600,
			walkingMinimumDayMaxSeconds: 1_200,
			dedupWindowMillis: 1_800_000
		)
	}

	private static func seedProfile(in db: CapyClubDatabase, weeklyGoal: Int32, onboardedDateIso: String, baseDate: Date) {
		let baseMs = baseDate.cpy.epochMs
		for session in db.sessionsQueries.selectAllActiveSessions().executeAsList() {
			_ = db.sessionsQueries.softDeleteSession(deletedAt: KotlinLong(longLong: baseMs), id: session.id)
		}
		_ = db.userProfileQueries.upsertProfile(
			id: "DEFAULT_PROFILE",
			onboarded_at_epoch_ms: baseMs - 86_400_000 * 14,
			onboarded_date_iso: onboardedDateIso,
			week_start_day: 1,
			pending_week_start_day: nil,
			unlocked_stage_number: 1,
			unlocked_node_id: "1",
			active_path: nil,
			stage3_banner_deferred: 0,
			guard_36_plus_shown: 0,
			return_bonus_remaining: 0,
			pro_card_dismissed_at_epoch_ms: nil,
			pro_expired_banner_pending: 0,
			last_path_switch_epoch_ms: nil,
			courtesy_switch_expires_epoch_ms: nil,
			updated_at: baseMs
		)
		_ = db.userPreferenceKvQueries.upsertPreference(
			key: CPYUserPreferenceKeys.shared.WEEKLY_GOAL,
			value_: "\(weeklyGoal)",
			updated_at: baseMs
		)
	}

	func makeInteractor(
		now: @escaping @Sendable () -> Date,
		initialState: CPYHomeState = CPYHomeState(),
		undoWindowSeconds: TimeInterval = 5.0
	) -> CPYHomeInteractor {
		CPYHomeInteractor(
			completeWorkoutUseCase: completeWorkoutUseCase,
			deleteSessionUseCase: deleteSessionUseCase,
			reconcileWeeklyBonusUseCase: reconcileWeeklyBonusUseCase,
			changeBus: changeBus,
			analytics: analytics,
			initialState: initialState,
			undoWindowSeconds: undoWindowSeconds,
			now: now,
			timeZoneProvider: { TimeZone(secondsFromGMT: 0) ?? .current },
			sessionIdGenerator: { UUID().uuidString },
			presenter: presenter
		)
	}

	func activeSessionCount() -> Int {
		database.sessionsQueries.selectAllActiveSessions().executeAsList().count
	}
}
