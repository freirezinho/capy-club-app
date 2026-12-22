package com.capyclub.app.analytics

/**
 * Synchronous, vendor-agnostic analytics port (TDD §3.2.3.D).
 * Concrete adapters (e.g. [TelemetryDeckAdapter], [NoOpAnalyticsAdapter], or a future GA4 adapter)
 * live behind this interface so UI/domain code never couples to a vendor SDK.
 */
interface AnalyticsProvider {
	fun track(event: AnalyticsEvent)

	fun setUserProperties(properties: Map<String, AnalyticsValue>)

	fun resetAnonymousId()
}
