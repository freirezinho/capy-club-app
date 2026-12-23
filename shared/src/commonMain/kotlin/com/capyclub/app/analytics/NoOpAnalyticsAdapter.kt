package com.capyclub.app.analytics

/**
 * [AnalyticsProvider] implementation that discards all events and user properties.
 */
class NoOpAnalyticsAdapter : AnalyticsProvider {
	override fun track(event: AnalyticsEvent) = Unit

	override fun setUserProperties(properties: Map<String, AnalyticsValue>) = Unit

	override fun resetAnonymousId() = Unit
}
