package com.saulabs.capyclub.db

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import java.io.File

actual class DatabaseFactory {
    actual fun create(path: String): CapyClubDatabase {
        val inMemory = path == JdbcSqliteDriver.IN_MEMORY
        val isNew = inMemory || !File(path).exists()
        val driver = JdbcSqliteDriver(if (inMemory) path else "jdbc:sqlite:$path")
        DatabaseConfig.apply(driver)
        if (isNew) {
            CapyClubDatabase.Schema.create(driver)
        }
        return CapyClubDatabase(driver)
    }
}
