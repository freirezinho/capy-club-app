package com.capyclub.app.analytics

/** No-op [AnalyticsProvider] used in unit tests, golden tests, and local previews. */
class NoOpAnalyticsAdapter : AnalyticsProvider {
	override fun track(event: AnalyticsEvent) = Unit

	override fun setUserProperties(properties: Map<String, AnalyticsValue>) = Unit

	override fun resetAnonymousId() = Unit
}
