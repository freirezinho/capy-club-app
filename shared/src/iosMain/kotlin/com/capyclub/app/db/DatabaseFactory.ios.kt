package com.capyclub.app.db

import app.cash.sqldelight.driver.native.NativeSqliteDriver
import kotlin.native.ObjCName

@ObjCName(name = "CPYDatabaseFactory", swiftName = "CPYDatabaseFactory", exact = true)
actual class DatabaseFactory {
	actual fun create(path: String): CapyClubDatabase {
		val driver = NativeSqliteDriver(CapyClubDatabase.Schema, path)
		DatabaseConfig.apply(driver)
		return CapyClubDatabase(driver)
	}
}
