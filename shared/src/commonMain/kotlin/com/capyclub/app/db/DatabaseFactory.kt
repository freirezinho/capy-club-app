package com.capyclub.app.db

import kotlin.native.ObjCName

/** Platform factory that opens and configures a [CapyClubDatabase] instance. */
@ObjCName(name = "CPYDatabaseFactory", swiftName = "CPYDatabaseFactory", exact = true)
expect class DatabaseFactory {
	/** [path] is the absolute database file path (iOS: file name only, stored in Application Support). */
	fun create(path: String = DatabaseConfig.DATABASE_NAME): CapyClubDatabase
}
