package com.saulabs.capyclub.model

/** Per-stage placement of a cosmetic layer on the mascot silhouette. */
data class StageAnchor(
    /** e.g. "1", "2", "3A", "3B". */
    val stageId: String,
    val offsetX: Double,
    val offsetY: Double,
    val scale: Double = 1.0,
    val rotationDeg: Double = 0.0,
    val zIndex: Int = 1,
)
