package com.capyclub.app.analytics

interface AnalyticsProvider {
	fun track(event: AnalyticsEvent)

	fun setUserProperties(properties: Map<String, AnalyticsValue>)

	fun resetAnonymousId()
}
