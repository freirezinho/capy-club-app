package com.capyclub.app.analytics

import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.WorkoutModality
import kotlin.native.ObjCName

/**
 * Widget rendering mode reported by the host OS.
 *
 * @property wireName Stable wire identifier emitted under the `rendering_mode` analytics parameter.
 */
@ObjCName(name = "CPYWidgetRenderingMode", swiftName = "CPYWidgetRenderingMode", exact = true)
enum class WidgetRenderingMode(val wireName: String) {
	/** Standard full-color widget rendering. */
	FULL_COLOR("full_color"),

	/** Tinted or accented widget rendering. */
	ACCENTED("accented"),

	/** Vibrant lock-screen or translucent widget rendering. */
	VIBRANT("vibrant"),

	/** Unrecognized or unavailable rendering mode. */
	UNKNOWN("unknown"),
}

/**
 * Origin of a logged workout event, encoded as a closed sum type so passive claims cannot carry
 * modality or minimum-day metadata.
 */
@ObjCName(name = "CPYWorkoutLoggedSource", swiftName = "CPYWorkoutLoggedSource", exact = true)
sealed interface WorkoutLoggedSource {
	/** Stable wire identifier emitted under the `source` analytics parameter. */
	val wireName: String

	/**
	 * Workout completed via a live in-app workout session.
	 *
	 * @property modality Workout modality; stripped when backed by HealthKit steps.
	 * @property isMinimumDay Whether the session counted as a minimum-day check-in; stripped when backed by HealthKit steps.
	 */
	data class LiveWorkout(val modality: WorkoutModality, val isMinimumDay: Boolean) : WorkoutLoggedSource {
		override val wireName: String = "live_workout"
	}

	/**
	 * Workout logged retroactively after completing a session.
	 *
	 * @property modality Workout modality; stripped when backed by HealthKit steps.
	 * @property isMinimumDay Whether the session counted as a minimum-day check-in; stripped when backed by HealthKit steps.
	 */
	data class RetroactiveLog(val modality: WorkoutModality, val isMinimumDay: Boolean) : WorkoutLoggedSource {
		override val wireName: String = "retroactive_log"
	}

	/**
	 * Passive step-goal claim without explicit modality or minimum-day attributes.
	 */
	data object PassiveClaim : WorkoutLoggedSource {
		override val wireName: String = "passive_claim"
	}
}

/**
 * Closed set of privacy-safe analytics events emitted by the shared module.
 */
@ObjCName(name = "CPYAnalyticsEvent", swiftName = "CPYAnalyticsEvent", exact = true)
sealed interface AnalyticsEvent {
	/**
	 * Fired when the app enters the foreground.
	 *
	 * @property daysSinceInstall Whole calendar days elapsed since initial install.
	 * @property currentStageId Current mascot evolution stage identifier.
	 * @property subscriptionTier Active subscription entitlement tier.
	 */
	data class AppOpened(val daysSinceInstall: Int, val currentStageId: String, val subscriptionTier: SubscriptionTier) :
		AnalyticsEvent

	/**
	 * Fired when a user resumes activity after an extended break.
	 *
	 * @property pauseTier Bucketed absence duration tier.
	 * @property daysAbsent Whole days elapsed since the previous active day.
	 */
	data class ReturnedAfterPause(val pauseTier: String, val daysAbsent: Int) : AnalyticsEvent

	/**
	 * Fired when the app reconciles installed home-screen widget configuration.
	 *
	 * @property hasWidget Whether at least one widget is currently placed.
	 * @property widgetSize Widget size family identifier.
	 * @property renderingMode Rendering mode reported by the host OS.
	 */
	data class WidgetStatusSynced(
		val hasWidget: Boolean,
		val widgetSize: String,
		val renderingMode: WidgetRenderingMode,
	) : AnalyticsEvent

	/**
	 * Fired when the user launches the app from a widget deep link.
	 *
	 * @property daysSinceLastAppOpen Whole days elapsed since the prior app open.
	 * @property capyState Mascot mood or state shown on the tapped widget.
	 */
	data class WidgetDeeplinkOpened(val daysSinceLastAppOpen: Int, val capyState: String) : AnalyticsEvent

	/**
	 * Fired when an onboarding screen becomes visible.
	 *
	 * @property stepNumber One-based index of the onboarding step viewed.
	 */
	data class OnboardingStepViewed(val stepNumber: Int) : AnalyticsEvent

	/**
	 * Fired when the user finishes onboarding.
	 *
	 * @property usedDefaultName Whether the user kept the default mascot name.
	 * @property weeklyGoal Selected target workouts per week.
	 * @property healthStatus Coarse health prompt outcome; restricted on iOS to prompt completion vs. skipped.
	 */
	data class OnboardingCompleted(val usedDefaultName: Boolean, val weeklyGoal: Int, val healthStatus: String) :
		AnalyticsEvent

	/**
	 * Fired the first time a health platform sync succeeds.
	 *
	 * @property platform Health integration platform identifier.
	 */
	data class HealthFirstSyncObserved(val platform: String) : AnalyticsEvent

	/**
	 * Fired when a workout or passive claim is recorded.
	 *
	 * @property source Origin and optional modality metadata for the logged workout.
	 * @property muscleMemoryBonusApplied Whether the return-from-pause bonus was awarded.
	 */
	data class WorkoutLogged(val source: WorkoutLoggedSource, val muscleMemoryBonusApplied: Boolean) : AnalyticsEvent

	/**
	 * Fired when the user reaches their configured weekly workout target.
	 *
	 * @property weeklyGoal Target workouts per week that was met.
	 * @property restedBonusEarned Whether the rested bonus was earned for the week.
	 */
	data class WeeklyGoalMet(val weeklyGoal: Int, val restedBonusEarned: Boolean) : AnalyticsEvent

	/**
	 * Fired when the mascot advances to a new evolution stage.
	 *
	 * @property stage Newly reached evolution stage identifier.
	 * @property daysSinceInstall Whole calendar days elapsed since initial install.
	 */
	data class EvolutionMilestoneReached(val stage: String, val daysSinceInstall: Int) : AnalyticsEvent

	/**
	 * Fired when the user responds to the Stage 3 style path inference prompt.
	 *
	 * @property inferredPath Suggested style path identifier.
	 * @property action User response action taken on the suggestion.
	 */
	data class Stage3InferenceOutcome(val inferredPath: String, val action: String) : AnalyticsEvent

	/**
	 * Fired when the user changes their active style path.
	 *
	 * @property switchType Category of path transition (for example, manual or automatic).
	 * @property fromPath Previous style path identifier.
	 * @property toPath Newly active style path identifier.
	 */
	data class StylePathSwitched(val switchType: String, val fromPath: String, val toPath: String) : AnalyticsEvent

	/**
	 * Fired when a share card export finishes or is cancelled.
	 *
	 * @property surface App surface from which the share card was triggered.
	 * @property shareCompleted Whether the share sheet reported completion.
	 * @property destinationType Optional destination identifier reported by the share sheet, or `null` if unavailable.
	 */
	data class ShareCardExported(val surface: String, val shareCompleted: Boolean, val destinationType: String?) :
		AnalyticsEvent

	/**
	 * Fired when a user previews a cosmetic item in the storefront.
	 *
	 * @property tab Storefront tab containing the previewed item.
	 * @property itemId Stable catalog identifier of the item.
	 * @property requiredTier Subscription tier required to unlock the item, or `null` if not tier-gated.
	 */
	data class StorefrontItemPreviewed(val tab: String, val itemId: String, val requiredTier: SubscriptionTier?) :
		AnalyticsEvent

	/**
	 * Fired when a user redeems a storefront item with stamps.
	 *
	 * @property itemId Stable catalog identifier of the redeemed item.
	 * @property tier Item rarity or pricing tier identifier.
	 * @property stampCost Non-negative number of stamps spent.
	 */
	data class StampItemRedeemed(val itemId: String, val tier: String, val stampCost: Int) : AnalyticsEvent

	/**
	 * Fired when the Pro paywall is presented.
	 *
	 * @property triggerSource Entry point that opened the paywall.
	 * @property sourceTab Optional originating storefront tab, or `null` if not opened from the storefront.
	 * @property sourceItemId Optional originating item identifier, or `null` if not tied to an item.
	 * @property isTrialEligible Whether the user is eligible for an introductory trial.
	 * @property partialSkuLoad Whether the paywall displayed with only a subset of store SKUs loaded.
	 */
	data class PaywallViewed(
		val triggerSource: String,
		val sourceTab: String?,
		val sourceItemId: String?,
		val isTrialEligible: Boolean,
		val partialSkuLoad: Boolean,
	) : AnalyticsEvent

	/**
	 * Fired when the user closes the Pro paywall without purchasing.
	 *
	 * @property duringSkeletonLoad Whether dismissal occurred before SKU pricing finished loading.
	 * @property timeOnPaywallSec Whole seconds the paywall remained visible before dismissal.
	 */
	data class PaywallDismissed(val duringSkeletonLoad: Boolean, val timeOnPaywallSec: Int) : AnalyticsEvent

	/**
	 * Fired when a purchase flow terminates with a final result.
	 *
	 * @property outcome Terminal outcome identifier (for example, success, cancelled, or error).
	 * @property plan Subscription plan identifier.
	 * @property regionTier Storefront pricing region tier identifier.
	 * @property trialReminderOptedIn Whether the user opted in to a trial-ending reminder.
	 */
	data class PurchaseOutcomeTracked(
		val outcome: String,
		val plan: String,
		val regionTier: String,
		val trialReminderOptedIn: Boolean,
	) : AnalyticsEvent

	/**
	 * Fired when the user triggers a purchase restoration request.
	 *
	 * @property result Restoration outcome identifier.
	 */
	data class RestorePurchasesAttempted(val result: String) : AnalyticsEvent

	/**
	 * Fired when the expired Pro status banner is shown to the user.
	 */
	data object ProExpiredBannerSeen : AnalyticsEvent
}

/**
 * Stable wire-format event name emitted for this [AnalyticsEvent].
 */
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
