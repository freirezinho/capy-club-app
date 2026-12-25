package com.capyclub.app.usecase

import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.CosmeticItem
import kotlin.native.ObjCName

/** Read-only catalog interface for resolving cosmetic items and per-slot defaults. */
@ObjCName(name = "CPYCosmeticCatalog", swiftName = "CPYCosmeticCatalog", exact = true)
interface CosmeticCatalog {
	/** Returns the [CosmeticItem] matching [itemId], or `null` when unknown. */
	fun findById(itemId: String): CosmeticItem?

	/** Returns the default [CosmeticItem] for [category], or `null` when the slot defaults to empty. */
	fun defaultItemFor(category: CosmeticCategory): CosmeticItem?
}

/**
 * Immutable in-memory [CosmeticCatalog] backed by a fixed list of items.
 *
 * @param items Catalog items indexed by [CosmeticItem.id]; the first item per category with `isDefault == true`
 * becomes that category's default.
 */
@ObjCName(name = "CPYInMemoryCosmeticCatalog", swiftName = "CPYInMemoryCosmeticCatalog", exact = true)
class InMemoryCosmeticCatalog(items: List<CosmeticItem>) : CosmeticCatalog {
	private val itemsById: Map<String, CosmeticItem> = items.associateBy { it.id }
	private val defaultsByCategory: Map<CosmeticCategory, CosmeticItem> =
		items.filter { it.isDefault }.associateBy { it.category }

	override fun findById(itemId: String): CosmeticItem? = itemsById[itemId]

	override fun defaultItemFor(category: CosmeticCategory): CosmeticItem? = defaultsByCategory[category]
}
