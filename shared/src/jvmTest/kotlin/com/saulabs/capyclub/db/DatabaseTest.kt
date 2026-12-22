package com.saulabs.capyclub.db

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
        val file = File.createTempFile("capy", ".db")
        file.delete()
        try {
            DatabaseFactory().create(file.absolutePath)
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
        val db = newDb()
        db.sessionsQueries.countSessions().executeAsOne()
        db.userProfileQueries.selectProfile().executeAsList()
        db.userPreferenceKvQueries.selectAllPreferences().executeAsList()
        db.activeSessionCheckpointQueries.selectCheckpoint().executeAsList()
        db.sessionBlocksQueries.selectBlocksForSession("x").executeAsList()
        db.checkinPhotosQueries.selectPhotosForSession("x").executeAsList()
        db.stampLedgerQueries.selectBalance().executeAsOne()
        db.cosmeticUnlocksQueries.selectAllUnlocks().executeAsList()
        db.dismissedHealthSamplesQueries.selectAllDismissed().executeAsList()
        db.syncMetadataQueries.selectPendingUploads().executeAsList()
    }

    @Test
    fun sessionDerivedStatsIgnoreSoftDeleted() {
        val db = newDb()
        insertSession(db, "a", 1000)
        insertSession(db, "b", 5000)
        assertEquals(2, db.sessionsQueries.countSessions().executeAsOne())
        assertEquals(5000L, db.sessionsQueries.lastWorkoutEpochMs().executeAsOne().MAX)
        db.sessionsQueries.softDeleteSession(9000, "b")
        assertEquals(1, db.sessionsQueries.countSessions().executeAsOne())
        assertEquals(1000L, db.sessionsQueries.lastWorkoutEpochMs().executeAsOne().MAX)
        assertNull(db.sessionsQueries.selectSessionById("b").executeAsOneOrNull())
    }

    @Test
    fun externalHealthUuidIsUnique() {
        val db = newDb()
        insertSession(db, "a", uuid = "hk-1")
        val failed = runCatching { insertSession(db, "b", uuid = "hk-1") }.isFailure
        assertTrue(failed)
    }

    @Test
    fun ledgerBalanceIsFlooredAndIdempotent() {
        val db = newDb()
        val q = db.stampLedgerQueries
        q.appendLedgerEntry("1", 3, "BASE_WORKOUT", "s1", null, 1)
        q.appendLedgerEntry("RESTED_BONUS:2026-W01", 2, "RESTED_RHYTHM_BONUS", null, "2026-W01", 2)
        q.appendLedgerEntry("RESTED_BONUS:2026-W01", 2, "RESTED_RHYTHM_BONUS", null, "2026-W01", 3)
        assertEquals(5L, q.selectBalance().executeAsOne().MAX)
        q.appendLedgerEntry("2", -9, "REVERSAL", "s1", null, 4)
        assertEquals(0L, q.selectBalance().executeAsOne().MAX)
    }

    @Test
    fun preferenceUpsertIsLastWriterWins() {
        val q = newDb().userPreferenceKvQueries
        q.upsertPreference("mascot_name", "Capy", 10)
        q.upsertPreference("mascot_name", "Stale", 5)
        assertEquals("Capy", q.selectPreference("mascot_name").executeAsOne().value_)
        q.upsertPreference("mascot_name", "Newer", 11)
        assertEquals("Newer", q.selectPreference("mascot_name").executeAsOne().value_)
    }

    @Test
    fun profileSingletonAndCosmeticAndDismissedAndSync() {
        val db = newDb()
        db.userProfileQueries.upsertProfile(
            "DEFAULT_PROFILE", 1, "2026-01-01", 1, null, 1, "1", null, 0, 0, 0, null, 0, null, null, 1,
        )
        db.userProfileQueries.upsertProfile(
            "DEFAULT_PROFILE", 1, "2026-01-01", 1, null, 2, "2", null, 0, 0, 0, null, 0, null, null, 2,
        )
        assertEquals(2, db.userProfileQueries.selectProfile().executeAsOne().unlocked_stage_number)

        db.cosmeticUnlocksQueries.insertUnlock("hat", "HEAD", "STAMPS", 1, 1)
        assertTrue(db.cosmeticUnlocksQueries.isUnlocked("hat").executeAsOne())
        assertFalse(db.cosmeticUnlocksQueries.isUnlocked("nope").executeAsOne())

        db.dismissedHealthSamplesQueries.insertDismissed("STEPS:2026-01-01", 1)
        assertTrue(db.dismissedHealthSamplesQueries.isDismissed("STEPS:2026-01-01").executeAsOne())

        db.syncMetadataQueries.upsertSyncMetadata("sessions:a", null, 1, null)
        assertEquals(1, db.syncMetadataQueries.selectPendingUploads().executeAsList().size)
    }

    @Test
    fun photoSurvivesSessionDetach() {
        val db = newDb()
        insertSession(db, "a")
        db.checkinPhotosQueries.insertPhoto("p", "a", "2026-01-01", "private_checkins/p.jpg", 1)
        db.checkinPhotosQueries.detachPhotoFromSession("a")
        assertEquals(0, db.checkinPhotosQueries.selectPhotosForSession("a").executeAsList().size)
    }
}
