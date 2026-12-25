package com.capyclub.app.analytics

import kotlin.native.ObjCName

/**
 * Abstraction for recording privacy-safe analytics events and user properties.
 */
@ObjCName(name = "CPYAnalyticsProvider", swiftName = "CPYAnalyticsProvider", exact = true)
interface AnalyticsProvider {
	/**
	 * Records a single [event].
	 */
	fun track(event: AnalyticsEvent)

	/**
	 * Updates persistent user [properties] attached to subsequent events.
	 */
	fun setUserProperties(properties: Map<String, AnalyticsValue>)

	/**
	 * Rotates the anonymous client identifier and clears stored user properties.
	 */
	fun resetAnonymousId()
}
