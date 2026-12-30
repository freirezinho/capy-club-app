import CapyClubShared
import CapyClubUI
import Foundation

/// VIP interactor coordinating Home snapshot updates, 2-tap today-only logging,
/// 5-second undo deletion, weekly bonus reconciliation, and privacy-safe analytics.
@MainActor
public final class CPYHomeInteractor: CPYInteractor<CPYHomePresentationLogic>, CPYHomeBusinessLogic {
	/// Duration in seconds that the non-blocking undo banner remains active after a quick log.
	public static let defaultUndoWindowSeconds: TimeInterval = 5.0
	/// Default stage identifier used to resolve StageAnchor transforms on Home.
	public static let defaultStageId = "home"

	private let completeWorkoutUseCase: CPYCompleteWorkoutUseCase
	private let deleteSessionUseCase: CPYDeleteSessionUseCase
	private let reconcileWeeklyBonusUseCase: CPYReconcileWeeklyBonusUseCase
	private let changeBus: CPYDomainChangeBus
	private let analytics: CPYAnalyticsProvider
	private let undoWindowSeconds: TimeInterval
	private let now: @Sendable () -> Date
	private let timeZoneProvider: @Sendable () -> TimeZone
	private let sessionIdGenerator: @Sendable () -> String
	private let subscriptionTierProvider: @MainActor () -> CPYSubscriptionTier
	private let stampBalanceProvider: @MainActor () -> Int
	private let onExternalBatchClaim: (@MainActor (String) -> Void)?
	private let onOpenProPass: (@MainActor () -> Void)?
	private let locale: Locale?

	/// Latest pure UI Home state forwarded to the presenter.
	public private(set) var state: CPYHomeState
	/// Latest `CPYWidgetSnapshot` applied to Home.
	public private(set) var latestSnapshot: CPYWidgetSnapshot?
	/// Most recent sanitized analytics payload recorded when `isHealthKitBackedSteps` applies.
	public private(set) var lastAnalyticsPayload: CPYAnalyticsPayload?

	private var busSubscription: CPYCancellable?
	private var undoExpirationTask: Task<Void, Never>?
	private var previousWeeklyCompleted = 0
	private var weeklyGoalMetEmittedForCount: Int?

	/// Creates a Home interactor wired to KMP use cases, the domain change bus, and analytics.
	public init(
		completeWorkoutUseCase: CPYCompleteWorkoutUseCase,
		deleteSessionUseCase: CPYDeleteSessionUseCase,
		reconcileWeeklyBonusUseCase: CPYReconcileWeeklyBonusUseCase,
		changeBus: CPYDomainChangeBus = CPYDomainChangeBus(),
		analytics: CPYAnalyticsProvider = CPYNoOpAnalyticsAdapter(),
		initialState: CPYHomeState = CPYHomeState(),
		undoWindowSeconds: TimeInterval = CPYHomeInteractor.defaultUndoWindowSeconds,
		now: @escaping @Sendable () -> Date = { Date() },
		timeZoneProvider: @escaping @Sendable () -> TimeZone = { .current },
		sessionIdGenerator: @escaping @Sendable () -> String = { UUID().uuidString },
		subscriptionTierProvider: @escaping @MainActor () -> CPYSubscriptionTier = { .free },
		stampBalanceProvider: @escaping @MainActor () -> Int = { 0 },
		onExternalBatchClaim: (@MainActor (String) -> Void)? = nil,
		onOpenProPass: (@MainActor () -> Void)? = nil,
		locale: Locale? = nil,
		presenter: CPYHomePresentationLogic? = nil
	) {
		self.completeWorkoutUseCase = completeWorkoutUseCase
		self.deleteSessionUseCase = deleteSessionUseCase
		self.reconcileWeeklyBonusUseCase = reconcileWeeklyBonusUseCase
		self.changeBus = changeBus
		self.analytics = analytics
		self.state = initialState
		self.undoWindowSeconds = undoWindowSeconds
		self.now = now
		self.timeZoneProvider = timeZoneProvider
		self.sessionIdGenerator = sessionIdGenerator
		self.subscriptionTierProvider = subscriptionTierProvider
		self.stampBalanceProvider = stampBalanceProvider
		self.onExternalBatchClaim = onExternalBatchClaim
		self.onOpenProPass = onOpenProPass
		self.locale = locale
		self.previousWeeklyCompleted = initialState.weeklyCompleted
		super.init(presenter: presenter)
	}

	deinit {
		busSubscription?.cancel()
		undoExpirationTask?.cancel()
	}

	/// Subscribes to ``CPYDomainChangeBus``, reconciles pending weekly bonuses, and presents the initial Home state.
	public func loadHome() {
		subscribeToChangeBusIfNeeded()
		reconcileWeeklyBonus()
		presenter?.present(state: state)
	}

	/// Reconciles pending weekly rested rhythm bonuses and refreshes the displayed snapshot.
	public func reconcileWeeklyBonus() {
		let current = now()
		let request = CPYReconcileWeeklyBonusRequest(
			nowEpochMs: current.cpy.epochMs,
			tier: subscriptionTierProvider(),
			tzOffsetMinutes: Int32(currentTzOffsetMinutes())
		)
		let result = reconcileWeeklyBonusUseCase.execute(request: request)
		apply(snapshot: result.widgetSnapshot, nowMs: current.cpy.epochMs, balance: stampBalanceProvider())
		presenter?.present(state: state)
	}

	/// Logs a 2-tap today-only retroactive workout for `modality`.
	public func logTodayWorkout(modality: CPYHomeWorkoutModality) {
		logTodayWorkout(modality: modality, isHealthKitBackedSteps: false)
	}

	/// Logs a 2-tap today-only retroactive workout with explicit HealthKit-backed steps privacy tagging.
	public func logTodayWorkout(modality: CPYHomeWorkoutModality, isHealthKitBackedSteps: Bool) {
		guard !state.isLogging else { return }
		state.isLogging = true
		state.errorMessage = nil
		presenter?.present(state: state)

		let current = now()
		let nowMs = current.cpy.epochMs
		let todayIso = CPYHomeMapping.isoDateString(from: current, timeZone: timeZoneProvider())
		let sessionId = sessionIdGenerator()
		let input = CPYCompleteWorkoutInputRetroactiveLog(
			modality: CPYHomeMapping.mapModality(modality),
			dateIso: todayIso,
			todayIso: todayIso,
			loggedAtEpochMs: nowMs
		)
		let request = CPYCompleteWorkoutRequest(
			sessionId: sessionId,
			workoutInput: input,
			nowEpochMs: nowMs,
			tier: subscriptionTierProvider(),
			tzOffsetMinutes: Int32(currentTzOffsetMinutes()),
			deferStage3Banner: false
		)

		let result = completeWorkoutUseCase.execute(request: request)
		state.isLogging = false
		switch onEnum(of: result) {
		case let .accepted(accepted):
			let priorCompleted = previousWeeklyCompleted
			let breakdown = accepted.receipt.payoutBreakdown
			let mmStamps = CPYHomeMapping.muscleMemoryStamps(from: breakdown.muscleMemoryPayout)
			let totalEarned = Int(breakdown.baseStamps) + Int(breakdown.restedBonusOutcome?.bonusStamps ?? 0) + mmStamps
			let source = CPYWorkoutLoggedSourceRetroactiveLog(
				modality: CPYHomeMapping.mapModality(modality), isMinimumDay: false
			)
			let event = CPYAnalyticsEventWorkoutLogged(source: source, muscleMemoryBonusApplied: mmStamps > 0)
			track(event: event, isHealthKitBackedSteps: isHealthKitBackedSteps)
			apply(snapshot: accepted.widgetSnapshot, nowMs: nowMs, balance: Int(accepted.receipt.newBalance))
			emitWeeklyGoalMetIfCrossed(previousCompleted: priorCompleted, snapshot: accepted.widgetSnapshot)
			activateUndoBanner(sessionId: sessionId, modality: modality, stampsEarned: totalEarned)
			presenter?.present(state: state)
		case .rejected:
			state.errorMessage = CPYL10n.tr(CPYL10n.Key.homeErrorLogFailed, locale: locale)
			presenter?.present(state: state)
		}
	}

	/// Claims today's Steps Tier 2b Minimum Day check-in with Guideline 5.1.3 privacy stripping.
	public func claimStepsMinimumDay() {
		guard !state.isLogging else { return }
		state.isLogging = true
		state.errorMessage = nil
		presenter?.present(state: state)

		let current = now()
		let nowMs = current.cpy.epochMs
		let todayIso = CPYHomeMapping.isoDateString(from: current, timeZone: timeZoneProvider())
		let input = CPYCompleteWorkoutInputStepsMinimumDay(todayIso: todayIso, loggedAtEpochMs: nowMs)
		let request = CPYCompleteWorkoutRequest(
			sessionId: sessionIdGenerator(),
			workoutInput: input,
			nowEpochMs: nowMs,
			tier: subscriptionTierProvider(),
			tzOffsetMinutes: Int32(currentTzOffsetMinutes()),
			deferStage3Banner: false
		)
		let result = completeWorkoutUseCase.execute(request: request)
		state.isLogging = false
		switch onEnum(of: result) {
		case let .accepted(accepted):
			let priorCompleted = previousWeeklyCompleted
			let mmStamps = CPYHomeMapping.muscleMemoryStamps(from: accepted.receipt.payoutBreakdown.muscleMemoryPayout)
			let event = CPYAnalyticsEventWorkoutLogged(
				source: CPYWorkoutLoggedSourcePassiveClaim.shared, muscleMemoryBonusApplied: mmStamps > 0
			)
			track(event: event, isHealthKitBackedSteps: true)
			markStepsCandidateClaimed()
			apply(snapshot: accepted.widgetSnapshot, nowMs: nowMs, balance: Int(accepted.receipt.newBalance))
			emitWeeklyGoalMetIfCrossed(previousCompleted: priorCompleted, snapshot: accepted.widgetSnapshot)
			presenter?.present(state: state)
		case .rejected:
			state.errorMessage = CPYL10n.tr(CPYL10n.Key.homeErrorLogFailed, locale: locale)
			presenter?.present(state: state)
		}
	}

	/// Soft-deletes the workout associated with the active 5-second undo banner.
	public func undoLastWorkout() {
		guard case let .active(sessionId, _, _) = state.undoBanner else { return }
		cancelUndoTimer()
		state.undoBanner = .none

		let current = now()
		let request = CPYDeleteSessionRequest(
			sessionId: sessionId,
			nowEpochMs: current.cpy.epochMs,
			photoPolicy: .keepOnDate,
			tier: subscriptionTierProvider(),
			tzOffsetMinutes: Int32(currentTzOffsetMinutes())
		)
		let result = deleteSessionUseCase.execute(request: request)
		if case let .deleted(deleted) = onEnum(of: result) {
			apply(snapshot: deleted.widgetSnapshot, nowMs: current.cpy.epochMs, balance: Int(deleted.newBalance))
		}
		presenter?.present(state: state)
	}

	/// Replaces the priority card candidates evaluated for the single Home slot.
	public func setPriorityCandidates(_ candidates: [CPYHomePriorityCardCandidate]) {
		state.priorityCandidates = candidates
		presenter?.present(state: state)
	}

	/// Handles an action emitted by the active priority slot card.
	public func handlePriorityCardAction(_ action: CPYHomePriorityCardAction) {
		switch action {
		case let .claimExternalBatch(id):
			onExternalBatchClaim?(id)
		case .claimStepsMinimumDay:
			claimStepsMinimumDay()
		case .openProPass:
			onOpenProPass?()
		}
	}

	/// Immediately cancels the active undo banner timer without deleting the logged session.
	public func cancelUndoTimer() {
		undoExpirationTask?.cancel()
		undoExpirationTask = nil
	}

	private func subscribeToChangeBusIfNeeded() {
		guard busSubscription == nil else { return }
		busSubscription = changeBus.subscribe { [weak self] event in
			Task { @MainActor [weak self] in
				self?.handleDomainEvent(event)
			}
		}
	}

	private func handleDomainEvent(_ event: CPYDomainChangeEvent) {
		let nowMs = now().cpy.epochMs
		switch onEnum(of: event) {
		case let .widgetSnapshotUpdated(updated):
			apply(snapshot: updated.snapshot, nowMs: nowMs, balance: state.stampBalance)
			presenter?.present(state: state)
		case let .workoutCompleted(completed):
			state.stampBalance = Int(completed.balance)
			presenter?.present(state: state)
		case let .sessionDeleted(deleted):
			state.stampBalance = Int(deleted.balance)
			presenter?.present(state: state)
		case .weeklyBonusReconciled:
			state.restedBonusReady = true
			presenter?.present(state: state)
		default:
			break
		}
	}

	private func apply(snapshot: CPYWidgetSnapshot, nowMs: Int64, balance: Int) {
		latestSnapshot = snapshot
		state.mascotName = snapshot.mascotName
		state.stageId = snapshot.stageId
		state.moodKind = CPYHomeMapping.mapMood(snapshot.moodState)
		state.weeklyCompleted = Int(snapshot.weeklyCompleted)
		state.weeklyGoal = Int(snapshot.weeklyGoal)
		state.stampBalance = balance
		state.isGlowActive = (snapshot.glowExpiresAtEpochMs.cpy.swiftInt64 ?? 0) > nowMs
		state.restedBonusReady = snapshot.restedBonusReady
		state.isProUser = snapshot.tier == .pro
		state.renderLayers = CPYHomeMapping.resolveRenderLayers(
			from: snapshot,
			stageId: Self.defaultStageId
		)
		previousWeeklyCompleted = Int(snapshot.weeklyCompleted)
	}

	private func emitWeeklyGoalMetIfCrossed(previousCompleted: Int, snapshot: CPYWidgetSnapshot) {
		let completed = Int(snapshot.weeklyCompleted)
		let goal = Int(snapshot.weeklyGoal)
		guard previousCompleted < goal,
			completed >= goal,
			weeklyGoalMetEmittedForCount != goal else {
			return
		}
		weeklyGoalMetEmittedForCount = goal
		let event = CPYAnalyticsEventWeeklyGoalMet(
			weeklyGoal: Int32(goal),
			restedBonusEarned: snapshot.restedBonusReady
		)
		track(event: event, isHealthKitBackedSteps: false)
	}

	private func track(event: CPYAnalyticsEvent, isHealthKitBackedSteps: Bool) {
		let sanitized = CPYAnalyticsGuardrailMapper.shared.sanitize(event: event, isIos: true)
		lastAnalyticsPayload = CPYAnalyticsGuardrailMapper.shared.toPayload(
			event: sanitized,
			isHealthKitBackedSteps: isHealthKitBackedSteps,
			isIos: true
		)
		analytics.track(event: sanitized)
	}

	private func activateUndoBanner(sessionId: String, modality: CPYHomeWorkoutModality, stampsEarned: Int) {
		cancelUndoTimer()
		state.undoBanner = .active(sessionId: sessionId, modality: modality, stampsEarned: stampsEarned)
		let delayNanos = UInt64(max(undoWindowSeconds, 0) * 1_000_000_000)
		guard delayNanos > 0 else { return }
		undoExpirationTask = Task { [weak self] in
			try? await Task.sleep(nanoseconds: delayNanos)
			guard !Task.isCancelled else { return }
			self?.state.undoBanner = .none
			if let currentState = self?.state {
				self?.presenter?.present(state: currentState)
			}
		}
	}

	private func markStepsCandidateClaimed() {
		state.priorityCandidates = state.priorityCandidates.map { candidate in
			if case let .stepsMinimumDay(currentSteps, goalSteps, _) = candidate {
				return .stepsMinimumDay(currentSteps: currentSteps, goalSteps: goalSteps, isClaimed: true)
			}
			return candidate
		}
	}

	private func currentTzOffsetMinutes() -> Int {
		timeZoneProvider().secondsFromGMT(for: now()) / 60
	}
}

private enum CPYHomeMapping {
	private static let modalityLookup: [CPYHomeWorkoutModality: CPYWorkoutModality] = [
		.weightlifting: .weightlifting,
		.running: .running,
		.walking: .walking,
		.cycling: .cycling,
		.yoga: .yoga,
		.calisthenics: .calisthenics,
		.swimming: .swimming,
		.pilates: .pilates,
		.mobility: .mobility,
		.crossTraining: .crossTraining,
		.other: .other
	]

	static func resolveRenderLayers(from snapshot: CPYWidgetSnapshot, stageId: String) -> [CPYShareCardRenderLayer] {
		var inputs: [CPYCosmeticLayerInput] = []
		if let scene = snapshot.equippedSceneAsset {
			inputs.append(CPYCosmeticLayerInput(slot: .scene, assetRef: scene))
		}
		if let head = snapshot.equippedHeadAsset {
			inputs.append(CPYCosmeticLayerInput(slot: .head, assetRef: head))
		}
		return CPYStageAnchorLayout.renderLayers(stageId: stageId, layers: inputs)
	}

	static func mapMood(_ mood: CPYMoodState) -> CPYHomeMoodKind {
		switch mood {
		case .activeGlow, .normal: return .vibrant
		case .chilling: return .chilling
		case .cozy: return .cozy
		}
	}

	static func mapModality(_ modality: CPYHomeWorkoutModality) -> CPYWorkoutModality {
		modalityLookup[modality] ?? .other
	}

	static func muscleMemoryStamps(from payout: CPYMuscleMemoryPayout) -> Int {
		switch onEnum(of: payout) {
		case let .triggered(triggered): return Int(triggered.stamps)
		case let .bonus(bonus): return Int(bonus.stamps)
		case .none: return 0
		}
	}

	static func isoDateString(from date: Date, timeZone: TimeZone) -> String {
		let formatter = DateFormatter()
		formatter.calendar = Calendar(identifier: .gregorian)
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.timeZone = timeZone
		formatter.dateFormat = "yyyy-MM-dd"
		return formatter.string(from: date)
	}
}
