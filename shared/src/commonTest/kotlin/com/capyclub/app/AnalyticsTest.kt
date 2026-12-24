package com.capyclub.app

import com.capyclub.app.analytics.AnalyticsEvent
import com.capyclub.app.analytics.AnalyticsGuardrailMapper
import com.capyclub.app.analytics.AnalyticsValue
import com.capyclub.app.analytics.GA4Adapter
import com.capyclub.app.analytics.GA4Event
import com.capyclub.app.analytics.NoOpAnalyticsAdapter
import com.capyclub.app.analytics.WidgetRenderingMode
import com.capyclub.app.analytics.WorkoutLoggedSource
import com.capyclub.app.analytics.eventName
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.WorkoutModality
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

class AnalyticsTest {
	@Test
	fun allEventNamesMatchCatalog() {
		val eventsToNames = listOf(
			AnalyticsEvent.AppOpened(3, "2", SubscriptionTier.FREE) to "app_opened",
			AnalyticsEvent.ReturnedAfterPause("cozy", 16) to "returned_after_pause",
			AnalyticsEvent.WidgetStatusSynced(true, "medium", WidgetRenderingMode.ACCENTED) to "widget_status_synced",
			AnalyticsEvent.WidgetDeeplinkOpened(2, "normal") to "widget_deeplink_opened",
			AnalyticsEvent.OnboardingStepViewed(1) to "onboarding_step_viewed",
			AnalyticsEvent.OnboardingCompleted(false, 3, "prompt_completed") to "onboarding_completed",
			AnalyticsEvent.HealthFirstSyncObserved("ios") to "health_first_sync_observed",
			AnalyticsEvent.WorkoutLogged(
				source = WorkoutLoggedSource.LiveWorkout(modality = WorkoutModality.WEIGHTLIFTING, isMinimumDay = false),
				muscleMemoryBonusApplied = false,
			) to "workout_logged",
			AnalyticsEvent.WeeklyGoalMet(3, true) to "weekly_goal_met",
			AnalyticsEvent.EvolutionMilestoneReached("3A", 14) to "evolution_milestone_reached",
			AnalyticsEvent.Stage3InferenceOutcome("STRENGTH", "accepted") to "stage3_inference_outcome",
			AnalyticsEvent.StylePathSwitched("courtesy_24h", "STRENGTH", "AGILITY") to "style_path_switched",
			AnalyticsEvent.ShareCardExported("club_receipt", true, "instagram") to "share_card_exported",
			AnalyticsEvent.StorefrontItemPreviewed("HEAD", "cap_01", SubscriptionTier.PRO) to
				"storefront_item_previewed",
			AnalyticsEvent.StampItemRedeemed("scene_01", "FREE", 50) to "stamp_item_redeemed",
			AnalyticsEvent.PaywallViewed("storefront", "HEAD", "cap_01", true, false) to "paywall_viewed",
			AnalyticsEvent.PaywallDismissed(false, 12) to "paywall_dismissed",
			AnalyticsEvent.PurchaseOutcomeTracked("purchased", "annual", "tier_1", true) to "purchase_outcome",
			AnalyticsEvent.RestorePurchasesAttempted("restored") to "restore_purchases_attempted",
			AnalyticsEvent.ProExpiredBannerSeen to "pro_expired_banner_seen",
		)

		val actualNames = eventsToNames.map { (event, _) -> event.eventName }

		val expectedNames = eventsToNames.map { (_, expectedName) -> expectedName }
		assertEquals(expectedNames, actualNames)
	}

	@Test
	fun analyticsValueWireStrings() {
		val stringValue = AnalyticsValue.StringValue("3A")
		val intValue = AnalyticsValue.IntValue(42)
		val doubleValue = AnalyticsValue.DoubleValue(1.5)
		val booleanValue = AnalyticsValue.BooleanValue(true)

		val stringWire = stringValue.asWireString()
		val intWire = intValue.asWireString()
		val doubleWire = doubleValue.asWireString()
		val booleanWire = booleanValue.asWireString()

		assertEquals("3A", stringWire)
		assertEquals("42", intWire)
		assertEquals("1.5", doubleWire)
		assertEquals("true", booleanWire)
	}

	@Test
	fun passiveClaimOmitsModalityAndMinimumDay() {
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.PassiveClaim,
			muscleMemoryBonusApplied = true,
		)

		val payload = AnalyticsGuardrailMapper.toPayload(event)

		assertEquals("workout_logged", payload.name)
		assertEquals("passive_claim", payload.parameters["source"])
		assertEquals("true", payload.parameters["muscle_memory_bonus_applied"])
		assertFalse(payload.parameters.containsKey("modality"))
		assertFalse(payload.parameters.containsKey("is_minimum_day"))
	}

	@Test
	fun healthKitBackedStepsStripAttributesRegardlessOfSource() {
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.RetroactiveLog(modality = WorkoutModality.WALKING, isMinimumDay = true),
			muscleMemoryBonusApplied = false,
		)

		val payload = AnalyticsGuardrailMapper.toPayload(
			event = event,
			isHealthKitBackedSteps = true,
		)

		assertEquals("retroactive_log", payload.parameters["source"])
		assertEquals("false", payload.parameters["muscle_memory_bonus_applied"])
		assertFalse(payload.parameters.containsKey("modality"))
		assertFalse(payload.parameters.containsKey("is_minimum_day"))
	}

	@Test
	fun liveWorkoutSourcePreservesModalityWhenNotHealthKitDerived() {
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.LiveWorkout(modality = WorkoutModality.WEIGHTLIFTING, isMinimumDay = false),
			muscleMemoryBonusApplied = true,
		)

		val liveWorkoutPayload = AnalyticsGuardrailMapper.toPayload(event)

		assertEquals("live_workout", liveWorkoutPayload.parameters["source"])
		assertEquals("WEIGHTLIFTING", liveWorkoutPayload.parameters["modality"])
		assertEquals("false", liveWorkoutPayload.parameters["is_minimum_day"])
		assertEquals("true", liveWorkoutPayload.parameters["muscle_memory_bonus_applied"])
	}

	@Test
	fun retroactiveLogSourcePreservesModalityWhenNotHealthKitDerived() {
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.RetroactiveLog(modality = WorkoutModality.YOGA, isMinimumDay = true),
			muscleMemoryBonusApplied = false,
		)

		val retroPayload = AnalyticsGuardrailMapper.toPayload(event)

		assertEquals("retroactive_log", retroPayload.parameters["source"])
		assertEquals("YOGA", retroPayload.parameters["modality"])
		assertEquals("true", retroPayload.parameters["is_minimum_day"])
		assertEquals("false", retroPayload.parameters["muscle_memory_bonus_applied"])
	}

	@Test
	fun onboardingHealthStatusSanitizedToPromptCompletedOnIos() {
		val denied = AnalyticsEvent.OnboardingCompleted(
			usedDefaultName = true,
			weeklyGoal = 4,
			healthStatus = "denied",
		)

		val sanitizedIos = AnalyticsGuardrailMapper.sanitize(denied, isIos = true)
			as AnalyticsEvent.OnboardingCompleted

		assertEquals(AnalyticsGuardrailMapper.HEALTH_STATUS_PROMPT_COMPLETED, sanitizedIos.healthStatus)
	}

	@Test
	fun buildOnboardingCompletedUsesSkippedWhenPromptIncomplete() {
		val usedDefaultName = false
		val weeklyGoal = 3
		val healthPromptCompleted = false

		val skipped = AnalyticsGuardrailMapper.buildOnboardingCompleted(
			usedDefaultName = usedDefaultName,
			weeklyGoal = weeklyGoal,
			healthPromptCompleted = healthPromptCompleted,
		)

		assertEquals(AnalyticsGuardrailMapper.HEALTH_STATUS_SKIPPED, skipped.healthStatus)
	}

	@Test
	fun onboardingHealthStatusPreservedOnAndroid() {
		val denied = AnalyticsEvent.OnboardingCompleted(
			usedDefaultName = true,
			weeklyGoal = 4,
			healthStatus = "denied",
		)

		val sanitizedAndroid = AnalyticsGuardrailMapper.sanitize(denied, isIos = false)
			as AnalyticsEvent.OnboardingCompleted

		assertEquals("denied", sanitizedAndroid.healthStatus)
	}

	@Test
	fun userPropertiesStripBlockedPiiAndHealthKeys() {
		val properties = mapOf(
			"current_stage" to AnalyticsValue.StringValue("3A"),
			"is_pro" to AnalyticsValue.BooleanValue(true),
			"steps" to AnalyticsValue.IntValue(8000),
			"health_status" to AnalyticsValue.StringValue("authorized"),
			"healthkit_steps" to AnalyticsValue.IntValue(5000),
			"hk_workout_count" to AnalyticsValue.IntValue(10),
			"workout_notes" to AnalyticsValue.StringValue("felt tired"),
			"private_photo" to AnalyticsValue.StringValue("path.jpg"),
			"mascot_name" to AnalyticsValue.StringValue("Boba"),
			"email" to AnalyticsValue.StringValue("a@b.com"),
			"idfa" to AnalyticsValue.StringValue("123"),
		)

		val sanitized = AnalyticsGuardrailMapper.sanitizeUserProperties(properties)

		assertEquals(setOf("current_stage", "is_pro"), sanitized.keys)
	}

	@Test
	fun noOpAdapterAcceptsAllCalls() {
		val adapter = NoOpAnalyticsAdapter()

		adapter.setUserProperties(mapOf("tier" to AnalyticsValue.StringValue("FREE")))
		adapter.track(AnalyticsEvent.ProExpiredBannerSeen)
		adapter.resetAnonymousId()

		// No exception thrown for any no-op call.
	}

	@Test
	fun ga4AdapterEmitsSanitizedEvents() {
		val sent = mutableListOf<GA4Event>()
		val ids = ArrayDeque(listOf("anon-1", "anon-2"))
		val adapter = GA4Adapter(
			transport = { event -> sent.add(event) },
			isIos = true,
			anonymousIdGenerator = { ids.removeFirst() },
		)
		adapter.setUserProperties(
			mapOf(
				"tier" to AnalyticsValue.StringValue("FREE"),
				"healthkit_steps" to AnalyticsValue.IntValue(4200),
			),
		)

		adapter.track(
			AnalyticsEvent.AppOpened(
				daysSinceInstall = 5,
				currentStageId = "2",
				subscriptionTier = SubscriptionTier.FREE,
			),
		)
		adapter.track(AnalyticsEvent.ReturnedAfterPause(pauseTier = "chilling", daysAbsent = 6))
		adapter.track(
			AnalyticsEvent.WidgetStatusSynced(
				hasWidget = true,
				widgetSize = "small",
				renderingMode = WidgetRenderingMode.FULL_COLOR,
			),
		)
		adapter.track(AnalyticsEvent.WidgetDeeplinkOpened(daysSinceLastAppOpen = 4, capyState = "chilling"))
		adapter.track(
			AnalyticsEvent.WorkoutLogged(
				source = WorkoutLoggedSource.PassiveClaim,
				muscleMemoryBonusApplied = true,
			),
		)
		adapter.track(
			event = AnalyticsEvent.WorkoutLogged(
				source = WorkoutLoggedSource.RetroactiveLog(modality = WorkoutModality.WALKING, isMinimumDay = true),
				muscleMemoryBonusApplied = false,
			),
			isHealthKitBackedSteps = true,
		)

		assertEquals(6, sent.size)
		assertEquals("app_opened", sent[0].name)
		assertEquals("anon-1", sent[0].appInstanceId)
		assertEquals("2", sent[0].params["current_stage_id"])
		assertEquals("FREE", sent[0].params["subscription_tier"])
		assertEquals("FREE", sent[0].params["tier"])
		assertFalse(sent[0].params.containsKey("healthkit_steps"))

		assertEquals("returned_after_pause", sent[1].name)
		assertEquals("widget_status_synced", sent[2].name)
		assertEquals("full_color", sent[2].params["rendering_mode"])
		assertEquals("widget_deeplink_opened", sent[3].name)
		assertEquals("chilling", sent[3].params["capy_state"])

		assertEquals("workout_logged", sent[4].name)
		assertFalse(sent[4].params.containsKey("modality"))
		assertFalse(sent[4].params.containsKey("is_minimum_day"))

		assertEquals("workout_logged", sent[5].name)
		assertFalse(sent[5].params.containsKey("modality"))
		assertFalse(sent[5].params.containsKey("is_minimum_day"))
	}

	@Test
	fun storefrontItemPreviewedOmitsNullRequiredTierAndEmitsProTier() {
		val freeItem = AnalyticsEvent.StorefrontItemPreviewed(
			tab = "HEAD",
			itemId = "cap_free",
			requiredTier = null,
		)
		val proItem = AnalyticsEvent.StorefrontItemPreviewed(
			tab = "HEAD",
			itemId = "cap_pro",
			requiredTier = SubscriptionTier.PRO,
		)

		val freePayload = AnalyticsGuardrailMapper.toPayload(freeItem)
		val proPayload = AnalyticsGuardrailMapper.toPayload(proItem)

		assertFalse(freePayload.parameters.containsKey("required_tier"))
		assertEquals("PRO", proPayload.parameters["required_tier"])
	}

	@Test
	fun widgetRenderingModeEmitsExpectedWireValues() {
		val modes = listOf(
			WidgetRenderingMode.FULL_COLOR,
			WidgetRenderingMode.ACCENTED,
			WidgetRenderingMode.VIBRANT,
			WidgetRenderingMode.UNKNOWN,
		)

		val wireValues = modes.map { mode ->
			val event = AnalyticsEvent.WidgetStatusSynced(
				hasWidget = true,
				widgetSize = "medium",
				renderingMode = mode,
			)
			AnalyticsGuardrailMapper.toPayload(event).parameters["rendering_mode"]
		}

		assertEquals(listOf("full_color", "accented", "vibrant", "unknown"), wireValues)
	}

	@Test
	fun ga4AdapterResetsAppInstanceIdAndClearsUserProperties() {
		val sent = mutableListOf<GA4Event>()
		val ids = ArrayDeque(listOf("anon-1", "anon-2"))
		val adapter = GA4Adapter(
			transport = { event -> sent.add(event) },
			isIos = true,
			anonymousIdGenerator = { ids.removeFirst() },
		)
		adapter.setUserProperties(
			mapOf("tier" to AnalyticsValue.StringValue("FREE")),
		)

		adapter.resetAnonymousId()
		adapter.track(AnalyticsEvent.ProExpiredBannerSeen)

		assertEquals("anon-2", adapter.currentAppInstanceId)
		assertEquals(1, sent.size)
		assertEquals("anon-2", sent[0].appInstanceId)
		assertFalse(sent[0].params.containsKey("tier"))
	}

	@Test
	fun generatedUuidV4HasValidFormatAndChanges() {
		val uuidRegex = Regex("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")

		val first = GA4Adapter.generateRandomUuidV4()
		val second = GA4Adapter.generateRandomUuidV4()

		assertTrue(uuidRegex.matches(first))
		assertTrue(uuidRegex.matches(second))
		assertNotEquals(first, second)
	}
}
