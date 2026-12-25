package com.capyclub.app.analytics

import kotlin.native.ObjCName

/**
 * Sanitized analytics event payload ready for transport delivery.
 *
 * @property name Stable wire-format event name.
 * @property parameters Key-value string parameters after privacy stripping.
 */
@ObjCName(name = "CPYAnalyticsPayload", swiftName = "CPYAnalyticsPayload", exact = true)
data class AnalyticsPayload(val name: String, val parameters: Map<String, String>)

/**
 * Enforces App Store Guideline 5.1.3 privacy stripping before events or user properties reach any
 * [AnalyticsProvider], stripping `modality`/`is_minimum_day` for HealthKit-backed steps and restricting iOS `health_status`.
 */
@ObjCName(name = "CPYAnalyticsGuardrailMapper", swiftName = "CPYAnalyticsGuardrailMapper", exact = true)
object AnalyticsGuardrailMapper {
	const val HEALTH_STATUS_PROMPT_COMPLETED = "prompt_completed"
	const val HEALTH_STATUS_SKIPPED = "skipped"
	private const val PARAM_MODALITY = "modality"

	private val blockedPropertyKeys = setOf(
		"steps",
		"step_count",
		"daily_steps",
		PARAM_MODALITY,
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

	fun buildOnboardingCompleted(
		usedDefaultName: Boolean,
		weeklyGoal: Int,
		healthPromptCompleted: Boolean,
	): AnalyticsEvent.OnboardingCompleted = AnalyticsEvent.OnboardingCompleted(
		usedDefaultName = usedDefaultName,
		weeklyGoal = weeklyGoal,
		healthStatus = if (healthPromptCompleted) HEALTH_STATUS_PROMPT_COMPLETED else HEALTH_STATUS_SKIPPED,
	)

	fun sanitize(event: AnalyticsEvent, isIos: Boolean = true): AnalyticsEvent = when (event) {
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
		val clean = sanitize(event, isIos = isIos)
		val params = buildMap {
			when (clean) {
				is AnalyticsEvent.AppOpened -> {
					put("days_since_install", clean.daysSinceInstall.toString())
					put("current_stage_id", clean.currentStageId)
					put("subscription_tier", clean.subscriptionTier.name)
				}
				is AnalyticsEvent.ReturnedAfterPause -> {
					put("pause_tier", clean.pauseTier)
					put("days_absent", clean.daysAbsent.toString())
				}
				is AnalyticsEvent.WidgetStatusSynced -> {
					put("has_widget", clean.hasWidget.toString())
					put("widget_size", clean.widgetSize)
					put("rendering_mode", clean.renderingMode.wireName)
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
					put("source", clean.source.wireName)
					if (!isHealthKitBackedSteps) {
						when (val source = clean.source) {
							is WorkoutLoggedSource.LiveWorkout -> {
								put(PARAM_MODALITY, source.modality.name)
								put("is_minimum_day", source.isMinimumDay.toString())
							}
							is WorkoutLoggedSource.RetroactiveLog -> {
								put(PARAM_MODALITY, source.modality.name)
								put("is_minimum_day", source.isMinimumDay.toString())
							}
							WorkoutLoggedSource.PassiveClaim -> Unit
						}
					}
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
					clean.requiredTier?.let { put("required_tier", it.name) }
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
