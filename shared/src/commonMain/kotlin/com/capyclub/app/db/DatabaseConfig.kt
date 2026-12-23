package com.capyclub.app.db

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver

enum class SqliteJournalMode(val pragmaValue: String) {
	WAL("WAL"),
}

object DatabaseConfig {
	const val DATABASE_NAME = "capyclub.db"
	val JOURNAL_MODE = SqliteJournalMode.WAL
	const val BUSY_TIMEOUT_MS = 5000

	/** Run only on the serial background database executor. */
	val pragmaStatements: List<String> = listOf(
		"PRAGMA journal_mode = ${JOURNAL_MODE.pragmaValue}",
		"PRAGMA busy_timeout = $BUSY_TIMEOUT_MS",
	)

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
