package com.capyclub.app.model

import kotlin.native.ObjCName

/**
 * Normalized placement transform for rendering a cosmetic asset on a specific evolution stage.
 *
 * @property stageId Identifier of the evolution stage this anchor applies to.
 * @property offsetX Horizontal offset relative to the stage origin.
 * @property offsetY Vertical offset relative to the stage origin.
 * @property scale Uniform scale multiplier applied to the asset (`1.0` = unscaled).
 * @property rotationDeg Clockwise rotation angle in degrees.
 * @property zIndex Draw order relative to the character and other cosmetics (higher renders on top).
 */
@ObjCName(name = "CPYStageAnchor", swiftName = "CPYStageAnchor", exact = true)
data class StageAnchor(
	val stageId: String,
	val offsetX: Double,
	val offsetY: Double,
	val scale: Double = 1.0,
	val rotationDeg: Double = 0.0,
	val zIndex: Int = 1,
)
