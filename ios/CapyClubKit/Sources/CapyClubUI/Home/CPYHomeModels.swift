import Foundation

/// Visual mood state rendered by the Home mascot stage.
public enum CPYHomeMoodKind: String, CaseIterable, Equatable, Sendable {
	/// Active and energized mood after recent workouts.
	case vibrant
	/// Relaxed mood during normal rest intervals.
	case chilling
	/// Warm, calm mood during an extended pause.
	case cozy
}

/// Pure UI workout modality identifiers selectable in the 2-tap today-only logger.
public enum CPYHomeWorkoutModality: String, CaseIterable, Equatable, Sendable {
	/// Strength or resistance training.
	case weightlifting
	/// Running session.
	case running
	/// Walking session.
	case walking
	/// Cycling session.
	case cycling
	/// Yoga session.
	case yoga
	/// Bodyweight or calisthenics training.
	case calisthenics
	/// Swimming session.
	case swimming
	/// Pilates session.
	case pilates
	/// Mobility or stretching session.
	case mobility
	/// Cross-training session.
	case crossTraining
	/// General or uncategorized movement.
	case other

	/// SF Symbol name representing this modality in the picker sheet.
	public var symbolName: String {
		switch self {
		case .weightlifting: return "dumbbell.fill"
		case .running: return "figure.run"
		case .walking: return "figure.walk"
		case .cycling: return "figure.outdoor.cycle"
		case .yoga: return "figure.yoga"
		case .calisthenics: return "figure.strengthtraining.functional"
		case .swimming: return "figure.pool.swim"
		case .pilates: return "figure.pilates"
		case .mobility: return "figure.flexibility"
		case .crossTraining: return "flame.fill"
		case .other: return "sparkles"
		}
	}

	/// Localization key for this modality's short display name.
	public var l10nKey: String {
		switch self {
		case .weightlifting: return CPYL10n.Key.homeModalityWeightlifting
		case .running: return CPYL10n.Key.homeModalityRunning
		case .walking: return CPYL10n.Key.homeModalityWalking
		case .cycling: return CPYL10n.Key.homeModalityCycling
		case .yoga: return CPYL10n.Key.homeModalityYoga
		case .calisthenics: return CPYL10n.Key.homeModalityCalisthenics
		case .swimming: return CPYL10n.Key.homeModalitySwimming
		case .pilates: return CPYL10n.Key.homeModalityPilates
		case .mobility: return CPYL10n.Key.homeModalityMobility
		case .crossTraining: return CPYL10n.Key.homeModalityCrossTraining
		case .other: return CPYL10n.Key.homeModalityOther
		}
	}

	/// Compact ordered set surfaced in the primary 2-tap logger sheet.
	public static let quickLogCases: [CPYHomeWorkoutModality] = [
		.weightlifting,
		.running,
		.walking,
		.cycling,
		.yoga,
		.calisthenics,
		.swimming,
		.pilates,
		.mobility,
		.crossTraining,
		.other
	]
}

/// Navigation destinations exposed by the adaptive Home dock.
public enum CPYHomeDockDestination: String, CaseIterable, Equatable, Sendable {
	/// Live workout timer experience.
	case trainTogether
	/// Workout history and calendar view.
	case calendar
	/// Check-in photo gallery and album.
	case clubAlbum
	/// Cosmetics storefront.
	case storefront
	/// App settings and preferences.
	case settings
	/// Pro Pass paywall sheet.
	case proPass

	/// SF Symbol name representing this dock item.
	public var symbolName: String {
		switch self {
		case .trainTogether: return "timer"
		case .calendar: return "calendar"
		case .clubAlbum: return "photo.on.rectangle.angled"
		case .storefront: return "bag.fill"
		case .settings: return "gearshape.fill"
		case .proPass: return "star.circle.fill"
		}
	}

	/// Localization key for this dock item label.
	public var l10nKey: String {
		switch self {
		case .trainTogether: return CPYL10n.Key.homeDockTrain
		case .calendar: return CPYL10n.Key.homeDockCalendar
		case .clubAlbum: return CPYL10n.Key.homeDockAlbum
		case .storefront: return CPYL10n.Key.homeDockStore
		case .settings: return CPYL10n.Key.homeDockSettings
		case .proPass: return CPYL10n.Key.homeDockPro
		}
	}
}

/// Extension descriptor for the future Home Batch Check-In Claim card slot.
public struct CPYHomeExternalClaimCard: CPYModel, Equatable {
	/// Unique identifier for tracking card actions.
	public let id: String
	/// Localized card headline.
	public let title: String
	/// Localized supporting body text.
	public let subtitle: String
	/// Localized primary action button title.
	public let actionTitle: String

	/// Creates an external batch check-in claim card descriptor.
	public init(id: String, title: String, subtitle: String, actionTitle: String) {
		self.id = id
		self.title = title
		self.subtitle = subtitle
		self.actionTitle = actionTitle
	}
}

/// Candidate cards competing for the single deterministic Home priority slot.
public enum CPYHomePriorityCardCandidate: CPYModel, Equatable {
	/// External batch check-in claim card (highest precedence).
	case externalBatchClaim(CPYHomeExternalClaimCard)
	/// Steps Tier 2b "Minimum Day" progress and claim card.
	case stepsMinimumDay(currentSteps: Int, goalSteps: Int, isClaimed: Bool)
	/// Informational notice displayed when a prior Pro Pass subscription has expired.
	case proExpiredNotice

	/// Deterministic precedence rank where lower values win the single slot.
	public var precedenceRank: Int {
		switch self {
		case .externalBatchClaim: return 0
		case .stepsMinimumDay: return 1
		case .proExpiredNotice: return 2
		}
	}
}

/// Action kind dispatched when the user taps the active priority card CTA.
public enum CPYHomePriorityCardAction: Equatable, Sendable {
	/// Claims the external batch check-in identified by `id`.
	case claimExternalBatch(id: String)
	/// Claims today's Minimum Day check-in from daily steps.
	case claimStepsMinimumDay
	/// Opens the Pro Pass paywall from the expired notice.
	case openProPass
}

/// Formatted display model for the active Home priority slot card.
public struct CPYHomePriorityCardViewModel: CPYModel, Equatable {
	/// Headline text rendered in the card.
	public let title: String
	/// Supporting copy rendered below the headline.
	public let subtitle: String
	/// Optional normalized progress value in `0...1` (used by Steps Tier 2b).
	public let progress: Float?
	/// Optional action button label; omitted when the card is purely informational or already claimed.
	public let actionTitle: String?
	/// Action emitted when the button is tapped.
	public let action: CPYHomePriorityCardAction?
	/// Optional status text displayed when a goal has already been claimed.
	public let statusBadgeText: String?

	/// Creates a priority card display model.
	public init(
		title: String,
		subtitle: String,
		progress: Float? = nil,
		actionTitle: String? = nil,
		action: CPYHomePriorityCardAction? = nil,
		statusBadgeText: String? = nil
	) {
		self.title = title
		self.subtitle = subtitle
		self.progress = progress
		self.actionTitle = actionTitle
		self.action = action
		self.statusBadgeText = statusBadgeText
	}
}

/// Active state of the 5-second non-blocking undo banner after a 2-tap workout log.
public enum CPYHomeUndoBannerState: CPYModel, Equatable {
	/// No undo banner is currently shown.
	case none
	/// Undo banner is active for the recently logged `sessionId`.
	case active(sessionId: String, modality: CPYHomeWorkoutModality, stampsEarned: Int)
}

/// Display model for a single selectable workout modality row or tile.
public struct CPYHomeModalityOptionViewModel: CPYModel, Equatable {
	/// Underlying modality identifier.
	public let modality: CPYHomeWorkoutModality
	/// Localized modality label.
	public let title: String
	/// SF Symbol name representing this modality.
	public let symbolName: String

	/// Creates a modality option view model.
	public init(modality: CPYHomeWorkoutModality, title: String, symbolName: String) {
		self.modality = modality
		self.title = title
		self.symbolName = symbolName
	}
}

/// Display model for a single adaptive dock item.
public struct CPYHomeDockItemViewModel: CPYModel, Equatable {
	/// Navigation target invoked when tapped.
	public let destination: CPYHomeDockDestination
	/// Localized short label.
	public let title: String
	/// SF Symbol name for the dock icon.
	public let symbolName: String
	/// Whether this item should display with accent emphasis (for example, Pro Pass for free users).
	public let isHighlighted: Bool

	/// Creates a dock item view model.
	public init(
		destination: CPYHomeDockDestination,
		title: String,
		symbolName: String,
		isHighlighted: Bool = false
	) {
		self.destination = destination
		self.title = title
		self.symbolName = symbolName
		self.isHighlighted = isHighlighted
	}
}

/// Pure UI Home state passed from the interactor to ``CPYHomePresenter``.
public struct CPYHomeState: CPYModel, Equatable {
	/// Display name of the user's mascot.
	public var mascotName: String
	/// Active evolution stage identifier (`"1"`, `"2"`, `"3A"`, `"3B"`).
	public var stageId: String
	/// Current visual mood state.
	public var moodKind: CPYHomeMoodKind
	/// Distinct active days logged this week.
	public var weeklyCompleted: Int
	/// Configured weekly workout target.
	public var weeklyGoal: Int
	/// Current Club Stamp balance.
	public var stampBalance: Int
	/// Whether the 2-hour post-workout glow indicator is active.
	public var isGlowActive: Bool
	/// Whether the Rested Rhythm Bonus badge should be shown.
	public var restedBonusReady: Bool
	/// Resolved cosmetic render layers sorted by `zIndex`.
	public var renderLayers: [CPYShareCardRenderLayer]
	/// Candidate priority cards competing for the single Home slot.
	public var priorityCandidates: [CPYHomePriorityCardCandidate]
	/// Non-blocking 5-second undo banner state.
	public var undoBanner: CPYHomeUndoBannerState
	/// Whether the user currently holds active Pro Pass access.
	public var isProUser: Bool
	/// Whether a quick log mutation is currently executing.
	public var isLogging: Bool
	/// Optional error banner message when a workout log fails.
	public var errorMessage: String?

	/// Creates a Home scene state value.
	public init(
		mascotName: String = "",
		stageId: String = "1",
		moodKind: CPYHomeMoodKind = .vibrant,
		weeklyCompleted: Int = 0,
		weeklyGoal: Int = 3,
		stampBalance: Int = 0,
		isGlowActive: Bool = false,
		restedBonusReady: Bool = false,
		renderLayers: [CPYShareCardRenderLayer] = [],
		priorityCandidates: [CPYHomePriorityCardCandidate] = [],
		undoBanner: CPYHomeUndoBannerState = .none,
		isProUser: Bool = false,
		isLogging: Bool = false,
		errorMessage: String? = nil
	) {
		self.mascotName = mascotName
		self.stageId = stageId
		self.moodKind = moodKind
		self.weeklyCompleted = weeklyCompleted
		self.weeklyGoal = weeklyGoal
		self.stampBalance = stampBalance
		self.isGlowActive = isGlowActive
		self.restedBonusReady = restedBonusReady
		self.renderLayers = renderLayers
		self.priorityCandidates = priorityCandidates
		self.undoBanner = undoBanner
		self.isProUser = isProUser
		self.isLogging = isLogging
		self.errorMessage = errorMessage
	}
}

/// Formatted view model rendered by ``CPYHomeViewController``.
public struct CPYHomeViewModel: CPYModel, Equatable {
	/// Mascot display name.
	public let mascotName: String
	/// Evolution stage identifier passed to the mascot silhouette view.
	public let stageId: String
	/// Visual mood state.
	public let moodKind: CPYHomeMoodKind
	/// Localized mood pill label.
	public let moodText: String
	/// Localized weekly progress pill copy.
	public let weeklyProgressText: String
	/// Formatted stamp balance string.
	public let stampBalanceText: String
	/// Accessibility label for the stamp balance pill.
	public let stampBalanceAccessibilityLabel: String
	/// Whether the 2-hour post-workout glow indicator is visible.
	public let isGlowActive: Bool
	/// Localized glow badge label.
	public let glowBadgeText: String
	/// Whether the Rested Rhythm Bonus badge is visible.
	public let showsRestedBonusBadge: Bool
	/// Localized Rested Rhythm Bonus badge label.
	public let restedBonusBadgeText: String
	/// Resolved cosmetic render layers sorted by `zIndex`.
	public let renderLayers: [CPYShareCardRenderLayer]
	/// Winning card for the single Home priority slot, if any.
	public let priorityCard: CPYHomePriorityCardViewModel?
	/// Primary CTA title for opening the 2-tap today-only logger.
	public let primaryLogTitle: String
	/// Whether the primary log CTA is enabled.
	public let isPrimaryLogEnabled: Bool
	/// Secondary CTA title for launching Train Together.
	public let trainTogetherTitle: String
	/// Localized undo toast message when active, or `nil`.
	public let undoMessage: String?
	/// Localized undo button title.
	public let undoActionTitle: String
	/// Optional error banner message.
	public let errorMessage: String?
	/// Adaptive dock items in display order.
	public let dockItems: [CPYHomeDockItemViewModel]
	/// Localized options for the 2-tap today-only modality picker sheet.
	public let modalityOptions: [CPYHomeModalityOptionViewModel]
	/// Localized title for the modality picker sheet.
	public let pickerTitle: String
	/// Localized subtitle for the modality picker sheet.
	public let pickerSubtitle: String
	/// Localized cancel label for the modality picker sheet.
	public let pickerCancelTitle: String

	/// Creates a complete Home view model.
	public init(
		mascotName: String,
		stageId: String,
		moodKind: CPYHomeMoodKind,
		moodText: String,
		weeklyProgressText: String,
		stampBalanceText: String,
		stampBalanceAccessibilityLabel: String,
		isGlowActive: Bool,
		glowBadgeText: String,
		showsRestedBonusBadge: Bool,
		restedBonusBadgeText: String,
		renderLayers: [CPYShareCardRenderLayer],
		priorityCard: CPYHomePriorityCardViewModel?,
		primaryLogTitle: String,
		isPrimaryLogEnabled: Bool,
		trainTogetherTitle: String,
		undoMessage: String?,
		undoActionTitle: String,
		errorMessage: String?,
		dockItems: [CPYHomeDockItemViewModel],
		modalityOptions: [CPYHomeModalityOptionViewModel],
		pickerTitle: String,
		pickerSubtitle: String,
		pickerCancelTitle: String
	) {
		self.mascotName = mascotName
		self.stageId = stageId
		self.moodKind = moodKind
		self.moodText = moodText
		self.weeklyProgressText = weeklyProgressText
		self.stampBalanceText = stampBalanceText
		self.stampBalanceAccessibilityLabel = stampBalanceAccessibilityLabel
		self.isGlowActive = isGlowActive
		self.glowBadgeText = glowBadgeText
		self.showsRestedBonusBadge = showsRestedBonusBadge
		self.restedBonusBadgeText = restedBonusBadgeText
		self.renderLayers = renderLayers
		self.priorityCard = priorityCard
		self.primaryLogTitle = primaryLogTitle
		self.isPrimaryLogEnabled = isPrimaryLogEnabled
		self.trainTogetherTitle = trainTogetherTitle
		self.undoMessage = undoMessage
		self.undoActionTitle = undoActionTitle
		self.errorMessage = errorMessage
		self.dockItems = dockItems
		self.modalityOptions = modalityOptions
		self.pickerTitle = pickerTitle
		self.pickerSubtitle = pickerSubtitle
		self.pickerCancelTitle = pickerCancelTitle
	}
}

/// Business logic contract consumed by ``CPYHomeViewController``.
@MainActor
public protocol CPYHomeBusinessLogic: CPYBusinessLogic {
	/// Loads initial Home state, reconciles pending weekly bonuses, and subscribes to domain events.
	func loadHome()
	/// Logs a 2-tap today-only retroactive workout for `modality`.
	func logTodayWorkout(modality: CPYHomeWorkoutModality)
	/// Claims today's Steps Tier 2b Minimum Day check-in.
	func claimStepsMinimumDay()
	/// Undoes the most recent quick-logged workout while the 5-second banner is active.
	func undoLastWorkout()
	/// Handles an action emitted by the active priority slot card.
	func handlePriorityCardAction(_ action: CPYHomePriorityCardAction)
}

/// Presentation contract transforming Home state into localized view models.
@MainActor
public protocol CPYHomePresentationLogic: CPYPresentationLogic {
	/// Formats and delivers `state` to the display view controller.
	func present(state: CPYHomeState)
}

/// Main-actor display contract implemented by ``CPYHomeViewController``.
@MainActor
public protocol CPYHomeDisplayLogic: CPYDisplayLogic {
	/// Renders `viewModel` on screen.
	func display(_ viewModel: CPYHomeViewModel)
}
