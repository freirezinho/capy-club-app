package com.capyclub.app.usecase

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.capyclub.app.MoodState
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
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class EconomyCosmeticsAndWidgetUseCasesTest {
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
				id = "head_bandana",
				category = CosmeticCategory.HEAD,
				unlockRequirement = CosmeticUnlockRequirement.Stamps(30),
				assetRef = CosmeticAssetRef("head_bandana", CosmeticAssetSource.Bundled("head_bandana")),
			),
			CosmeticItem(
				id = "head_crown_pro",
				category = CosmeticCategory.HEAD,
				unlockRequirement = CosmeticUnlockRequirement.Tier(SubscriptionTier.PRO),
				assetRef = CosmeticAssetRef("head_crown_pro", CosmeticAssetSource.Bundled("head_crown_pro")),
			),
			CosmeticItem(
				id = "scene_default",
				category = CosmeticCategory.SCENE,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("scene_default", CosmeticAssetSource.Bundled("scene_default")),
				isDefault = true,
			),
			CosmeticItem(
				id = "scene_onsen_pro",
				category = CosmeticCategory.SCENE,
				unlockRequirement = CosmeticUnlockRequirement.Tier(SubscriptionTier.PRO),
				assetRef = CosmeticAssetRef("scene_onsen_pro", CosmeticAssetSource.Bundled("scene_onsen_pro")),
			),
			CosmeticItem(
				id = "frame_default",
				category = CosmeticCategory.WIDGET_FRAME,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("frame_default", CosmeticAssetSource.Bundled("frame_default")),
				isDefault = true,
			),
			CosmeticItem(
				id = "frame_gold_pro",
				category = CosmeticCategory.WIDGET_FRAME,
				unlockRequirement = CosmeticUnlockRequirement.Tier(SubscriptionTier.PRO),
				assetRef = CosmeticAssetRef("frame_gold_pro", CosmeticAssetSource.Bundled("frame_gold_pro")),
			),
			CosmeticItem(
				id = "card_default",
				category = CosmeticCategory.CARD_THEME,
				unlockRequirement = CosmeticUnlockRequirement.Default,
				assetRef = CosmeticAssetRef("card_default", CosmeticAssetSource.Bundled("card_default")),
				isDefault = true,
			),
			CosmeticItem(
				id = "card_retro_pro",
				category = CosmeticCategory.CARD_THEME,
				unlockRequirement = CosmeticUnlockRequirement.TierAndStamps(SubscriptionTier.PRO, 20),
				assetRef = CosmeticAssetRef("card_retro_pro", CosmeticAssetSource.Bundled("card_retro_pro")),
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

	@Test
	fun reconcileWeeklyBonusAwardsAfterMidnightRestDayAndIsIdempotent() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val bus = DomainChangeBus()
		val events = mutableListOf<DomainChangeEvent>()
		val snapshots = mutableListOf<WidgetSnapshot>()
		bus.subscribe { events.add(it) }
		val hook = WidgetSnapshotHook { snapshots.add(it) }
		val catalog = sampleCatalog()
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = catalog)
		val completeWorkout = CompleteWorkoutUseCase(executor, buildSnapshot, changeBus = bus, widgetSnapshotHook = hook)
		val reconcile = ReconcileWeeklyBonusUseCase(executor, buildSnapshot, changeBus = bus, widgetSnapshotHook = hook)
		seedProfile(db, onboardedDateIso = "2026-12-21", weeklyGoal = 3, weekStartDay = 1)
		listOf("2026-12-21", "2026-12-22", "2026-12-23").forEachIndexed { idx, day ->
			completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "s-$idx",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 10)),
					nowEpochMs = dateEpochMs(day, 10),
				),
			)
		}
		events.clear()
		snapshots.clear()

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
		val completeWorkout = CompleteWorkoutUseCase(executor, buildSnapshot, changeBus = bus)
		val reconcile = ReconcileWeeklyBonusUseCase(executor, buildSnapshot, changeBus = bus)
		seedProfile(
			db = db,
			onboardedDateIso = "2026-12-14",
			weeklyGoal = 2,
			weekStartDay = 1,
			pendingWeekStartDay = 7,
			updatedAtEpochMs = dateEpochMs("2026-12-23", 10),
		)
		completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "w52-1",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(
					WorkoutModality.YOGA,
					"2026-12-21",
					"2026-12-21",
					dateEpochMs("2026-12-21", 10),
				),
				nowEpochMs = dateEpochMs("2026-12-21", 10),
			),
		)
		completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "w52-2",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(
					WorkoutModality.YOGA,
					"2026-12-22",
					"2026-12-22",
					dateEpochMs("2026-12-22", 10),
				),
				nowEpochMs = dateEpochMs("2026-12-22", 10),
			),
		)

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
	fun unlockCosmeticValidatesBalanceDeductsStampsEquipsAndIsIdempotent() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val bus = DomainChangeBus()
		val events = mutableListOf<DomainChangeEvent>()
		val snapshots = mutableListOf<WidgetSnapshot>()
		bus.subscribe { events.add(it) }
		val catalog = sampleCatalog()
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = catalog)
		val unlock = UnlockCosmeticUseCase(executor, catalog, buildSnapshot, bus, WidgetSnapshotHook { snapshots.add(it) })
		seedProfile(db)
		val now = dateEpochMs("2026-12-22", 10)
		db.stampLedgerQueries.appendLedgerEntry("seed-20", 20L, StampLedgerReason.BASE_WORKOUT.name, "s0", null, now - 100L)

		val insufficient = unlock.execute(UnlockCosmeticRequest("head_bandana", SubscriptionTier.FREE, now))
		db.stampLedgerQueries.appendLedgerEntry("seed-20b", 20L, StampLedgerReason.BASE_WORKOUT.name, "s1", null, now - 50L)
		val unlocked = unlock.execute(
			UnlockCosmeticRequest("head_bandana", SubscriptionTier.FREE, now, equipImmediately = true),
		)
		val idempotent = unlock.execute(UnlockCosmeticRequest("head_bandana", SubscriptionTier.FREE, now + 10L))
		val tierBlocked = unlock.execute(UnlockCosmeticRequest("head_crown_pro", SubscriptionTier.FREE, now + 20L))

		assertEquals(
			UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.InsufficientStamps(required = 30, available = 20)),
			insufficient,
		)
		val unlockedResult = assertIs<UnlockCosmeticResult.Unlocked>(unlocked)
		assertEquals(30, unlockedResult.stampsSpent)
		assertEquals(10, unlockedResult.newBalance)
		assertEquals("head_bandana", unlockedResult.widgetSnapshot.equippedHeadAsset?.itemId)
		val ownedResult = assertIs<UnlockCosmeticResult.AlreadyOwned>(idempotent)
		assertEquals(10, ownedResult.balance)
		assertEquals(
			UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.RequiresSubscriptionTier(SubscriptionTier.PRO)),
			tierBlocked,
		)
		assertTrue(events.contains(DomainChangeEvent.CosmeticUnlocked("head_bandana", 10)))
		assertEquals(1, snapshots.size)
	}

	@Test
	fun reconcileProExpiryRevertsOnlyUnownedSlotsAndMarksBannerPending() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val bus = DomainChangeBus()
		val events = mutableListOf<DomainChangeEvent>()
		val snapshots = mutableListOf<WidgetSnapshot>()
		bus.subscribe { events.add(it) }
		val catalog = sampleCatalog()
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = catalog)
		val reconcileExpiry =
			ReconcileProExpiryUseCase(executor, catalog, buildSnapshot, bus, WidgetSnapshotHook { snapshots.add(it) })
		seedProfile(db)
		val t0 = dateEpochMs("2026-12-22", 10)
		db.cosmeticUnlocksQueries.insertUnlock("head_bandana", CosmeticCategory.HEAD.name, "STAMPS", t0, t0)
		db.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.EQUIPPED_HEAD_ID, "head_bandana", t0)
		db.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.EQUIPPED_SCENE_ID, "scene_onsen_pro", t0)
		db.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.EQUIPPED_WIDGET_FRAME_ID, "frame_gold_pro", t0)
		db.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.EQUIPPED_CARD_THEME_ID, "card_retro_pro", t0)

		val whilePro = reconcileExpiry.execute(ReconcileProExpiryRequest(SubscriptionTier.PRO, t0 + 1_000L))
		val afterExpiry = reconcileExpiry.execute(ReconcileProExpiryRequest(SubscriptionTier.FREE, t0 + 2_000L))

		assertTrue(whilePro.revertedSlotKeys.isEmpty())
		assertFalse(whilePro.bannerMarkedPending)
		assertEquals(
			listOf(
				UserPreferenceKeys.EQUIPPED_SCENE_ID,
				UserPreferenceKeys.EQUIPPED_WIDGET_FRAME_ID,
				UserPreferenceKeys.EQUIPPED_CARD_THEME_ID,
			),
			afterExpiry.revertedSlotKeys,
		)
		assertTrue(afterExpiry.bannerMarkedPending)
		assertEquals(1L, db.userProfileQueries.selectProfile().executeAsOne().pro_expired_banner_pending)
		assertEquals("head_bandana", afterExpiry.widgetSnapshot.equippedHeadAsset?.itemId)
		assertEquals("scene_default", afterExpiry.widgetSnapshot.equippedSceneAsset?.itemId)
		assertEquals("frame_default", afterExpiry.widgetSnapshot.equippedWidgetFrameAsset?.itemId)
		assertEquals(1, snapshots.size)
		assertTrue(events.contains(DomainChangeEvent.ProExpiryReconciled(afterExpiry.revertedSlotKeys)))
	}

	@Test
	fun buildWidgetSnapshotCoversPreOnboardingAndActiveGlowAndOfflineRestConfirmation() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val catalog = sampleCatalog()
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = catalog)
		val completeWorkout = CompleteWorkoutUseCase(executor, buildSnapshot)
		val monday = dateEpochMs("2026-12-21", 10)

		val preOnboarding = buildSnapshot.execute(BuildWidgetSnapshotRequest(SubscriptionTier.FREE, monday))
		seedProfile(db, onboardedDateIso = "2026-12-21", weeklyGoal = 3, weekStartDay = 1)
		listOf("2026-12-21", "2026-12-22", "2026-12-23").forEachIndexed { idx, day ->
			completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "s-$idx",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.WEIGHTLIFTING, day, day, dateEpochMs(day, 10)),
					nowEpochMs = dateEpochMs(day, 10),
				),
			)
		}
		val wednesdayGlow =
			buildSnapshot.execute(
				BuildWidgetSnapshotRequest(
					tier = SubscriptionTier.PRO,
					nowEpochMs = dateEpochMs("2026-12-23", 11),
				),
			)
		val thursdayIdle =
			buildSnapshot.execute(
				BuildWidgetSnapshotRequest(
					tier = SubscriptionTier.FREE,
					nowEpochMs = dateEpochMs("2026-12-24", 15),
				),
			)

		assertFalse(preOnboarding.isOnboarded)
		assertEquals("1", preOnboarding.stageId)
		assertEquals(MoodState.NORMAL, preOnboarding.moodState)
		assertEquals(0L, preOnboarding.day4TransitionEpochMs)
		assertTrue(wednesdayGlow.isOnboarded)
		assertEquals("Mochi", wednesdayGlow.mascotName)
		assertEquals("2", wednesdayGlow.stageId)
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

	@Test
	fun sevenDayGoalRequiresActiveRecoveryDayForRestedBonus() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = sampleCatalog())
		val completeWorkout = CompleteWorkoutUseCase(executor, buildSnapshot)
		val reconcile = ReconcileWeeklyBonusUseCase(executor, buildSnapshot)
		seedProfile(db, onboardedDateIso = "2026-12-21", weeklyGoal = 7, weekStartDay = 1)
		val startEpochDay = CalendarDateMath.parseIsoDateToEpochDay("2026-12-21")
		repeat(6) { idx ->
			val day = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + idx)
			completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "d7-$idx",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.WEIGHTLIFTING, day, day, dateEpochMs(day, 10)),
					nowEpochMs = dateEpochMs(day, 10),
				),
			)
		}

		val sunday = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + 6)
		val seventh =
			assertIs<CompleteWorkoutResult.Accepted>(
				completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "d7-steps",
						workoutInput = CompleteWorkoutInput.StepsMinimumDay(sunday, dateEpochMs(sunday, 14)),
						nowEpochMs = dateEpochMs(sunday, 14),
					),
				),
			)
		val followUpReconcile = reconcile.execute(ReconcileWeeklyBonusRequest(nowEpochMs = dateEpochMs(sunday, 16)))

		assertEquals(30, seventh.receipt.payoutBreakdown.restedBonusOutcome?.bonusStamps)
		assertEquals(100, seventh.receipt.newBalance)
		assertTrue(seventh.widgetSnapshot.restedBonusReady)
		assertTrue(followUpReconcile.awardedOutcomes.isEmpty())
	}

	@Test
	fun unlockCosmeticHandlesUnknownTierManagedAndTierAndStampsItems() {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val catalog = sampleCatalog()
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor, cosmeticCatalog = catalog)
		val unlock = UnlockCosmeticUseCase(executor, catalog, buildSnapshot)
		seedProfile(db)
		val now = dateEpochMs("2026-12-22", 10)
		db.stampLedgerQueries.appendLedgerEntry("seed-50", 50L, StampLedgerReason.BASE_WORKOUT.name, "s0", null, now - 10L)

		val unknown = unlock.execute(UnlockCosmeticRequest("missing", SubscriptionTier.PRO, now))
		val tierOnlyPro = unlock.execute(UnlockCosmeticRequest("head_crown_pro", SubscriptionTier.PRO, now))
		val tierAndStampsFree = unlock.execute(UnlockCosmeticRequest("card_retro_pro", SubscriptionTier.FREE, now))
		val tierAndStampsPro = unlock.execute(UnlockCosmeticRequest("card_retro_pro", SubscriptionTier.PRO, now))

		assertEquals(UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.ItemNotFound), unknown)
		assertEquals(UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.TierManagedItem), tierOnlyPro)
		assertEquals(
			UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.RequiresSubscriptionTier(SubscriptionTier.PRO)),
			tierAndStampsFree,
		)
		val purchased = assertIs<UnlockCosmeticResult.Unlocked>(tierAndStampsPro)
		assertEquals(20, purchased.stampsSpent)
		assertEquals(30, purchased.newBalance)
	}
}
