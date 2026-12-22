package com.saulabs.capyclub.db

/** Builds the synchronous [CapyClubDatabase] with WAL + busy_timeout applied. */
expect class DatabaseFactory {
    /** [path] is the absolute database file path (iOS: file name only, stored in Application Support). */
    fun create(path: String = DatabaseConfig.DATABASE_NAME): CapyClubDatabase
}
