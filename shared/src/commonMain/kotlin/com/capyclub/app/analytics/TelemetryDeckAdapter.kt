package com.capyclub.app.analytics

import kotlin.random.Random

/**
 * Wire signal dispatched to a [TelemetryDeckTransport].
 *
 * @property type Event name sent as the TelemetryDeck signal type.
 * @property clientUser Anonymous client identifier for the current session scope.
 * @property payload Merged user properties and sanitized event parameters.
 */
data class TelemetryDeckSignal(val type: String, val clientUser: String, val payload: Map<String, String>)

/**
 * Transport boundary for sending sanitized [TelemetryDeckSignal] instances.
 */
fun interface TelemetryDeckTransport {
	/**
	 * Dispatches a single [signal] to the underlying TelemetryDeck backend or fake.
	 */
	fun send(signal: TelemetryDeckSignal)
}

/**
 * [AnalyticsProvider] adapter that gates every signal sent to [transport] through [AnalyticsGuardrailMapper]
 * for App Store Guideline 5.1.3 privacy stripping.
 */
class TelemetryDeckAdapter(
	private val transport: TelemetryDeckTransport,
	private val isIos: Boolean = true,
	private val anonymousIdGenerator: () -> String = ::generateRandomUuidV4,
) : AnalyticsProvider {
	private var anonymousId: String = anonymousIdGenerator()
	private val userProperties: MutableMap<String, String> = linkedMapOf()

	val currentAnonymousId: String
		get() = anonymousId

	override fun track(event: AnalyticsEvent) {
		track(event = event, isHealthKitBackedSteps = false)
	}

	fun track(event: AnalyticsEvent, isHealthKitBackedSteps: Boolean) {
		val payload = AnalyticsGuardrailMapper.toPayload(
			event = event,
			isHealthKitBackedSteps = isHealthKitBackedSteps,
			isIos = isIos,
		)
		val mergedPayload = buildMap {
			putAll(userProperties)
			putAll(payload.parameters)
		}
		transport.send(
			TelemetryDeckSignal(
				type = payload.name,
				clientUser = anonymousId,
				payload = mergedPayload,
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
		anonymousId = anonymousIdGenerator()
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
