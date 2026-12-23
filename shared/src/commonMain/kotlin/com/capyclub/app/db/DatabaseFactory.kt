package com.capyclub.app.db

expect class DatabaseFactory {
	/** [path] is the absolute database file path (iOS: file name only, stored in Application Support). */
	fun create(path: String = DatabaseConfig.DATABASE_NAME): CapyClubDatabase
}
