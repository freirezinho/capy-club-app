package com.capyclub.app.health

data class HealthWorkoutSample(
	val externalUuid: String,
	val startedAtEpochMs: Long,
	val endedAtEpochMs: Long,
	val durationSeconds: Int,
	val rawActivityType: String,
	val sourceName: String? = null,
)
