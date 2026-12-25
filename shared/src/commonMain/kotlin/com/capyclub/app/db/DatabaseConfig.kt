package com.capyclub.app.db

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import kotlin.native.ObjCName

/**
 * SQLite journaling mode applied during database initialization.
 *
 * @property pragmaValue Value passed to `PRAGMA journal_mode`.
 */
@ObjCName(name = "CPYSqliteJournalMode", swiftName = "CPYSqliteJournalMode", exact = true)
enum class SqliteJournalMode(val pragmaValue: String) {
	/** Write-Ahead Logging mode for concurrent reads alongside a serial writer. */
	WAL("WAL"),
}

/**
 * Shared SQLite configuration and startup pragma statements.
 */
@ObjCName(name = "CPYDatabaseConfig", swiftName = "CPYDatabaseConfig", exact = true)
object DatabaseConfig {
	/** Default SQLite database file name. */
	const val DATABASE_NAME = "capyclub.db"

	/** Journal mode enforced on every opened connection. */
	val JOURNAL_MODE = SqliteJournalMode.WAL

	/** Wait duration in milliseconds before SQLite reports `SQLITE_BUSY`. */
	const val BUSY_TIMEOUT_MS = 5000

	/** Pragma statements to run only on the serial background database executor. */
	val pragmaStatements: List<String> = listOf(
		"PRAGMA journal_mode = ${JOURNAL_MODE.pragmaValue}",
		"PRAGMA busy_timeout = $BUSY_TIMEOUT_MS",
	)

	/** Executes [pragmaStatements] on [driver] during database initialization. */
	fun apply(driver: SqlDriver) {
		pragmaStatements.forEach { pragma ->
			driver.executeQuery(
				identifier = null,
				sql = pragma,
				mapper = { cursor ->
					cursor.next()
					QueryResult.Unit
				},
				parameters = 0,
			)
		}
	}
}
