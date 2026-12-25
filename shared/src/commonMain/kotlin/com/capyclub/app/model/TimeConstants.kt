package com.capyclub.app.model

import kotlin.native.ObjCName

/** Shared duration constants expressed in milliseconds. */
@ObjCName(name = "CPYTimeConstants", swiftName = "CPYTimeConstants", exact = true)
object TimeConstants {
	/** Number of milliseconds in one second. */
	const val MILLIS_PER_SECOND: Long = 1_000L

	/** Number of milliseconds in one minute. */
	const val MILLIS_PER_MINUTE: Long = 60L * MILLIS_PER_SECOND

	/** Number of milliseconds in one hour. */
	const val MILLIS_PER_HOUR: Long = 60L * MILLIS_PER_MINUTE

	/** Number of milliseconds in one 24-hour day. */
	const val DAY_MS: Long = 24L * MILLIS_PER_HOUR
}
