package com.saulabs.capyclub.db

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver

/** SQLite connection settings mandated by TDD §2.2. */
object DatabaseConfig {
    const val DATABASE_NAME = "capyclub.db"
    const val JOURNAL_MODE = "WAL"
    const val BUSY_TIMEOUT_MS = 5000

    /** Pragmas applied to every connection. Run only on the serial background database executor. */
    val pragmaStatements: List<String> = listOf(
        "PRAGMA journal_mode = $JOURNAL_MODE",
        "PRAGMA busy_timeout = $BUSY_TIMEOUT_MS",
    )

    /** Applies WAL + busy_timeout. PRAGMAs may return a row, so they are run as queries. */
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
