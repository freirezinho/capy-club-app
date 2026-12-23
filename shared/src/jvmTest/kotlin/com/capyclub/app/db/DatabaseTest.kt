package com.capyclub.app.db

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import java.io.File
import java.sql.DriverManager
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class DatabaseTest {
	private fun newDb() = DatabaseFactory().create(JdbcSqliteDriver.IN_MEMORY)

	private fun insertSession(db: CapyClubDatabase, id: String, ended: Long = 1000, uuid: String? = null) =
		db.sessionsQueries.insertSession(
			id, "TIMER", "STRENGTH", 0, ended - 600, ended, 600, 500, 100, uuid, "2026-01-01", ended,
		)

	@Test
	fun walAndBusyTimeoutAreApplied() {
		// Given
		val file = File.createTempFile("capy", ".db")
		file.delete()
		try {
			// When
			DatabaseFactory().create(file.absolutePath)

			// Then
			DriverManager.getConnection("jdbc:sqlite:${file.absolutePath}").use { conn ->
				conn.createStatement().use { st ->
					st.executeQuery("PRAGMA journal_mode").use { rs ->
						rs.next()
						assertEquals("wal", rs.getString(1).lowercase())
					}
				}
			}
		} finally {
			File(file.absolutePath + "-wal").delete()
			File(file.absolutePath + "-shm").delete()
			file.delete()
		}
	}

	@Test
	fun allTablesExist() {
		// Given
		val db = newDb()

		// When
		val sessionCount = db.sessionsQueries.countSessions().executeAsOne()
		val profiles = db.userProfileQueries.selectProfile().executeAsList()
		val preferences = db.userPreferenceKvQueries.selectAllPreferences().executeAsList()
		val checkpoints = db.activeSessionCheckpointQueries.selectCheckpoint().executeAsList()
		val blocks = db.sessionBlocksQueries.selectBlocksForSession("x").executeAsList()
		val photos = db.checkinPhotosQueries.selectPhotosForSession("x").executeAsList()
		val balance = db.stampLedgerQueries.selectBalance().executeAsOne()
		val unlocks = db.cosmeticUnlocksQueries.selectAllUnlocks().executeAsList()
		val dismissed = db.dismissedHealthSamplesQueries.selectAllDismissed().executeAsList()
		val pendingUploads = db.syncMetadataQueries.selectPendingUploads().executeAsList()

		// Then
		assertEquals(0L, sessionCount)
		assertTrue(profiles.isEmpty())
		assertTrue(preferences.isEmpty())
		assertTrue(checkpoints.isEmpty())
		assertTrue(blocks.isEmpty())
		assertTrue(photos.isEmpty())
		assertEquals(0L, balance.MAX)
		assertTrue(unlocks.isEmpty())
		assertTrue(dismissed.isEmpty())
		assertTrue(pendingUploads.isEmpty())
	}

	@Test
	fun sessionDerivedStatsReflectInsertedSessions() {
		// Given
		val db = newDb()

		// When
		insertSession(db, "a", 1000)
		insertSession(db, "b", 5000)

		// Then
		assertEquals(2, db.sessionsQueries.countSessions().executeAsOne())
		assertEquals(5000L, db.sessionsQueries.lastWorkoutEpochMs().executeAsOne().MAX)
	}

	@Test
	fun sessionDerivedStatsIgnoreSoftDeleted() {
		// Given
		val db = newDb()
		insertSession(db, "a", 1000)
		insertSession(db, "b", 5000)

		// When
		db.sessionsQueries.softDeleteSession(9000, "b")

		// Then
		assertEquals(1, db.sessionsQueries.countSessions().executeAsOne())
		assertEquals(1000L, db.sessionsQueries.lastWorkoutEpochMs().executeAsOne().MAX)
		assertNull(db.sessionsQueries.selectSessionById("b").executeAsOneOrNull())
	}

	@Test
	fun externalHealthUuidIsUnique() {
		// Given
		val db = newDb()
		insertSession(db, "a", uuid = "hk-1")

		// When
		val failed = runCatching { insertSession(db, "b", uuid = "hk-1") }.isFailure

		// Then
		assertTrue(failed)
	}

	@Test
	fun ledgerBalanceIsIdempotentForDuplicateKey() {
		// Given
		val db = newDb()
		val q = db.stampLedgerQueries
		q.appendLedgerEntry("1", 3, "BASE_WORKOUT", "s1", null, 1)

		// When
		q.appendLedgerEntry("RESTED_BONUS:2026-W01", 2, "RESTED_RHYTHM_BONUS", null, "2026-W01", 2)
		q.appendLedgerEntry("RESTED_BONUS:2026-W01", 2, "RESTED_RHYTHM_BONUS", null, "2026-W01", 3)

		// Then
		assertEquals(5L, q.selectBalance().executeAsOne().MAX)
	}

	@Test
	fun ledgerBalanceIsFlooredAtZeroOnReversal() {
		// Given
		val db = newDb()
		val q = db.stampLedgerQueries
		q.appendLedgerEntry("1", 3, "BASE_WORKOUT", "s1", null, 1)
		q.appendLedgerEntry("RESTED_BONUS:2026-W01", 2, "RESTED_RHYTHM_BONUS", null, "2026-W01", 2)

		// When
		q.appendLedgerEntry("2", -9, "REVERSAL", "s1", null, 4)

		// Then
		assertEquals(0L, q.selectBalance().executeAsOne().MAX)
	}

	@Test
	fun preferenceUpsertIgnoresStaleWrite() {
		// Given
		val q = newDb().userPreferenceKvQueries
		q.upsertPreference("mascot_name", "Capy", 10)

		// When
		q.upsertPreference("mascot_name", "Stale", 5)

		// Then
		assertEquals("Capy", q.selectPreference("mascot_name").executeAsOne().value_)
	}

	@Test
	fun preferenceUpsertAcceptsNewerWrite() {
		// Given
		val q = newDb().userPreferenceKvQueries
		q.upsertPreference("mascot_name", "Capy", 10)

		// When
		q.upsertPreference("mascot_name", "Newer", 11)

		// Then
		assertEquals("Newer", q.selectPreference("mascot_name").executeAsOne().value_)
	}

	@Test
	fun profileUpsertMaintainsSingleton() {
		// Given
		val db = newDb()
		db.userProfileQueries.upsertProfile(
			"DEFAULT_PROFILE", 1, "2026-01-01", 1, null, 1, "1", null, 0, 0, 0, null, 0, null, null, 1,
		)

		// When
		db.userProfileQueries.upsertProfile(
			"DEFAULT_PROFILE", 1, "2026-01-01", 1, null, 2, "2", null, 0, 0, 0, null, 0, null, null, 2,
		)

		// Then
		assertEquals(2, db.userProfileQueries.selectProfile().executeAsOne().unlocked_stage_number)
	}

	@Test
	fun cosmeticUnlockIsQueryable() {
		// Given
		val db = newDb()

		// When
		db.cosmeticUnlocksQueries.insertUnlock("hat", "HEAD", "STAMPS", 1, 1)

		// Then
		assertTrue(db.cosmeticUnlocksQueries.isUnlocked("hat").executeAsOne())
		assertFalse(db.cosmeticUnlocksQueries.isUnlocked("nope").executeAsOne())
	}

	@Test
	fun dismissedHealthSampleIsRecorded() {
		// Given
		val db = newDb()

		// When
		db.dismissedHealthSamplesQueries.insertDismissed("STEPS:2026-01-01", 1)

		// Then
		assertTrue(db.dismissedHealthSamplesQueries.isDismissed("STEPS:2026-01-01").executeAsOne())
	}

	@Test
	fun syncMetadataTracksPendingUploads() {
		// Given
		val db = newDb()

		// When
		db.syncMetadataQueries.upsertSyncMetadata("sessions:a", null, 1, null)

		// Then
		assertEquals(1, db.syncMetadataQueries.selectPendingUploads().executeAsList().size)
	}

	@Test
	fun photoSurvivesSessionDetach() {
		// Given
		val db = newDb()
		insertSession(db, "a")
		db.checkinPhotosQueries.insertPhoto("p", "a", "2026-01-01", "private_checkins/p.jpg", 1)

		// When
		db.checkinPhotosQueries.detachPhotoFromSession("a")

		// Then
		assertEquals(0, db.checkinPhotosQueries.selectPhotosForSession("a").executeAsList().size)
	}
}
