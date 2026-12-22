package com.capyclub.app.health

enum class StepSource {
	HEALTH_KIT,
	HEALTH_CONNECT,
	PEDOMETER_FALLBACK,
	UNAVAILABLE,
}

data class HealthStepSummary(
	val dateIso: String,
	val stepCount: Int,
	val source: StepSource,
)
