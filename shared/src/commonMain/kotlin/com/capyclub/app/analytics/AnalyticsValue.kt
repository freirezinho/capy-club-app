package com.capyclub.app.analytics

/** Typed primitive value for analytics user properties (SKIE-friendly, no `Any`). */
sealed interface AnalyticsValue {
	data class StringValue(val value: String) : AnalyticsValue

	data class IntValue(val value: Int) : AnalyticsValue

	data class DoubleValue(val value: Double) : AnalyticsValue

	data class BooleanValue(val value: Boolean) : AnalyticsValue

	fun asWireString(): String =
		when (this) {
			is StringValue -> value
			is IntValue -> value.toString()
			is DoubleValue -> value.toString()
			is BooleanValue -> value.toString()
		}
}
