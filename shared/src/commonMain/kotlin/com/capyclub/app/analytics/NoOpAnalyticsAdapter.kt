package com.capyclub.app.analytics

class NoOpAnalyticsAdapter : AnalyticsProvider {
	override fun track(event: AnalyticsEvent) = Unit

	override fun setUserProperties(properties: Map<String, AnalyticsValue>) = Unit

	override fun resetAnonymousId() = Unit
}
