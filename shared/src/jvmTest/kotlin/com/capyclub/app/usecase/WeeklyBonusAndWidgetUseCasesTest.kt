package com.capyclub.app.usecase

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.capyclub.app.MoodState
import com.capyclub.app.SessionSource
import com.capyclub.app.StampLedgerReason
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.DatabaseFactory
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.model.CosmeticAssetRef
import com.capyclub.app.model.CosmeticAssetSource
import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.CosmeticItem
import com.capyclub.app.model.CosmeticUnlockRequirement
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WidgetSnapshot
import com.capyclub.app.model.WorkoutModality
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class WeeklyBonusAndWidgetUseCasesTest {
	private fun dateEpochMs(dateIso: String, hourUtc: Int = 12): Long =
		CalendarDateMath.localEpochDayStartEpochMs(CalendarDateMath.parseIsoDateToEpochDay(dateIso), 0) +
			hourUtc * TimeConstants.MILLIS_PER_HOUR

	private fun sampleCatalog(): CosmeticCatalog = InMemoryCosmeticCatalog(
		listOf(
			CosmeticItem(
				id = "head_default",
				category = CosmeticCategory.HEAD,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("head_default", CosmeticAssetSource.Bundled("head_default")),
				isDefault = true,
			),
			CosmeticItem(
				id = "scene_default",
				category = CosmeticCategory.SCENE,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("scene_default", CosmeticAssetSource.Bundled("scene_default")),
				isDefault = true,
			),
			CosmeticItem(
				id = "frame_default",
				category = CosmeticCategory.WIDGET_FRAME,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("frame_default", CosmeticAssetSource.Bundled("frame_default")),
				isDefault = true,
			),
			CosmeticItem(
				id = "card_default",
				category = CosmeticCategory.CARD_THEME,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("card_default", CosmeticAssetSource.Bundled("card_default")),
				isDefault = true,
			),
		),
	)

	private fun seedProfile(
		db: CapyClubDatabase,
		onboardedDateIso: String = "2026-12-01",
		weeklyGoal: Int = 3,
		weekStartDay: Int = 1,
		pendingWeekStartDay: Int? = null,
		updatedAtEpochMs: Long = dateEpochMs(onboardedDateIso, 8),
	) {
		val onboardedAt = dateEpochMs(onboardedDateIso, 8)
		db.userProfileQueries.upsertProfile(
			id = DEFAULT_PROFILE_ID,
			onboarded_at_epoch_ms = onboardedAt,
			onboarded_date_iso = onboardedDateIso,
			week_start_day = weekStartDay.toLong(),
			pending_week_start_day = pendingWeekStartDay?.toLong(),
			unlocked_stage_number = 1L,
			unlocked_node_id = "1",
			active_path = null,
			stage3_banner_deferred = 0L,
			guard_36_plus_shown = 0L,
			return_bonus_remaining = 0L,
			pro_card_dismissed_at_epoch_ms = null,
			pro_expired_banner_pending = 0L,
			last_path_switch_epoch_ms = null,
			courtesy_switch_expires_epoch_ms = null,
			updated_at = updatedAtEpochMs,
		)
		db.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.MASCOT_NAME, "Mochi", onboardedAt)
		db.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.WEEKLY_GOAL, weeklyGoal.toString(), onboardedAt)
	}

	private fun seedSession(
		db: CapyClubDatabase,
		sessionId: String,
		dateIso: String,
		modality: WorkoutModality = WorkoutModality.RUNNING,
		hourUtc: Int = 10,
	) {
		val ts = dateEpochMs(dateIso, hourUtc)
		db.sessionsQueries.insertSession(
			id = sessionId,
			source = SessionSource.RETROACTIVE_LOG.name,
			modality = modality.name,
			is_minimum_day = 0L,
			started_at_epoch_ms = ts - 1_800_000L,
			ended_at_epoch_ms = ts,
			duration_seconds = 1_800L,
			active_seconds = 1_800L,
			rest_seconds = 0L,
			external_health_uuid = null,
			calendar_date_iso = dateIso,
			updated_at = ts,
		)
		db.stampLedgerQueries.appendLedgerEntry(
			id = "base-$sessionId",
			delta = 10L,
			reason = StampLedgerReason.BASE_WORKOUT.name,
			reference_session_id = sessionId,
			week_key_iso = "2026-W52",
			created_at_epoch_ms = ts,
		)
	}

	@Test
	fun reconcileWeeklyBonusAwardsAfterMidnightRestDayAndIsIdempotent() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val bus = DomainChangeBus()
		val events = mutableListOf<DomainChangeEvent>()
		val snapshots = mutableListOf<WidgetSnapshot>()
		bus.subscribe { events.add(it) }
		val hook = WidgetSnapshotHook { snapshots.add(it) }
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = sampleCatalog())
		val reconcile = ReconcileWeeklyBonusUseCase(executor, buildSnapshot, changeBus = bus, widgetSnapshotHook = hook)
		seedProfile(db, onboardedDateIso = "2026-12-21", weeklyGoal = 3, weekStartDay = 1)
		listOf("2026-12-21", "2026-12-22", "2026-12-23").forEachIndexed { idx, day ->
			seedSession(db, "s-$idx", day)
		}

		val fridayResult = reconcile.execute(ReconcileWeeklyBonusRequest(nowEpochMs = dateEpochMs("2026-12-25", 9)))
		val secondPass = reconcile.execute(ReconcileWeeklyBonusRequest(nowEpochMs = dateEpochMs("2026-12-25", 10)))

		assertEquals(1, fridayResult.awardedOutcomes.size)
		assertEquals("2026-W52", fridayResult.awardedOutcomes.first().weekKeyIso)
		assertEquals(70, fridayResult.awardedOutcomes.first().bonusStamps)
		assertEquals(100L, db.stampLedgerQueries.selectBalance().executeAsOne().MAX)
		assertTrue(fridayResult.widgetSnapshot.restedBonusReady)
		assertTrue(secondPass.awardedOutcomes.isEmpty())
		assertEquals(1, snapshots.size)
		assertTrue(events.contains(DomainChangeEvent.WeeklyBonusReconciled("2026-W52", 70)))
	}

	@Test
	fun reconcileWeeklyBonusAppliesPendingWeekStartDayRolloverAtBoundary() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val bus = DomainChangeBus()
		val events = mutableListOf<DomainChangeEvent>()
		bus.subscribe { events.add(it) }
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = sampleCatalog())
		val reconcile = ReconcileWeeklyBonusUseCase(executor, buildSnapshot, changeBus = bus)
		seedProfile(
			db = db,
			onboardedDateIso = "2026-12-14",
			weeklyGoal = 2,
			weekStartDay = 1,
			pendingWeekStartDay = 7,
			updatedAtEpochMs = dateEpochMs("2026-12-23", 10),
		)
		seedSession(db, "w52-1", "2026-12-21", WorkoutModality.YOGA)
		seedSession(db, "w52-2", "2026-12-22", WorkoutModality.YOGA)

		val beforeBoundary = reconcile.execute(ReconcileWeeklyBonusRequest(nowEpochMs = dateEpochMs("2026-12-24", 10)))
		val afterBoundary = reconcile.execute(ReconcileWeeklyBonusRequest(nowEpochMs = dateEpochMs("2026-12-29", 10)))

		assertFalse(beforeBoundary.weekStartDayRolledOver)
		assertEquals(1, beforeBoundary.awardedOutcomes.size)
		assertTrue(afterBoundary.weekStartDayRolledOver)
		val profile = db.userProfileQueries.selectProfile().executeAsOne()
		assertEquals(7L, profile.week_start_day)
		assertNull(profile.pending_week_start_day)
		assertTrue(events.contains(DomainChangeEvent.ProfileUpdated))
	}

	@Test
	fun buildWidgetSnapshotCoversPreOnboardingAndActiveGlowAndOfflineRestConfirmation() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = sampleCatalog())
		val monday = dateEpochMs("2026-12-21", 10)

		val preOnboarding = buildSnapshot.execute(BuildWidgetSnapshotRequest(SubscriptionTier.FREE, monday))
		seedProfile(db, onboardedDateIso = "2026-12-21", weeklyGoal = 3, weekStartDay = 1)
		listOf("2026-12-21", "2026-12-22", "2026-12-23").forEachIndexed { idx, day ->
			seedSession(db, "s-$idx", day, WorkoutModality.WEIGHTLIFTING)
		}
		val wednesdayGlow =
			buildSnapshot.execute(BuildWidgetSnapshotRequest(SubscriptionTier.PRO, dateEpochMs("2026-12-23", 11)))
		val thursdayIdle =
			buildSnapshot.execute(BuildWidgetSnapshotRequest(SubscriptionTier.FREE, dateEpochMs("2026-12-24", 15)))

		assertFalse(preOnboarding.isOnboarded)
		assertEquals("1", preOnboarding.stageId)
		assertEquals(MoodState.NORMAL, preOnboarding.moodState)
		assertEquals(0L, preOnboarding.day4TransitionEpochMs)
		assertTrue(wednesdayGlow.isOnboarded)
		assertEquals("Mochi", wednesdayGlow.mascotName)
		assertEquals(MoodState.ACTIVE_GLOW, wednesdayGlow.moodState)
		assertEquals(dateEpochMs("2026-12-23", 12), wednesdayGlow.glowExpiresAtEpochMs)
		assertEquals(3, wednesdayGlow.weeklyCompleted)
		assertFalse(wednesdayGlow.restedBonusReady)
		assertEquals(dateEpochMs("2026-12-25", 0), wednesdayGlow.restedBonusReadyAtEpochMs)
		assertEquals(MoodState.NORMAL, thursdayIdle.moodState)
		assertNull(thursdayIdle.glowExpiresAtEpochMs)
		assertEquals(dateEpochMs("2026-12-25", 0), thursdayIdle.restedBonusReadyAtEpochMs)
		assertNotNull(thursdayIdle.equippedHeadAsset)
	}
}
