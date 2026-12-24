package com.capyclub.app.db

/** Platform-backed reentrant mutual-exclusion lock used to serialize synchronous access. */
internal expect class SerialLock() {
	/** Executes [block] while holding the lock and releases it on completion or error. */
	fun <T> withLock(block: () -> T): T
}
