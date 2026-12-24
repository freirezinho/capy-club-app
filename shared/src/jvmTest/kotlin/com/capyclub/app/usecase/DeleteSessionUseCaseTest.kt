package com.capyclub.app.usecase

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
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
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertTrue

class DeleteSessionUseCaseTest {
	private fun dateEpochMs(dateIso: String, hourUtc: Int = 12): Long =
		CalendarDateMath.localEpochDayStartEpochMs(CalendarDateMath.parseIsoDateToEpochDay(dateIso), 0) +
			hourUtc * TimeConstants.MILLIS_PER_HOUR

	private data class Fixture(
		val db: CapyClubDatabase,
		val executor: SerialDatabaseExecutor,
		val events: MutableList<DomainChangeEvent>,
		val snapshots: MutableList<WidgetSnapshot>,
		val deleteSession: DeleteSessionUseCase,
		val unlockCosmetic: UnlockCosmeticUseCase,
	)

	private fun createFixture(
		onboardedDateIso: String = "2026-12-01",
		unlockedStageNumber: Long = 1L,
		unlockedNodeId: String = "1",
	): Fixture {
		val db = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)
		val executor = SerialDatabaseExecutor(db)
		val bus = DomainChangeBus()
		val events = mutableListOf<DomainChangeEvent>()
		val snapshots = mutableListOf<WidgetSnapshot>()
		bus.subscribe { events.add(it) }
		val hook = WidgetSnapshotHook { snapshots.add(it) }
		val onboardedAt = dateEpochMs(onboardedDateIso, 8)
		executor.transaction { database ->
			database.userProfileQueries.upsertProfile(
				id = DEFAULT_PROFILE_ID,
				onboarded_at_epoch_ms = onboardedAt,
				onboarded_date_iso = onboardedDateIso,
				week_start_day = 1L,
				pending_week_start_day = null,
				unlocked_stage_number = unlockedStageNumber,
				unlocked_node_id = unlockedNodeId,
				active_path = null,
				stage3_banner_deferred = 0L,
				guard_36_plus_shown = 0L,
				return_bonus_remaining = 0L,
				pro_card_dismissed_at_epoch_ms = null,
				pro_expired_banner_pending = 0L,
				last_path_switch_epoch_ms = null,
				courtesy_switch_expires_epoch_ms = null,
				updated_at = onboardedAt,
			)
			database.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.MASCOT_NAME, "Boba", onboardedAt)
			database.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.WEEKLY_GOAL, "3", onboardedAt)
		}
		val catalog =
			InMemoryCosmeticCatalog(
				listOf(
					CosmeticItem(
						id = "hat_default",
						category = CosmeticCategory.HEAD,
						unlockRequirement = CosmeticUnlockRequirement.Default,
						assetRef = CosmeticAssetRef("hat_default", CosmeticAssetSource.Bundled("hat_default")),
						isDefault = true,
					),
					CosmeticItem(
						id = "hat_beanie",
						category = CosmeticCategory.HEAD,
						unlockRequirement = CosmeticUnlockRequirement.Stamps(10),
						assetRef = CosmeticAssetRef("hat_beanie", CosmeticAssetSource.Bundled("hat_beanie")),
					),
				),
			)
		val buildSnapshot = BuildWidgetSnapshotUseCase(executor = executor, cosmeticCatalog = catalog)
		return Fixture(
			db = db,
			executor = executor,
			events = events,
			snapshots = snapshots,
			deleteSession =
			DeleteSessionUseCase(
				executor = executor,
				widgetSnapshotBuilder = buildSnapshot,
				changeBus = bus,
				widgetSnapshotHook = hook,
			),
			unlockCosmetic = UnlockCosmeticUseCase(executor, catalog, buildSnapshot, bus, hook),
		)
	}

	private fun seedSession(
		db: CapyClubDatabase,
		sessionId: String,
		dateIso: String,
		delta: Long = 10L,
		source: SessionSource = SessionSource.RETROACTIVE_LOG,
		externalHealthUuid: String? = null,
	) {
		val ts = dateEpochMs(dateIso, 10)
		db.sessionsQueries.insertSession(
			id = sessionId,
			source = source.name,
			modality = WorkoutModality.RUNNING.name,
			is_minimum_day = 0L,
			started_at_epoch_ms = ts - 3_600_000L,
			ended_at_epoch_ms = ts,
			duration_seconds = 3_600L,
			active_seconds = 3_600L,
			rest_seconds = 0L,
			external_health_uuid = externalHealthUuid,
			calendar_date_iso = dateIso,
			updated_at = ts,
		)
		db.stampLedgerQueries.appendLedgerEntry(
			id = "base-$sessionId",
			delta = delta,
			reason = StampLedgerReason.BASE_WORKOUT.name,
			reference_session_id = sessionId,
			week_key_iso = "2026-W52",
			created_at_epoch_ms = ts,
		)
	}

	@Test
	fun serialExecutorRollsBackAtomicTransactionOnError() {
		val fixture = createFixture()

		val outcome =
			runCatching {
				fixture.executor.transaction { db ->
					db.stampLedgerQueries.appendLedgerEntry("tx-1", 10L, StampLedgerReason.BASE_WORKOUT.name, "s1", null, 1L)
					error("simulated failure")
				}
			}

		assertTrue(outcome.isFailure)
		assertEquals(0L, fixture.executor.read { it.stampLedgerQueries.selectBalance().executeAsOne().MAX })
	}

	@Test
	fun serialExecutorSerializesConcurrentTransactionsSafely() {
		val fixture = createFixture()
		val workers = 8
		val pool = Executors.newFixedThreadPool(workers)
		val startGate = CountDownLatch(1)
		val doneGate = CountDownLatch(workers)

		repeat(workers) { idx ->
			pool.submit {
				startGate.await()
				fixture.executor.transaction { db ->
					db.stampLedgerQueries.appendLedgerEntry(
						id = "conc-$idx",
						delta = 10L,
						reason = StampLedgerReason.BASE_WORKOUT.name,
						reference_session_id = "s-$idx",
						week_key_iso = "2026-W52",
						created_at_epoch_ms = idx.toLong(),
					)
				}
				doneGate.countDown()
			}
		}
		startGate.countDown()
		val completed = doneGate.await(10, TimeUnit.SECONDS)
		pool.shutdownNow()

		assertTrue(completed)
		assertEquals(80L, fixture.executor.read { it.stampLedgerQueries.selectBalance().executeAsOne().MAX })
	}

	@Test
	fun deleteSessionEnforcesAllSafeDeletionInvariants() {
		val fixture = createFixture(unlockedStageNumber = 2L, unlockedNodeId = "2")
		seedSession(fixture.db, "s1", "2026-12-21")
		seedSession(fixture.db, "s2", "2026-12-23")
		seedSession(
			fixture.db,
			"s3",
			"2026-12-24",
			source = SessionSource.HEALTH_SYNC,
			externalHealthUuid = "hk-uuid-42",
		)
		fixture.db.stampLedgerQueries.appendLedgerEntry(
			id = "bonus-w52",
			delta = 70L,
			reason = StampLedgerReason.RESTED_RHYTHM_BONUS.name,
			reference_session_id = "s3",
			week_key_iso = "2026-W52",
			created_at_epoch_ms = dateEpochMs("2026-12-24", 10),
		)
		fixture.db.checkinPhotosQueries.insertPhoto(
			"p-keep",
			"s2",
			"2026-12-23",
			"private_checkins/p-keep.jpg",
			dateEpochMs("2026-12-23", 10),
		)
		fixture.db.checkinPhotosQueries.insertPhoto(
			"p-del",
			"s3",
			"2026-12-24",
			"private_checkins/p-del.jpg",
			dateEpochMs("2026-12-24", 10),
		)
		fixture.unlockCosmetic.execute(
			UnlockCosmeticRequest("hat_beanie", SubscriptionTier.FREE, dateEpochMs("2026-12-24", 11)),
		)

		val deleteS3 =
			assertIs<DeleteSessionResult.Deleted>(
				fixture.deleteSession.execute(
					DeleteSessionRequest("s3", dateEpochMs("2026-12-24", 12), photoPolicy = PhotoDeletionPolicy.DELETE),
				),
			)
		val deleteS2 =
			assertIs<DeleteSessionResult.Deleted>(
				fixture.deleteSession.execute(
					DeleteSessionRequest("s2", dateEpochMs("2026-12-24", 13), photoPolicy = PhotoDeletionPolicy.KEEP_ON_DATE),
				),
			)

		assertEquals(-10, deleteS3.reversalDelta)
		assertEquals(80, deleteS3.newBalance)
		assertEquals(listOf("private_checkins/p-del.jpg"), deleteS3.deletedPhotoRelPaths)
		assertTrue(fixture.db.dismissedHealthSamplesQueries.isDismissed("hk-uuid-42").executeAsOne())
		assertTrue(fixture.db.cosmeticUnlocksQueries.isUnlocked("hat_beanie").executeAsOne())
		assertEquals(2L, fixture.db.userProfileQueries.selectProfile().executeAsOne().unlocked_stage_number)
		assertEquals("2", fixture.db.userProfileQueries.selectProfile().executeAsOne().unlocked_node_id)
		assertEquals(70, deleteS2.newBalance)
		assertTrue(deleteS2.deletedPhotoRelPaths.isEmpty())
		assertTrue(fixture.db.checkinPhotosQueries.selectPhotosForSession("s2").executeAsList().isEmpty())
	}

	@Test
	fun deleteSessionClampsReversalAtInsertTimeAndNeverCreatesNegativeBalance() {
		val fixture = createFixture()
		val day = "2026-12-22"
		seedSession(fixture.db, "only-1", day)
		fixture.unlockCosmetic.execute(UnlockCosmeticRequest("hat_beanie", SubscriptionTier.FREE, dateEpochMs(day, 11)))

		val deleted =
			assertIs<DeleteSessionResult.Deleted>(
				fixture.deleteSession.execute(DeleteSessionRequest("only-1", dateEpochMs(day, 12))),
			)

		assertEquals(0, deleted.reversalDelta)
		assertEquals(0, deleted.newBalance)
		assertTrue(fixture.db.cosmeticUnlocksQueries.isUnlocked("hat_beanie").executeAsOne())
	}

	@Test
	fun deletingUnknownSessionReturnsNotFoundWithoutEvents() {
		val fixture = createFixture()

		val result = fixture.deleteSession.execute(DeleteSessionRequest("missing-id", dateEpochMs("2026-12-22", 10)))

		assertEquals(DeleteSessionResult.NotFound("missing-id"), result)
		assertTrue(fixture.events.isEmpty())
	}
}
