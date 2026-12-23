package com.capyclub.app.model

sealed interface CosmeticAssetSource {
	data class Bundled(val resourceName: String) : CosmeticAssetSource
	data class CachedAppGroup(val relativePath: String) : CosmeticAssetSource
}

data class CosmeticAssetRef(
	val itemId: String,
	val source: CosmeticAssetSource,
	val anchorsByStageId: Map<String, StageAnchor> = emptyMap(),
)
