package com.capyclub.app.analytics

import kotlin.native.ObjCName

/**
 * [AnalyticsProvider] implementation that discards all events and user properties.
 */
@ObjCName(name = "CPYNoOpAnalyticsAdapter", swiftName = "CPYNoOpAnalyticsAdapter", exact = true)
class NoOpAnalyticsAdapter : AnalyticsProvider {
	override fun track(event: AnalyticsEvent) = Unit

	override fun setUserProperties(properties: Map<String, AnalyticsValue>) = Unit

	override fun resetAnonymousId() = Unit
}
