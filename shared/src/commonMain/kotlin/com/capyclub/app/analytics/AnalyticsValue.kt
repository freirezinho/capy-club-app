package com.capyclub.app.analytics

import kotlin.native.ObjCName

/**
 * Typed analytics user property value that serializes to a wire-format string.
 */
@ObjCName(name = "CPYAnalyticsValue", swiftName = "CPYAnalyticsValue", exact = true)
sealed interface AnalyticsValue {
	/**
	 * String-valued user property.
	 *
	 * @property value Raw string payload to serialize as-is.
	 */
	data class StringValue(val value: String) : AnalyticsValue

	/**
	 * Integer-valued user property.
	 *
	 * @property value Whole-number value serialized in base 10.
	 */
	data class IntValue(val value: Int) : AnalyticsValue

	/**
	 * Floating-point user property.
	 *
	 * @property value Decimal value serialized using Kotlin's standard string representation.
	 */
	data class DoubleValue(val value: Double) : AnalyticsValue

	/**
	 * Boolean-valued user property.
	 *
	 * @property value Flag serialized as `"true"` or `"false"`.
	 */
	data class BooleanValue(val value: Boolean) : AnalyticsValue

	/**
	 * Returns this value formatted as a string for analytics transport payloads.
	 */
	fun asWireString(): String = when (this) {
		is StringValue -> value
		is IntValue -> value.toString()
		is DoubleValue -> value.toString()
		is BooleanValue -> value.toString()
	}
}
