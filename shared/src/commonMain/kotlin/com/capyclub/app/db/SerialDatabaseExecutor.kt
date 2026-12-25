package com.capyclub.app.db

import kotlin.native.ObjCName

/**
 * Serialized synchronous execution boundary wrapping [CapyClubDatabase].
 *
 * Guarantees thread-safe, mutually exclusive access to SQLite reads and atomic write transactions
 * without exposing asynchronous primitives across the platform boundary.
 *
 * @property database Underlying SQLDelight database instance guarded by this executor.
 */
@ObjCName(name = "CPYSerialDatabaseExecutor", swiftName = "CPYSerialDatabaseExecutor", exact = true)
class SerialDatabaseExecutor(private val database: CapyClubDatabase) {
	private val lock = SerialLock()

	/** Executes a synchronous read operation against [database] under the serial lock. */
	fun <T> read(block: (CapyClubDatabase) -> T): T = lock.withLock {
		block(database)
	}

	/** Executes [block] inside a single atomic SQLite transaction under the serial lock. */
	fun <T> transaction(block: (CapyClubDatabase) -> T): T = lock.withLock {
		database.transactionWithResult {
			block(database)
		}
	}
}
