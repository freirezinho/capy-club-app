package com.capyclub.app.model

import kotlin.native.ObjCName

/**
 * Storage location for a cosmetic item's visual asset.
 */
@ObjCName(name = "CPYCosmeticAssetSource", swiftName = "CPYCosmeticAssetSource", exact = true)
sealed interface CosmeticAssetSource {
	/**
	 * Asset packaged inside the app bundle.
	 *
	 * @property resourceName Asset resource identifier without a directory prefix.
	 */
	data class Bundled(val resourceName: String) : CosmeticAssetSource

	/**
	 * Asset downloaded and cached in the shared App Group container.
	 *
	 * @property relativePath Path relative to the App Group container root.
	 */
	data class CachedAppGroup(val relativePath: String) : CosmeticAssetSource
}

/**
 * Resolved asset reference and stage-specific placement overrides for a cosmetic item.
 *
 * @property itemId Unique identifier of the cosmetic item this asset belongs to.
 * @property source Where the asset file is loaded from.
 * @property anchorsByStageId Placement overrides keyed by evolution stage identifier.
 */
@ObjCName(name = "CPYCosmeticAssetRef", swiftName = "CPYCosmeticAssetRef", exact = true)
data class CosmeticAssetRef(
	val itemId: String,
	val source: CosmeticAssetSource,
	val anchorsByStageId: Map<String, StageAnchor> = emptyMap(),
)
