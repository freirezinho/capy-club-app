package com.capyclub.app.analytics

/** Flattened analytics payload produced after Guideline 5.1.3 sanitization. */
data class AnalyticsPayload(
	val name: String,
	val parameters: Map<String, String>,
)

/**
 * Enforces App Store Guideline 5.1.3 & PRD §10.3 privacy guardrails centrally before events
 * or user properties reach any [AnalyticsProvider] adapter:
 * - Zero PII, IDFA, workout notes, or private photos.
 * - [AnalyticsEvent.WorkoutLogged.source] must be in [WorkoutAnalyticsSource.allowedWireValues].
 * - Whenever a workout originates from HealthKit (`passive_claim` or HealthKit-backed steps),
 *   `modality` and `isMinimumDay` are strictly nulled out.
 * - On iOS, [AnalyticsEvent.OnboardingCompleted.healthStatus] emits only `"prompt_completed"` or `"skipped"`.
 */
object AnalyticsGuardrailMapper {
	const val HEALTH_STATUS_PROMPT_COMPLETED = "prompt_completed"
	const val HEALTH_STATUS_SKIPPED = "skipped"

	private val blockedPropertyKeys = setOf(
		"steps",
		"step_count",
		"daily_steps",
		"modality",
		"workout_notes",
		"notes",
		"photo",
		"photo_path",
		"email",
		"idfa",
		"user_name",
		"mascot_name",
	)

	private val blockedPropertyPrefixes = listOf(
		"health_",
		"healthkit_",
		"hk_",
		"step_",
		"photo_",
		"private_",
	)

	fun buildWorkoutLogged(
		source: WorkoutAnalyticsSource,
		modality: String?,
		isMinimumDay: Boolean?,
		muscleMemoryBonusApplied: Boolean,
		isHealthKitBackedSteps: Boolean = false,
	): AnalyticsEvent.WorkoutLogged =
		sanitize(
			AnalyticsEvent.WorkoutLogged(
				source = source.wireValue,
				modality = modality,
				isMinimumDay = isMinimumDay,
				muscleMemoryBonusApplied = muscleMemoryBonusApplied,
			),
			isHealthKitBackedSteps = isHealthKitBackedSteps,
		) as AnalyticsEvent.WorkoutLogged

	fun buildOnboardingCompleted(
		usedDefaultName: Boolean,
		weeklyGoal: Int,
		healthPromptCompleted: Boolean,
	): AnalyticsEvent.OnboardingCompleted =
		AnalyticsEvent.OnboardingCompleted(
			usedDefaultName = usedDefaultName,
			weeklyGoal = weeklyGoal,
			healthStatus = if (healthPromptCompleted) HEALTH_STATUS_PROMPT_COMPLETED else HEALTH_STATUS_SKIPPED,
		)

	fun sanitize(
		event: AnalyticsEvent,
		isHealthKitBackedSteps: Boolean = false,
		isIos: Boolean = true,
	): AnalyticsEvent =
		when (event) {
			is AnalyticsEvent.WorkoutLogged -> sanitizeWorkoutLogged(event, isHealthKitBackedSteps)
			is AnalyticsEvent.OnboardingCompleted -> sanitizeOnboardingCompleted(event, isIos)
			else -> event
		}

	fun sanitizeUserProperties(properties: Map<String, AnalyticsValue>): Map<String, AnalyticsValue> =
		properties.filterKeys { key ->
			val normalized = key.lowercase()
			normalized !in blockedPropertyKeys && blockedPropertyPrefixes.none { normalized.startsWith(it) }
		}

	fun toPayload(
		event: AnalyticsEvent,
		isHealthKitBackedSteps: Boolean = false,
		isIos: Boolean = true,
	): AnalyticsPayload {
		val clean = sanitize(event, isHealthKitBackedSteps = isHealthKitBackedSteps, isIos = isIos)
		val params = buildMap {
			when (clean) {
				is AnalyticsEvent.AppOpened -> {
					put("days_since_install", clean.daysSinceInstall.toString())
					put("current_stage", clean.currentStage)
					put("is_pro", clean.isPro.toString())
				}
				is AnalyticsEvent.ReturnedAfterPause -> {
					put("pause_tier", clean.pauseTier)
					put("days_absent", clean.daysAbsent.toString())
				}
				is AnalyticsEvent.WidgetStatusSynced -> {
					put("has_widget", clean.hasWidget.toString())
					put("widget_size", clean.widgetSize)
					put("rendering_mode", clean.renderingMode)
				}
				is AnalyticsEvent.WidgetDeeplinkOpened -> {
					put("days_since_last_app_open", clean.daysSinceLastAppOpen.toString())
					put("capy_state", clean.capyState)
				}
				is AnalyticsEvent.OnboardingStepViewed -> {
					put("step_number", clean.stepNumber.toString())
				}
				is AnalyticsEvent.OnboardingCompleted -> {
					put("used_default_name", clean.usedDefaultName.toString())
					put("weekly_goal", clean.weeklyGoal.toString())
					put("health_status", clean.healthStatus)
				}
				is AnalyticsEvent.HealthFirstSyncObserved -> {
					put("platform", clean.platform)
				}
				is AnalyticsEvent.WorkoutLogged -> {
					put("source", clean.source)
					clean.modality?.let { put("modality", it) }
					clean.isMinimumDay?.let { put("is_minimum_day", it.toString()) }
					put("muscle_memory_bonus_applied", clean.muscleMemoryBonusApplied.toString())
				}
				is AnalyticsEvent.WeeklyGoalMet -> {
					put("weekly_goal", clean.weeklyGoal.toString())
					put("rested_bonus_earned", clean.restedBonusEarned.toString())
				}
				is AnalyticsEvent.EvolutionMilestoneReached -> {
					put("stage", clean.stage)
					put("days_since_install", clean.daysSinceInstall.toString())
				}
				is AnalyticsEvent.Stage3InferenceOutcome -> {
					put("inferred_path", clean.inferredPath)
					put("action", clean.action)
				}
				is AnalyticsEvent.StylePathSwitched -> {
					put("switch_type", clean.switchType)
					put("from_path", clean.fromPath)
					put("to_path", clean.toPath)
				}
				is AnalyticsEvent.ShareCardExported -> {
					put("surface", clean.surface)
					put("share_completed", clean.shareCompleted.toString())
					clean.destinationType?.let { put("destination_type", it) }
				}
				is AnalyticsEvent.StorefrontItemPreviewed -> {
					put("tab", clean.tab)
					put("item_id", clean.itemId)
					put("is_pro_item", clean.isProItem.toString())
				}
				is AnalyticsEvent.StampItemRedeemed -> {
					put("item_id", clean.itemId)
					put("tier", clean.tier)
					put("stamp_cost", clean.stampCost.toString())
				}
				is AnalyticsEvent.PaywallViewed -> {
					put("trigger_source", clean.triggerSource)
					clean.sourceTab?.let { put("source_tab", it) }
					clean.sourceItemId?.let { put("source_item_id", it) }
					put("is_trial_eligible", clean.isTrialEligible.toString())
					put("partial_sku_load", clean.partialSkuLoad.toString())
				}
				is AnalyticsEvent.PaywallDismissed -> {
					put("during_skeleton_load", clean.duringSkeletonLoad.toString())
					put("time_on_paywall_sec", clean.timeOnPaywallSec.toString())
				}
				is AnalyticsEvent.PurchaseOutcomeTracked -> {
					put("outcome", clean.outcome)
					put("plan", clean.plan)
					put("region_tier", clean.regionTier)
					put("trial_reminder_opted_in", clean.trialReminderOptedIn.toString())
				}
				is AnalyticsEvent.RestorePurchasesAttempted -> {
					put("result", clean.result)
				}
				AnalyticsEvent.ProExpiredBannerSeen -> Unit
			}
		}
		return AnalyticsPayload(name = clean.eventName, parameters = params)
	}

	private fun sanitizeWorkoutLogged(
		event: AnalyticsEvent.WorkoutLogged,
		isHealthKitBackedSteps: Boolean,
	): AnalyticsEvent.WorkoutLogged {
		require(event.source in WorkoutAnalyticsSource.allowedWireValues) {
			"Invalid WorkoutLogged.source='${event.source}'. " +
				"Allowed: ${WorkoutAnalyticsSource.allowedWireValues.joinToString()}"
		}
		val mustStripHealthAttributes =
			event.source == WorkoutAnalyticsSource.PASSIVE_CLAIM.wireValue || isHealthKitBackedSteps
		return if (mustStripHealthAttributes) {
			event.copy(modality = null, isMinimumDay = null)
		} else {
			event
		}
	}

	private fun sanitizeOnboardingCompleted(
		event: AnalyticsEvent.OnboardingCompleted,
		isIos: Boolean,
	): AnalyticsEvent.OnboardingCompleted {
		if (!isIos) return event
		val safeStatus =
			if (event.healthStatus == HEALTH_STATUS_SKIPPED) {
				HEALTH_STATUS_SKIPPED
			} else {
				HEALTH_STATUS_PROMPT_COMPLETED
			}
		return event.copy(healthStatus = safeStatus)
	}
}
