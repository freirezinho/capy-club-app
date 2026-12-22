package com.saulabs.capyclub.model

data class CosmeticAssetRef(
    val itemId: String,
    /** Used in v0.9 for bundled art. */
    val bundledResourceName: String?,
    /** Used when backend/CDN assets are cached locally. */
    val cachedAppGroupRelPath: String?,
    val anchorsByStageId: Map<String, StageAnchor> = emptyMap(),
)
