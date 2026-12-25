package com.capyclub.app.analytics

import kotlin.native.ObjCName
import kotlin.random.Random

/**
 * Wire event dispatched to a [GA4Transport].
 *
 * @property name Event name sent as the GA4 event identifier.
 * @property appInstanceId Anonymous app instance identifier for the current session scope.
 * @property params Merged user properties and sanitized event parameters.
 */
@ObjCName(name = "CPYGA4Event", swiftName = "CPYGA4Event", exact = true)
data class GA4Event(val name: String, val appInstanceId: String, val params: Map<String, String>)

/**
 * Transport boundary for sending sanitized [GA4Event] instances.
 */
@ObjCName(name = "CPYGA4Transport", swiftName = "CPYGA4Transport", exact = true)
fun interface GA4Transport {
	/**
	 * Dispatches a single [event] to the underlying GA4 backend or fake.
	 */
	fun send(event: GA4Event)
}

/**
 * [AnalyticsProvider] adapter that gates every event sent to [transport] through [AnalyticsGuardrailMapper]
 * for App Store Guideline 5.1.3 privacy stripping. Assumes host apps disable ATT, ad personalization,
 * and Google Signals.
 */
@ObjCName(name = "CPYGA4Adapter", swiftName = "CPYGA4Adapter", exact = true)
class GA4Adapter(
	private val transport: GA4Transport,
	private val isIos: Boolean = true,
	private val anonymousIdGenerator: () -> String = ::generateRandomUuidV4,
) : AnalyticsProvider {
	private var appInstanceId: String = anonymousIdGenerator()
	private val userProperties: MutableMap<String, String> = linkedMapOf()

	val currentAppInstanceId: String
		get() = appInstanceId

	override fun track(event: AnalyticsEvent) {
		track(event = event, isHealthKitBackedSteps = false)
	}

	fun track(event: AnalyticsEvent, isHealthKitBackedSteps: Boolean) {
		val payload = AnalyticsGuardrailMapper.toPayload(
			event = event,
			isHealthKitBackedSteps = isHealthKitBackedSteps,
			isIos = isIos,
		)
		val mergedParams = buildMap {
			putAll(userProperties)
			putAll(payload.parameters)
		}
		transport.send(
			GA4Event(
				name = payload.name,
				appInstanceId = appInstanceId,
				params = mergedParams,
			),
		)
	}

	override fun setUserProperties(properties: Map<String, AnalyticsValue>) {
		val clean = AnalyticsGuardrailMapper.sanitizeUserProperties(properties)
		clean.forEach { (key, value) ->
			userProperties[key] = value.asWireString()
		}
	}

	override fun resetAnonymousId() {
		appInstanceId = anonymousIdGenerator()
		userProperties.clear()
	}

	companion object {
		fun generateRandomUuidV4(): String {
			val bytes = Random.nextBytes(16)
			bytes[6] = ((bytes[6].toInt() and 0x0F) or 0x40).toByte()
			bytes[8] = ((bytes[8].toInt() and 0x3F) or 0x80).toByte()
			val hex = bytes.joinToString(separator = "") { b ->
				(b.toInt() and 0xFF).toString(16).padStart(2, '0')
			}
			return buildString(36) {
				append(hex, 0, 8).append('-')
				append(hex, 8, 12).append('-')
				append(hex, 12, 16).append('-')
				append(hex, 16, 20).append('-')
				append(hex, 20, 32)
			}
		}
	}
}
