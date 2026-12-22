package com.capyclub.app.analytics

/** Allowed wire values for [AnalyticsEvent.WorkoutLogged.source] (PRD §10.1). */
enum class WorkoutAnalyticsSource(val wireValue: String) {
	TIMER("timer"),
	TWO_TAP_RETRO("2_tap_retro"),
	PASSIVE_CLAIM("passive_claim"),
	;

	companion object {
		val allowedWireValues: Set<String> = entries.map { it.wireValue }.toSet()
	}
}

/**
 * Complete typed event catalog defined in TDD §3.2.3.D / PRD §10.1.
 * All names map to stable snake_case wire identifiers via [eventName].
 */
sealed interface AnalyticsEvent {
	// Session, Retention & Widget
	data class AppOpened(
		val daysSinceInstall: Int,
		val currentStage: String,
		val isPro: Boolean,
	) : AnalyticsEvent

	data class ReturnedAfterPause(
		val pauseTier: String,
		val daysAbsent: Int,
	) : AnalyticsEvent

	data class WidgetStatusSynced(
		val hasWidget: Boolean,
		val widgetSize: String,
		val renderingMode: String,
	) : AnalyticsEvent

	data class WidgetDeeplinkOpened(
		val daysSinceLastAppOpen: Int,
		val capyState: String,
	) : AnalyticsEvent

	// Onboarding & Health
	data class OnboardingStepViewed(
		val stepNumber: Int,
	) : AnalyticsEvent

	data class OnboardingCompleted(
		val usedDefaultName: Boolean,
		val weeklyGoal: Int,
		val healthStatus: String,
	) : AnalyticsEvent

	data class HealthFirstSyncObserved(
		val platform: String,
	) : AnalyticsEvent

	// Core Loop & Evolution
	data class WorkoutLogged(
		val source: String,
		val modality: String?,
		val isMinimumDay: Boolean?,
		val muscleMemoryBonusApplied: Boolean,
	) : AnalyticsEvent

	data class WeeklyGoalMet(
		val weeklyGoal: Int,
		val restedBonusEarned: Boolean,
	) : AnalyticsEvent

	data class EvolutionMilestoneReached(
		val stage: String,
		val daysSinceInstall: Int,
	) : AnalyticsEvent

	data class Stage3InferenceOutcome(
		val inferredPath: String,
		val action: String,
	) : AnalyticsEvent

	data class StylePathSwitched(
		val switchType: String,
		val fromPath: String,
		val toPath: String,
	) : AnalyticsEvent

	// Organic Growth
	data class ShareCardExported(
		val surface: String,
		val shareCompleted: Boolean,
		val destinationType: String?,
	) : AnalyticsEvent

	// Monetization & Paywall
	data class StorefrontItemPreviewed(
		val tab: String,
		val itemId: String,
		val isProItem: Boolean,
	) : AnalyticsEvent

	data class StampItemRedeemed(
		val itemId: String,
		val tier: String,
		val stampCost: Int,
	) : AnalyticsEvent

	data class PaywallViewed(
		val triggerSource: String,
		val sourceTab: String?,
		val sourceItemId: String?,
		val isTrialEligible: Boolean,
		val partialSkuLoad: Boolean,
	) : AnalyticsEvent

	data class PaywallDismissed(
		val duringSkeletonLoad: Boolean,
		val timeOnPaywallSec: Int,
	) : AnalyticsEvent

	data class PurchaseOutcomeTracked(
		val outcome: String,
		val plan: String,
		val regionTier: String,
		val trialReminderOptedIn: Boolean,
	) : AnalyticsEvent

	data class RestorePurchasesAttempted(
		val result: String,
	) : AnalyticsEvent

	data object ProExpiredBannerSeen : AnalyticsEvent
}

/** Canonical snake_case event identifier for vendor adapters (PRD §10.1 / TDD §7). */
val AnalyticsEvent.eventName: String
	get() =
		when (this) {
			is AnalyticsEvent.AppOpened -> "app_opened"
			is AnalyticsEvent.ReturnedAfterPause -> "returned_after_pause"
			is AnalyticsEvent.WidgetStatusSynced -> "widget_status_synced"
			is AnalyticsEvent.WidgetDeeplinkOpened -> "widget_deeplink_opened"
			is AnalyticsEvent.OnboardingStepViewed -> "onboarding_step_viewed"
			is AnalyticsEvent.OnboardingCompleted -> "onboarding_completed"
			is AnalyticsEvent.HealthFirstSyncObserved -> "health_first_sync_observed"
			is AnalyticsEvent.WorkoutLogged -> "workout_logged"
			is AnalyticsEvent.WeeklyGoalMet -> "weekly_goal_met"
			is AnalyticsEvent.EvolutionMilestoneReached -> "evolution_milestone_reached"
			is AnalyticsEvent.Stage3InferenceOutcome -> "stage3_inference_outcome"
			is AnalyticsEvent.StylePathSwitched -> "style_path_switched"
			is AnalyticsEvent.ShareCardExported -> "share_card_exported"
			is AnalyticsEvent.StorefrontItemPreviewed -> "storefront_item_previewed"
			is AnalyticsEvent.StampItemRedeemed -> "stamp_item_redeemed"
			is AnalyticsEvent.PaywallViewed -> "paywall_viewed"
			is AnalyticsEvent.PaywallDismissed -> "paywall_dismissed"
			is AnalyticsEvent.PurchaseOutcomeTracked -> "purchase_outcome"
			is AnalyticsEvent.RestorePurchasesAttempted -> "restore_purchases_attempted"
			AnalyticsEvent.ProExpiredBannerSeen -> "pro_expired_banner_seen"
		}
