package com.capyclub.app.events

import com.capyclub.app.db.SerialLock

/** Handle returned by [DomainChangeBus.subscribe] that unregisters its observer when cancelled. */
fun interface Cancellable {
	/** Unregisters the associated observer; repeated calls are safe no-ops. */
	fun cancel()
}

/**
 * Thread-safe synchronous publish/subscribe bus for [DomainChangeEvent] notifications.
 *
 * Observers are snapshotted under lock and invoked synchronously in subscription order outside the lock.
 */
class DomainChangeBus {
	private val lock = SerialLock()
	private var nextToken: Long = 0L
	private val observers = linkedMapOf<Long, (DomainChangeEvent) -> Unit>()

	/** Registers [observer] to receive future published events and returns a [Cancellable] handle. */
	fun subscribe(observer: (DomainChangeEvent) -> Unit): Cancellable {
		val token =
			lock.withLock {
				val id = nextToken++
				observers[id] = observer
				id
			}
		return Cancellable {
			lock.withLock {
				observers.remove(token)
			}
		}
	}

	/** Synchronously delivers [event] to all currently subscribed observers. */
	fun publish(event: DomainChangeEvent) {
		val snapshot = lock.withLock { observers.values.toList() }
		snapshot.forEach { observer -> observer(event) }
	}
}
