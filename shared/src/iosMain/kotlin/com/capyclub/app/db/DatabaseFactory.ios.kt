package com.capyclub.app.db

import app.cash.sqldelight.driver.native.NativeSqliteDriver

actual class DatabaseFactory {
    actual fun create(path: String): CapyClubDatabase {
        val driver = NativeSqliteDriver(CapyClubDatabase.Schema, path)
        DatabaseConfig.apply(driver)
        return CapyClubDatabase(driver)
    }
}
