package com.capyclub.app

import com.capyclub.app.analytics.AnalyticsEvent
import com.capyclub.app.analytics.AnalyticsGuardrailMapper
import com.capyclub.app.analytics.AnalyticsValue
import com.capyclub.app.analytics.NoOpAnalyticsAdapter
import com.capyclub.app.analytics.TelemetryDeckAdapter
import com.capyclub.app.analytics.TelemetryDeckSignal
import com.capyclub.app.analytics.WorkoutLoggedSource
import com.capyclub.app.analytics.eventName
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

class AnalyticsTest {
	@Test
	fun allEventNamesMatchCatalog() {
		// Given
		val eventsToNames = listOf(
			AnalyticsEvent.AppOpened(3, "2", false) to "app_opened",
			AnalyticsEvent.ReturnedAfterPause("cozy", 16) to "returned_after_pause",
			AnalyticsEvent.WidgetStatusSynced(true, "medium", "accented") to "widget_status_synced",
			AnalyticsEvent.WidgetDeeplinkOpened(2, "normal") to "widget_deeplink_opened",
			AnalyticsEvent.OnboardingStepViewed(1) to "onboarding_step_viewed",
			AnalyticsEvent.OnboardingCompleted(false, 3, "prompt_completed") to "onboarding_completed",
			AnalyticsEvent.HealthFirstSyncObserved("ios") to "health_first_sync_observed",
			AnalyticsEvent.WorkoutLogged(
				source = WorkoutLoggedSource.Timer(modality = "WEIGHTLIFTING", isMinimumDay = false),
				muscleMemoryBonusApplied = false,
			) to "workout_logged",
			AnalyticsEvent.WeeklyGoalMet(3, true) to "weekly_goal_met",
			AnalyticsEvent.EvolutionMilestoneReached("3A", 14) to "evolution_milestone_reached",
			AnalyticsEvent.Stage3InferenceOutcome("STRENGTH", "accepted") to "stage3_inference_outcome",
			AnalyticsEvent.StylePathSwitched("courtesy_24h", "STRENGTH", "AGILITY") to "style_path_switched",
			AnalyticsEvent.ShareCardExported("club_receipt", true, "instagram") to "share_card_exported",
			AnalyticsEvent.StorefrontItemPreviewed("HEAD", "cap_01", true) to "storefront_item_previewed",
			AnalyticsEvent.StampItemRedeemed("scene_01", "FREE", 50) to "stamp_item_redeemed",
			AnalyticsEvent.PaywallViewed("storefront", "HEAD", "cap_01", true, false) to "paywall_viewed",
			AnalyticsEvent.PaywallDismissed(false, 12) to "paywall_dismissed",
			AnalyticsEvent.PurchaseOutcomeTracked("purchased", "annual", "tier_1", true) to "purchase_outcome",
			AnalyticsEvent.RestorePurchasesAttempted("restored") to "restore_purchases_attempted",
			AnalyticsEvent.ProExpiredBannerSeen to "pro_expired_banner_seen",
		)

		// When
		val actualNames = eventsToNames.map { (event, _) -> event.eventName }

		// Then
		val expectedNames = eventsToNames.map { (_, expectedName) -> expectedName }
		assertEquals(expectedNames, actualNames)
	}

	@Test
	fun analyticsValueWireStrings() {
		// Given
		val stringValue = AnalyticsValue.StringValue("3A")
		val intValue = AnalyticsValue.IntValue(42)
		val doubleValue = AnalyticsValue.DoubleValue(1.5)
		val booleanValue = AnalyticsValue.BooleanValue(true)

		// When
		val stringWire = stringValue.asWireString()
		val intWire = intValue.asWireString()
		val doubleWire = doubleValue.asWireString()
		val booleanWire = booleanValue.asWireString()

		// Then
		assertEquals("3A", stringWire)
		assertEquals("42", intWire)
		assertEquals("1.5", doubleWire)
		assertEquals("true", booleanWire)
	}

	@Test
	fun passiveClaimOmitsModalityAndMinimumDay() {
		// Given
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.PassiveClaim,
			muscleMemoryBonusApplied = true,
		)

		// When
		val payload = AnalyticsGuardrailMapper.toPayload(event)

		// Then
		assertEquals("workout_logged", payload.name)
		assertEquals("passive_claim", payload.parameters["source"])
		assertEquals("true", payload.parameters["muscle_memory_bonus_applied"])
		assertFalse(payload.parameters.containsKey("modality"))
		assertFalse(payload.parameters.containsKey("is_minimum_day"))
	}

	@Test
	fun healthKitBackedStepsStripAttributesRegardlessOfSource() {
		// Given
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.TwoTapRetro(modality = "WALKING", isMinimumDay = true),
			muscleMemoryBonusApplied = false,
		)

		// When
		val payload = AnalyticsGuardrailMapper.toPayload(
			event = event,
			isHealthKitBackedSteps = true,
		)

		// Then
		assertEquals("2_tap_retro", payload.parameters["source"])
		assertEquals("false", payload.parameters["muscle_memory_bonus_applied"])
		assertFalse(payload.parameters.containsKey("modality"))
		assertFalse(payload.parameters.containsKey("is_minimum_day"))
	}

	@Test
	fun timerSourcePreservesModalityWhenNotHealthKitDerived() {
		// Given
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.Timer(modality = "WEIGHTLIFTING", isMinimumDay = false),
			muscleMemoryBonusApplied = true,
		)

		// When
		val timerPayload = AnalyticsGuardrailMapper.toPayload(event)

		// Then
		assertEquals("timer", timerPayload.parameters["source"])
		assertEquals("WEIGHTLIFTING", timerPayload.parameters["modality"])
		assertEquals("false", timerPayload.parameters["is_minimum_day"])
		assertEquals("true", timerPayload.parameters["muscle_memory_bonus_applied"])
	}

	@Test
	fun twoTapRetroSourcePreservesModalityWhenNotHealthKitDerived() {
		// Given
		val event = AnalyticsEvent.WorkoutLogged(
			source = WorkoutLoggedSource.TwoTapRetro(modality = "YOGA", isMinimumDay = true),
			muscleMemoryBonusApplied = false,
		)

		// When
		val retroPayload = AnalyticsGuardrailMapper.toPayload(event)

		// Then
		assertEquals("2_tap_retro", retroPayload.parameters["source"])
		assertEquals("YOGA", retroPayload.parameters["modality"])
		assertEquals("true", retroPayload.parameters["is_minimum_day"])
		assertEquals("false", retroPayload.parameters["muscle_memory_bonus_applied"])
	}

	@Test
	fun onboardingHealthStatusSanitizedToPromptCompletedOnIos() {
		// Given
		val denied = AnalyticsEvent.OnboardingCompleted(
			usedDefaultName = true,
			weeklyGoal = 4,
			healthStatus = "denied",
		)

		// When
		val sanitizedIos = AnalyticsGuardrailMapper.sanitize(denied, isIos = true)
			as AnalyticsEvent.OnboardingCompleted

		// Then
		assertEquals(AnalyticsGuardrailMapper.HEALTH_STATUS_PROMPT_COMPLETED, sanitizedIos.healthStatus)
	}

	@Test
	fun buildOnboardingCompletedUsesSkippedWhenPromptIncomplete() {
		// Given
		val usedDefaultName = false
		val weeklyGoal = 3
		val healthPromptCompleted = false

		// When
		val skipped = AnalyticsGuardrailMapper.buildOnboardingCompleted(
			usedDefaultName = usedDefaultName,
			weeklyGoal = weeklyGoal,
			healthPromptCompleted = healthPromptCompleted,
		)

		// Then
		assertEquals(AnalyticsGuardrailMapper.HEALTH_STATUS_SKIPPED, skipped.healthStatus)
	}

	@Test
	fun onboardingHealthStatusPreservedOnAndroid() {
		// Given
		val denied = AnalyticsEvent.OnboardingCompleted(
			usedDefaultName = true,
			weeklyGoal = 4,
			healthStatus = "denied",
		)

		// When
		val sanitizedAndroid = AnalyticsGuardrailMapper.sanitize(denied, isIos = false)
			as AnalyticsEvent.OnboardingCompleted

		// Then
		assertEquals("denied", sanitizedAndroid.healthStatus)
	}

	@Test
	fun userPropertiesStripBlockedPiiAndHealthKeys() {
		// Given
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

		// When
		val sanitized = AnalyticsGuardrailMapper.sanitizeUserProperties(properties)

		// Then
		assertEquals(setOf("current_stage", "is_pro"), sanitized.keys)
	}

	@Test
	fun noOpAdapterAcceptsAllCalls() {
		// Given
		val adapter = NoOpAnalyticsAdapter()

		// When
		adapter.setUserProperties(mapOf("tier" to AnalyticsValue.StringValue("FREE")))
		adapter.track(AnalyticsEvent.ProExpiredBannerSeen)
		adapter.resetAnonymousId()

		// Then
		// No exception thrown for any no-op call.
	}

	@Test
	fun telemetryDeckAdapterEmitsSanitizedSignals() {
		// Given
		val sent = mutableListOf<TelemetryDeckSignal>()
		val ids = ArrayDeque(listOf("anon-1", "anon-2"))
		val adapter = TelemetryDeckAdapter(
			transport = { signal -> sent.add(signal) },
			isIos = true,
			anonymousIdGenerator = { ids.removeFirst() },
		)
		adapter.setUserProperties(
			mapOf(
				"tier" to AnalyticsValue.StringValue("FREE"),
				"healthkit_steps" to AnalyticsValue.IntValue(4200),
			),
		)

		// When
		adapter.track(AnalyticsEvent.AppOpened(daysSinceInstall = 5, currentStage = "2", isPro = false))
		adapter.track(AnalyticsEvent.ReturnedAfterPause(pauseTier = "chilling", daysAbsent = 6))
		adapter.track(
			AnalyticsEvent.WidgetStatusSynced(hasWidget = true, widgetSize = "small", renderingMode = "fullColor"),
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
				source = WorkoutLoggedSource.TwoTapRetro(modality = "WALKING", isMinimumDay = true),
				muscleMemoryBonusApplied = false,
			),
			isHealthKitBackedSteps = true,
		)

		// Then
		assertEquals(6, sent.size)
		assertEquals("app_opened", sent[0].type)
		assertEquals("anon-1", sent[0].clientUser)
		assertEquals("FREE", sent[0].payload["tier"])
		assertFalse(sent[0].payload.containsKey("healthkit_steps"))

		assertEquals("returned_after_pause", sent[1].type)
		assertEquals("widget_status_synced", sent[2].type)
		assertEquals("fullColor", sent[2].payload["rendering_mode"])
		assertEquals("widget_deeplink_opened", sent[3].type)
		assertEquals("chilling", sent[3].payload["capy_state"])

		assertEquals("workout_logged", sent[4].type)
		assertFalse(sent[4].payload.containsKey("modality"))
		assertFalse(sent[4].payload.containsKey("is_minimum_day"))

		assertEquals("workout_logged", sent[5].type)
		assertFalse(sent[5].payload.containsKey("modality"))
		assertFalse(sent[5].payload.containsKey("is_minimum_day"))
	}

	@Test
	fun telemetryDeckAdapterResetsAnonymousIdAndClearsUserProperties() {
		// Given
		val sent = mutableListOf<TelemetryDeckSignal>()
		val ids = ArrayDeque(listOf("anon-1", "anon-2"))
		val adapter = TelemetryDeckAdapter(
			transport = { signal -> sent.add(signal) },
			isIos = true,
			anonymousIdGenerator = { ids.removeFirst() },
		)
		adapter.setUserProperties(
			mapOf("tier" to AnalyticsValue.StringValue("FREE")),
		)

		// When
		adapter.resetAnonymousId()
		adapter.track(AnalyticsEvent.ProExpiredBannerSeen)

		// Then
		assertEquals("anon-2", adapter.currentAnonymousId)
		assertEquals(1, sent.size)
		assertEquals("anon-2", sent[0].clientUser)
		assertFalse(sent[0].payload.containsKey("tier"))
	}

	@Test
	fun generatedUuidV4HasValidFormatAndChanges() {
		// Given
		val uuidRegex = Regex("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")

		// When
		val first = TelemetryDeckAdapter.generateRandomUuidV4()
		val second = TelemetryDeckAdapter.generateRandomUuidV4()

		// Then
		assertTrue(uuidRegex.matches(first))
		assertTrue(uuidRegex.matches(second))
		assertNotEquals(first, second)
	}
}
