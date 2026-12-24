package com.capyclub.app.usecase

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.capyclub.app.MuscleMemoryPayout
import com.capyclub.app.RejectionReason
import com.capyclub.app.SessionSource
import com.capyclub.app.StampLedgerReason
import com.capyclub.app.SyncTrainingSessionInput
import com.capyclub.app.ValidatedSession
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.DatabaseFactory
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.evolution.EvolutionConfig
import com.capyclub.app.evolution.EvolutionOutcome
import com.capyclub.app.model.CosmeticAssetRef
import com.capyclub.app.model.CosmeticAssetSource
import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.CosmeticItem
import com.capyclub.app.model.CosmeticUnlockRequirement
import com.capyclub.app.model.PathAffinity
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.TimeConstants
import com.capyclub.app.model.WidgetSnapshot
import com.capyclub.app.model.WorkoutModality
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

class WorkoutAndDeletionUseCasesTest {
	private fun dateEpochMs(dateIso: String, hourUtc: Int = 12): Long =
		CalendarDateMath.localEpochDayStartEpochMs(CalendarDateMath.parseIsoDateToEpochDay(dateIso), 0) +
			hourUtc * TimeConstants.MILLIS_PER_HOUR

	private data class Fixture(
		val db: CapyClubDatabase,
		val executor: SerialDatabaseExecutor,
		val bus: DomainChangeBus,
		val events: MutableList<DomainChangeEvent>,
		val snapshots: MutableList<WidgetSnapshot>,
		val catalog: CosmeticCatalog,
		val buildSnapshot: BuildWidgetSnapshotUseCase,
		val completeWorkout: CompleteWorkoutUseCase,
		val deleteSession: DeleteSessionUseCase,
		val unlockCosmetic: UnlockCosmeticUseCase,
	)

	private fun createFixture(
		onboardedDateIso: String = "2026-12-01",
		weeklyGoal: Int = 3,
		weekStartDay: Int = 1,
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
				week_start_day = weekStartDay.toLong(),
				pending_week_start_day = null,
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
				updated_at = onboardedAt,
			)
			database.userPreferenceKvQueries.upsertPreference(UserPreferenceKeys.MASCOT_NAME, "Boba", onboardedAt)
			database.userPreferenceKvQueries.upsertPreference(
				UserPreferenceKeys.WEEKLY_GOAL,
				weeklyGoal.toString(),
				onboardedAt,
			)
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
		val completeWorkout =
			CompleteWorkoutUseCase(
				executor = executor,
				widgetSnapshotBuilder = buildSnapshot,
				changeBus = bus,
				widgetSnapshotHook = hook,
			)
		val deleteSession =
			DeleteSessionUseCase(
				executor = executor,
				widgetSnapshotBuilder = buildSnapshot,
				changeBus = bus,
				widgetSnapshotHook = hook,
			)
		val unlockCosmetic =
			UnlockCosmeticUseCase(
				executor = executor,
				cosmeticCatalog = catalog,
				widgetSnapshotBuilder = buildSnapshot,
				changeBus = bus,
				widgetSnapshotHook = hook,
			)
		return Fixture(
			db = db,
			executor = executor,
			bus = bus,
			events = events,
			snapshots = snapshots,
			catalog = catalog,
			buildSnapshot = buildSnapshot,
			completeWorkout = completeWorkout,
			deleteSession = deleteSession,
			unlockCosmetic = unlockCosmetic,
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
	fun liveWorkoutUnderTwoMinutesIsRejectedWithoutSideEffects() {
		val fixture = createFixture()
		val now = dateEpochMs("2026-12-22", 10)
		val input =
			SyncTrainingSessionInput(
				modality = WorkoutModality.WEIGHTLIFTING,
				startedAtEpochMs = now - 90_000L,
				endedAtEpochMs = now,
				durationSeconds = 90L,
				activeSeconds = 90L,
				restSeconds = 0L,
				calendarDateIso = "2026-12-22",
			)

		val result =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "short-1",
					workoutInput = CompleteWorkoutInput.LiveWorkout(input),
					nowEpochMs = now,
				),
			)

		assertEquals(CompleteWorkoutResult.Rejected(RejectionReason.DURATION_UNDER_TWO_MINUTES), result)
		assertEquals(0L, fixture.db.sessionsQueries.countSessions().executeAsOne())
		assertTrue(fixture.events.isEmpty())
		assertTrue(fixture.snapshots.isEmpty())
	}

	@Test
	fun liveWorkoutPersistsSessionBlocksClearsCheckpointAndEmitsEvents() {
		val fixture = createFixture()
		val now = dateEpochMs("2026-12-22", 10)
		fixture.db.activeSessionCheckpointQueries.upsertCheckpoint(
			session_id = "chk-1",
			modality = WorkoutModality.WEIGHTLIFTING.name,
			current_phase = "ACTIVE",
			started_at_epoch_ms = now - 1_800_000L,
			phase_started_at_epoch_ms = now - 600_000L,
			target_rest_seconds = 60L,
			completed_blocks_json = "[]",
			updated_at = now - 1_000L,
		)
		val blocks =
			listOf(
				SessionBlockInput("b1", 0, "ACTIVE", 1_200L),
				SessionBlockInput("b2", 1, "REST", 600L),
			)

		val result =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "s-live-1",
					workoutInput =
					CompleteWorkoutInput.LiveWorkout(
						input =
						SyncTrainingSessionInput(
							modality = WorkoutModality.WEIGHTLIFTING,
							startedAtEpochMs = now - 1_800_000L,
							endedAtEpochMs = now,
							durationSeconds = 1_800L,
							activeSeconds = 1_200L,
							restSeconds = 600L,
							calendarDateIso = "2026-12-22",
						),
						blocks = blocks,
						checkpointSessionId = "chk-1",
					),
					nowEpochMs = now,
				),
			)

		val accepted = assertIs<CompleteWorkoutResult.Accepted>(result)
		assertTrue(accepted.endLiveSession)
		assertEquals(10, accepted.receipt.newBalance)
		assertEquals(1, accepted.receipt.totalWorkouts)
		assertNull(accepted.receipt.stageUnlocked)
		assertEquals(2, fixture.db.sessionBlocksQueries.selectBlocksForSession("s-live-1").executeAsList().size)
		assertNull(fixture.db.activeSessionCheckpointQueries.selectCheckpoint().executeAsOneOrNull())
		assertEquals(1, fixture.snapshots.size)
		assertTrue(fixture.events.any { it == DomainChangeEvent.WorkoutCompleted("s-live-1", null, 10) })
	}

	@Test
	fun thirdWorkoutOnSameDayHitsDailyCapButUnlocksStage2() {
		val fixture = createFixture()
		val day = "2026-12-22"

		val r1 =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "s1",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 8)),
					nowEpochMs = dateEpochMs(day, 8),
				),
			)
		val r2 =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "s2",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 12)),
					nowEpochMs = dateEpochMs(day, 12),
				),
			)
		val r3 =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "s3",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 18)),
					nowEpochMs = dateEpochMs(day, 18),
				),
			)

		assertEquals(10, assertIs<CompleteWorkoutResult.Accepted>(r1).receipt.newBalance)
		assertEquals(20, assertIs<CompleteWorkoutResult.Accepted>(r2).receipt.newBalance)
		val third = assertIs<CompleteWorkoutResult.Accepted>(r3)
		assertTrue(third.receipt.payoutBreakdown.dailyCapReached)
		assertEquals(0, third.receipt.payoutBreakdown.baseStamps)
		assertEquals(20, third.receipt.newBalance)
		assertEquals("2", third.receipt.stageUnlocked)
		assertIs<EvolutionOutcome.LinearEvolution>(third.evolutionOutcome)
		val profile = fixture.db.userProfileQueries.selectProfile().executeAsOne()
		assertEquals(2L, profile.unlocked_stage_number)
		assertEquals("2", profile.unlocked_node_id)
	}

	@Test
	fun twelfthWorkoutUnlocksStage3BranchAndSetsCourtesyWindow() {
		val fixture = createFixture(onboardedDateIso = "2026-11-01")
		val startEpochDay = CalendarDateMath.parseIsoDateToEpochDay("2026-12-01")
		var lastResult: CompleteWorkoutResult? = null

		repeat(12) { idx ->
			val dateIso = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + idx)
			val ts = dateEpochMs(dateIso, 10)
			lastResult =
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "w-$idx",
						workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.WEIGHTLIFTING, dateIso, dateIso, ts),
						nowEpochMs = ts,
					),
				)
		}

		val twelfth = assertIs<CompleteWorkoutResult.Accepted>(lastResult)
		assertIs<EvolutionOutcome.BranchEvolution>(twelfth.evolutionOutcome)
		assertEquals("3A", twelfth.receipt.stageUnlocked)
		val profile = fixture.db.userProfileQueries.selectProfile().executeAsOne()
		assertEquals(3L, profile.unlocked_stage_number)
		assertEquals("3A", profile.unlocked_node_id)
		assertEquals(PathAffinity.STRENGTH.name, profile.active_path)
		assertEquals(
			dateEpochMs("2026-12-12", 10) + EvolutionConfig.COURTESY_SWITCH_WINDOW_MS,
			profile.courtesy_switch_expires_epoch_ms,
		)
	}

	@Test
	fun deferredStage3KeepsStage2AndSuppressesReInference() {
		val fixture = createFixture(onboardedDateIso = "2026-11-01")
		val startEpochDay = CalendarDateMath.parseIsoDateToEpochDay("2026-12-01")
		repeat(11) { idx ->
			val dateIso = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + idx)
			val ts = dateEpochMs(dateIso, 10)
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "w-$idx",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, dateIso, dateIso, ts),
					nowEpochMs = ts,
				),
			)
		}

		val d12 = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + 11)
		val twelfth =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "w-11",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, d12, d12, dateEpochMs(d12, 10)),
					nowEpochMs = dateEpochMs(d12, 10),
					deferStage3Banner = true,
				),
			)
		val d13 = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + 12)
		val thirteenth =
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "w-12",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, d13, d13, dateEpochMs(d13, 10)),
					nowEpochMs = dateEpochMs(d13, 10),
				),
			)

		val twelfthAccepted = assertIs<CompleteWorkoutResult.Accepted>(twelfth)
		val thirteenthAccepted = assertIs<CompleteWorkoutResult.Accepted>(thirteenth)
		assertNull(twelfthAccepted.receipt.stageUnlocked)
		assertEquals(EvolutionOutcome.DeferredBranchPending, thirteenthAccepted.evolutionOutcome)
		val profile = fixture.db.userProfileQueries.selectProfile().executeAsOne()
		assertEquals(2L, profile.unlocked_stage_number)
		assertEquals(1L, profile.stage3_banner_deferred)
	}

	@Test
	fun muscleMemoryTriggersAfterFourteenDayPauseAndRestoresOnDeletion() {
		val fixture = createFixture(onboardedDateIso = "2026-11-01")
		fixture.completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "initial",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(
					WorkoutModality.YOGA,
					"2026-12-01",
					"2026-12-01",
					dateEpochMs("2026-12-01", 10),
				),
				nowEpochMs = dateEpochMs("2026-12-01", 10),
			),
		)

		val trigger =
			assertIs<CompleteWorkoutResult.Accepted>(
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "return-1",
						workoutInput = CompleteWorkoutInput.RetroactiveLog(
							WorkoutModality.YOGA,
							"2026-12-16",
							"2026-12-16",
							dateEpochMs("2026-12-16", 10),
						),
						nowEpochMs = dateEpochMs("2026-12-16", 10),
					),
				),
			)
		val bonus =
			assertIs<CompleteWorkoutResult.Accepted>(
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "return-2",
						workoutInput = CompleteWorkoutInput.RetroactiveLog(
							WorkoutModality.YOGA,
							"2026-12-17",
							"2026-12-17",
							dateEpochMs("2026-12-17", 10),
						),
						nowEpochMs = dateEpochMs("2026-12-17", 10),
					),
				),
			)
		fixture.deleteSession.execute(DeleteSessionRequest("return-2", dateEpochMs("2026-12-17", 11)))
		val afterBonusDelete = fixture.db.userProfileQueries.selectProfile().executeAsOne().return_bonus_remaining
		fixture.deleteSession.execute(DeleteSessionRequest("return-1", dateEpochMs("2026-12-17", 12)))
		val afterTriggerDelete = fixture.db.userProfileQueries.selectProfile().executeAsOne().return_bonus_remaining

		assertIs<MuscleMemoryPayout.Triggered>(trigger.receipt.payoutBreakdown.muscleMemoryPayout)
		assertEquals(2, trigger.receipt.payoutBreakdown.updatedReturnBonusRemaining)
		assertIs<MuscleMemoryPayout.Bonus>(bonus.receipt.payoutBreakdown.muscleMemoryPayout)
		assertEquals(1, bonus.receipt.payoutBreakdown.updatedReturnBonusRemaining)
		assertEquals(2L, afterBonusDelete)
		assertEquals(0L, afterTriggerDelete)
	}

	@Test
	fun deleteSessionEnforcesAllSafeDeletionInvariants() {
		val fixture = createFixture(onboardedDateIso = "2026-12-01", weeklyGoal = 3)
		val d1 = "2026-12-21"
		val d3 = "2026-12-23"
		val d4 = "2026-12-24"
		fixture.completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "s1",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.WEIGHTLIFTING, d1, d1, dateEpochMs(d1, 10)),
				nowEpochMs = dateEpochMs(d1, 10),
			),
		)
		fixture.completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "s2",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.WEIGHTLIFTING, d3, d3, dateEpochMs(d3, 10)),
				nowEpochMs = dateEpochMs(d3, 10),
			),
		)
		val externalSession =
			ValidatedSession(
				source = SessionSource.HEALTH_SYNC,
				modality = WorkoutModality.RUNNING,
				isMinimumDay = false,
				startedAtEpochMs = dateEpochMs(d4, 9),
				endedAtEpochMs = dateEpochMs(d4, 10),
				durationSeconds = 3_600L,
				activeSeconds = 3_600L,
				restSeconds = 0L,
				calendarDateIso = d4,
				externalHealthUuid = "hk-uuid-42",
			)
		val third =
			assertIs<CompleteWorkoutResult.Accepted>(
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "s3",
						workoutInput = CompleteWorkoutInput.ExternalHealthSync(externalSession),
						nowEpochMs = dateEpochMs(d4, 10),
					),
				),
			)
		fixture.db.checkinPhotosQueries.insertPhoto("p-keep", "s2", d3, "private_checkins/p-keep.jpg", dateEpochMs(d3, 10))
		fixture.db.checkinPhotosQueries.insertPhoto("p-del", "s3", d4, "private_checkins/p-del.jpg", dateEpochMs(d4, 10))
		fixture.unlockCosmetic.execute(
			UnlockCosmeticRequest("hat_beanie", SubscriptionTier.FREE, dateEpochMs(d4, 11)),
		)

		val deleteS3 =
			assertIs<DeleteSessionResult.Deleted>(
				fixture.deleteSession.execute(
					DeleteSessionRequest("s3", dateEpochMs(d4, 12), photoPolicy = PhotoDeletionPolicy.DELETE),
				),
			)
		val deleteS2 =
			assertIs<DeleteSessionResult.Deleted>(
				fixture.deleteSession.execute(
					DeleteSessionRequest("s2", dateEpochMs(d4, 13), photoPolicy = PhotoDeletionPolicy.KEEP_ON_DATE),
				),
			)

		assertEquals(100, third.receipt.newBalance)
		assertEquals("2", third.receipt.stageUnlocked)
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
		fixture.completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "only-1",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.CYCLING, day, day, dateEpochMs(day, 10)),
				nowEpochMs = dateEpochMs(day, 10),
			),
		)
		fixture.unlockCosmetic.execute(
			UnlockCosmeticRequest("hat_beanie", SubscriptionTier.FREE, dateEpochMs(day, 11)),
		)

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

	@Test
	fun thirtySixthWorkoutTriggersArtGuardOnce() {
		val fixture = createFixture(onboardedDateIso = "2026-09-01")
		val startEpochDay = CalendarDateMath.parseIsoDateToEpochDay("2026-10-01")
		repeat(35) { idx ->
			val day = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + idx)
			val ts = dateEpochMs(day, 10)
			fixture.completeWorkout.execute(
				CompleteWorkoutRequest(
					sessionId = "ag-$idx",
					workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.WEIGHTLIFTING, day, day, ts),
					nowEpochMs = ts,
				),
			)
		}

		val day36 = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + 35)
		val at36 =
			assertIs<CompleteWorkoutResult.Accepted>(
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "ag-35",
						workoutInput = CompleteWorkoutInput.RetroactiveLog(
							WorkoutModality.WEIGHTLIFTING,
							day36,
							day36,
							dateEpochMs(day36, 10),
						),
						nowEpochMs = dateEpochMs(day36, 10),
					),
				),
			)
		val day37 = CalendarDateMath.formatEpochDayToIsoDate(startEpochDay + 36)
		val at37 =
			assertIs<CompleteWorkoutResult.Accepted>(
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "ag-36",
						workoutInput = CompleteWorkoutInput.RetroactiveLog(
							WorkoutModality.WEIGHTLIFTING,
							day37,
							day37,
							dateEpochMs(day37, 10),
						),
						nowEpochMs = dateEpochMs(day37, 10),
					),
				),
			)

		assertIs<EvolutionOutcome.ArtGuardTriggered>(at36.evolutionOutcome)
		assertEquals(EvolutionConfig.ART_GUARD_36_PLUS_STAGE, at36.receipt.stageUnlocked)
		assertEquals(1L, fixture.db.userProfileQueries.selectProfile().executeAsOne().guard_36_plus_shown)
		assertEquals(EvolutionOutcome.NoChange, at37.evolutionOutcome)
		assertNull(at37.receipt.stageUnlocked)
	}

	@Test
	fun deletingCappedDaySessionFreesDailyCapSlotForNextWorkout() {
		val fixture = createFixture()
		val day = "2026-12-22"
		fixture.completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "cap-1",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 8)),
				nowEpochMs = dateEpochMs(day, 8),
			),
		)
		fixture.completeWorkout.execute(
			CompleteWorkoutRequest(
				sessionId = "cap-2",
				workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 10)),
				nowEpochMs = dateEpochMs(day, 10),
			),
		)

		fixture.deleteSession.execute(DeleteSessionRequest("cap-2", dateEpochMs(day, 11)))
		val relogged =
			assertIs<CompleteWorkoutResult.Accepted>(
				fixture.completeWorkout.execute(
					CompleteWorkoutRequest(
						sessionId = "cap-3",
						workoutInput = CompleteWorkoutInput.RetroactiveLog(WorkoutModality.RUNNING, day, day, dateEpochMs(day, 12)),
						nowEpochMs = dateEpochMs(day, 12),
					),
				),
			)

		assertFalse(relogged.receipt.payoutBreakdown.dailyCapReached)
		assertEquals(10, relogged.receipt.payoutBreakdown.baseStamps)
		assertEquals(20, relogged.receipt.newBalance)
	}
}
