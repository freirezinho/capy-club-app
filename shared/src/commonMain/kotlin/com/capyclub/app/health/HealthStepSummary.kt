package com.capyclub.app.health

import kotlin.native.ObjCName

/** Origin of a daily step count reading. */
@ObjCName(name = "CPYStepSource", swiftName = "CPYStepSource", exact = true)
enum class StepSource {
	/** Sourced from Apple HealthKit on iOS. */
	HEALTH_KIT,

	/** Sourced from Android Health Connect. */
	HEALTH_CONNECT,

	/** Sourced from the device pedometer when the primary health store yields no data. */
	PEDOMETER_FALLBACK,

	/** No step source was available or the date could not be parsed. */
	UNAVAILABLE,
}

/**
 * Aggregated step count for a single calendar day.
 *
 * @property dateIso Local calendar date formatted as `YYYY-MM-DD`.
 * @property stepCount Non-negative total steps recorded for the day.
 * @property source Provenance of [stepCount].
 */
@ObjCName(name = "CPYHealthStepSummary", swiftName = "CPYHealthStepSummary", exact = true)
data class HealthStepSummary(val dateIso: String, val stepCount: Int, val source: StepSource)
