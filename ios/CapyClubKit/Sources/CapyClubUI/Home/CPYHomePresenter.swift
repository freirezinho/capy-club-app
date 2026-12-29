import Foundation

/// VIP presenter transforming pure UI Home state into localized view models.
@MainActor
public final class CPYHomePresenter: CPYPresenter<CPYHomeDisplayLogic>, CPYHomePresentationLogic {
	/// Optional locale override used for deterministic localization in tests and snapshots.
	public let locale: Locale?

	/// Creates a Home presenter with an optional explicit `locale`.
	public init(locale: Locale? = nil) {
		self.locale = locale
		super.init()
	}

	/// Formats `state` into a ``CPYHomeViewModel`` and forwards it to the view controller.
	public func present(state: CPYHomeState) {
		viewController?.display(makeViewModel(from: state))
	}

	/// Pure formatting helper converting `state` into a localized ``CPYHomeViewModel``.
	public func makeViewModel(from state: CPYHomeState) -> CPYHomeViewModel {
		let resolvedName = state.mascotName.trimmingCharacters(in: .whitespacesAndNewlines)
		let mascotName = resolvedName.isEmpty ? tr(CPYL10n.Key.homeDefaultMascotName) : resolvedName

		return CPYHomeViewModel(
			mascotName: mascotName,
			stageId: state.stageId,
			moodKind: state.moodKind,
			moodText: moodLabel(for: state.moodKind),
			weeklyProgressText: tr(CPYL10n.Key.homeWeeklyProgressFormat, state.weeklyCompleted, state.weeklyGoal),
			stampBalanceText: tr(CPYL10n.Key.homeStampBalanceFormat, state.stampBalance),
			stampBalanceAccessibilityLabel: tr(CPYL10n.Key.homeStampBalanceAccessibilityFormat, state.stampBalance),
			isGlowActive: state.isGlowActive,
			glowBadgeText: tr(CPYL10n.Key.homeBadgeGlowActive),
			showsRestedBonusBadge: state.restedBonusReady,
			restedBonusBadgeText: tr(CPYL10n.Key.homeBadgeRestedBonus),
			renderLayers: state.renderLayers,
			priorityCard: resolvePriorityCard(from: state.priorityCandidates),
			primaryLogTitle: tr(CPYL10n.Key.homeCtaLogToday),
			isPrimaryLogEnabled: !state.isLogging,
			trainTogetherTitle: tr(CPYL10n.Key.homeCtaTrainTogether),
			undoMessage: undoMessage(for: state.undoBanner),
			undoActionTitle: tr(CPYL10n.Key.homeUndoAction),
			errorMessage: state.errorMessage,
			dockItems: makeDockItems(isProUser: state.isProUser),
			modalityOptions: makeModalityOptions(),
			pickerTitle: tr(CPYL10n.Key.homePickerTitle),
			pickerSubtitle: tr(CPYL10n.Key.homePickerSubtitle),
			pickerCancelTitle: tr(CPYL10n.Key.homePickerCancel)
		)
	}

	/// Selects the highest-precedence candidate card for the single deterministic Home priority slot.
	public func resolvePriorityCard(from candidates: [CPYHomePriorityCardCandidate]) -> CPYHomePriorityCardViewModel? {
		guard let winner = candidates.min(by: { $0.precedenceRank < $1.precedenceRank }) else {
			return nil
		}
		switch winner {
		case let .externalBatchClaim(card):
			return CPYHomePriorityCardViewModel(
				title: card.title,
				subtitle: card.subtitle,
				actionTitle: card.actionTitle,
				action: .claimExternalBatch(id: card.id)
			)
		case let .stepsMinimumDay(currentSteps, goalSteps, isClaimed):
			let safeGoal = max(goalSteps, 1)
			let clampedProgress = min(max(Float(currentSteps) / Float(safeGoal), 0), 1)
			let isEligible = currentSteps >= safeGoal && !isClaimed
			return CPYHomePriorityCardViewModel(
				title: tr(CPYL10n.Key.homePriorityStepsTitle),
				subtitle: tr(CPYL10n.Key.homePriorityStepsProgressFormat, currentSteps, safeGoal),
				progress: clampedProgress,
				actionTitle: isEligible ? tr(CPYL10n.Key.homePriorityStepsCtaClaim) : nil,
				action: isEligible ? .claimStepsMinimumDay : nil,
				statusBadgeText: isClaimed ? tr(CPYL10n.Key.homePriorityStepsClaimed) : nil
			)
		case .proExpiredNotice:
			return CPYHomePriorityCardViewModel(
				title: tr(CPYL10n.Key.homePriorityProExpiredTitle),
				subtitle: tr(CPYL10n.Key.homePriorityProExpiredSubtitle),
				actionTitle: tr(CPYL10n.Key.homePriorityProExpiredCta),
				action: .openProPass
			)
		}
	}

	private func moodLabel(for mood: CPYHomeMoodKind) -> String {
		switch mood {
		case .vibrant: return tr(CPYL10n.Key.homeMoodVibrant)
		case .chilling: return tr(CPYL10n.Key.homeMoodChilling)
		case .cozy: return tr(CPYL10n.Key.homeMoodCozy)
		}
	}

	private func undoMessage(for banner: CPYHomeUndoBannerState) -> String? {
		guard case let .active(_, modality, stampsEarned) = banner else {
			return nil
		}
		return tr(CPYL10n.Key.homeUndoMessageFormat, tr(modality.l10nKey), stampsEarned)
	}

	private func makeDockItems(isProUser: Bool) -> [CPYHomeDockItemViewModel] {
		let destinations: [CPYHomeDockDestination] = isProUser
			? [.trainTogether, .calendar, .clubAlbum, .storefront, .settings]
			: [.trainTogether, .calendar, .clubAlbum, .storefront, .settings, .proPass]
		return destinations.map { destination in
			CPYHomeDockItemViewModel(
				destination: destination,
				title: tr(destination.l10nKey),
				symbolName: destination.symbolName,
				isHighlighted: destination == .proPass
			)
		}
	}

	private func makeModalityOptions() -> [CPYHomeModalityOptionViewModel] {
		CPYHomeWorkoutModality.quickLogCases.map { modality in
			CPYHomeModalityOptionViewModel(
				modality: modality,
				title: tr(modality.l10nKey),
				symbolName: modality.symbolName
			)
		}
	}

	private func tr(_ key: String) -> String {
		CPYL10n.tr(key, locale: locale)
	}

	private func tr(_ key: String, _ args: CVarArg...) -> String {
		String(format: CPYL10n.tr(key, locale: locale), locale: locale ?? .current, arguments: args)
	}
}
