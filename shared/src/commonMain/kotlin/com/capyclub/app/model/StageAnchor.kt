package com.capyclub.app.model

data class StageAnchor(
	val stageId: String,
	val offsetX: Double,
	val offsetY: Double,
	val scale: Double = 1.0,
	val rotationDeg: Double = 0.0,
	val zIndex: Int = 1,
)
