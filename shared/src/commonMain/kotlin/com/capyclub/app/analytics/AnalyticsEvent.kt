package com.capyclub.app.analytics

sealed interface WorkoutLoggedSource {
	val wireName: String

	data class Timer(val modality: String, val isMinimumDay: Boolean) : WorkoutLoggedSource {
		override val wireName: String = "timer"
	}

	data class TwoTapRetro(val modality: String, val isMinimumDay: Boolean) : WorkoutLoggedSource {
		override val wireName: String = "2_tap_retro"
	}

	data object PassiveClaim : WorkoutLoggedSource {
		override val wireName: String = "passive_claim"
	}
}

sealed interface AnalyticsEvent {
	data class AppOpened(val daysSinceInstall: Int, val currentStage: String, val isPro: Boolean) : AnalyticsEvent

	data class ReturnedAfterPause(val pauseTier: String, val daysAbsent: Int) : AnalyticsEvent

	data class WidgetStatusSynced(val hasWidget: Boolean, val widgetSize: String, val renderingMode: String) :
		AnalyticsEvent

	data class WidgetDeeplinkOpened(val daysSinceLastAppOpen: Int, val capyState: String) : AnalyticsEvent

	data class OnboardingStepViewed(val stepNumber: Int) : AnalyticsEvent

	data class OnboardingCompleted(val usedDefaultName: Boolean, val weeklyGoal: Int, val healthStatus: String) :
		AnalyticsEvent

	data class HealthFirstSyncObserved(val platform: String) : AnalyticsEvent

	data class WorkoutLogged(val source: WorkoutLoggedSource, val muscleMemoryBonusApplied: Boolean) : AnalyticsEvent

	data class WeeklyGoalMet(val weeklyGoal: Int, val restedBonusEarned: Boolean) : AnalyticsEvent

	data class EvolutionMilestoneReached(val stage: String, val daysSinceInstall: Int) : AnalyticsEvent

	data class Stage3InferenceOutcome(val inferredPath: String, val action: String) : AnalyticsEvent

	data class StylePathSwitched(val switchType: String, val fromPath: String, val toPath: String) : AnalyticsEvent

	data class ShareCardExported(val surface: String, val shareCompleted: Boolean, val destinationType: String?) :
		AnalyticsEvent

	data class StorefrontItemPreviewed(val tab: String, val itemId: String, val isProItem: Boolean) : AnalyticsEvent

	data class StampItemRedeemed(val itemId: String, val tier: String, val stampCost: Int) : AnalyticsEvent

	data class PaywallViewed(
		val triggerSource: String,
		val sourceTab: String?,
		val sourceItemId: String?,
		val isTrialEligible: Boolean,
		val partialSkuLoad: Boolean,
	) : AnalyticsEvent

	data class PaywallDismissed(val duringSkeletonLoad: Boolean, val timeOnPaywallSec: Int) : AnalyticsEvent

	data class PurchaseOutcomeTracked(
		val outcome: String,
		val plan: String,
		val regionTier: String,
		val trialReminderOptedIn: Boolean,
	) : AnalyticsEvent

	data class RestorePurchasesAttempted(val result: String) : AnalyticsEvent

	data object ProExpiredBannerSeen : AnalyticsEvent
}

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
