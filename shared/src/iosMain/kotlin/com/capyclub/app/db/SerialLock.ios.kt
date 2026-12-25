package com.capyclub.app.db

import platform.Foundation.NSRecursiveLock

internal actual class SerialLock actual constructor() {
	private val lock = NSRecursiveLock()

	actual fun <T> withLock(block: () -> T): T {
		lock.lock()
		return try {
			block()
		} finally {
			lock.unlock()
		}
	}
}
