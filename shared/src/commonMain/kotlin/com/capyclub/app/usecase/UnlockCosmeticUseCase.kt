package com.capyclub.app.usecase

import com.capyclub.app.StampLedgerReason
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.model.CosmeticUnlockRequirement
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.WidgetSnapshot
import kotlin.native.ObjCName

/**
 * Request parameters for permanently unlocking (and optionally equipping) a catalog cosmetic item.
 *
 * @property itemId Catalog identifier of the cosmetic item to unlock.
 * @property tier Active subscription tier of the user.
 * @property nowEpochMs Action timestamp in Unix epoch milliseconds.
 * @property equipImmediately Whether to also equip the item in its `user_preference_kv` slot on success.
 * @property tzOffsetMinutes Local timezone offset from UTC in minutes.
 */
@ObjCName(name = "CPYUnlockCosmeticRequest", swiftName = "CPYUnlockCosmeticRequest", exact = true)
data class UnlockCosmeticRequest(
	val itemId: String,
	val tier: SubscriptionTier = SubscriptionTier.FREE,
	val nowEpochMs: Long,
	val equipImmediately: Boolean = false,
	val tzOffsetMinutes: Int = 0,
)

/** Domain reason why a cosmetic unlock request was rejected without mutating state. */
@ObjCName(name = "CPYUnlockCosmeticRejection", swiftName = "CPYUnlockCosmeticRejection", exact = true)
sealed interface UnlockCosmeticRejection {
	/** No cosmetic item with the requested ID exists in the catalog. */
	data object ItemNotFound : UnlockCosmeticRejection

	/**
	 * User's Club Stamp balance is below the item's stamp cost.
	 *
	 * @property required Stamps required to purchase the item.
	 * @property available Current non-negative Club Stamp balance.
	 */
	data class InsufficientStamps(val required: Int, val available: Int) : UnlockCosmeticRejection

	/**
	 * Item requires a higher subscription tier than the user currently holds.
	 *
	 * @property requiredTier Minimum subscription tier needed to access the item.
	 */
	data class RequiresSubscriptionTier(val requiredTier: SubscriptionTier) : UnlockCosmeticRejection

	/** Item is granted solely via an active subscription tier and is not permanently purchasable with stamps. */
	data object TierManagedItem : UnlockCosmeticRejection
}

/** Outcome produced by [UnlockCosmeticUseCase]. */
@ObjCName(name = "CPYUnlockCosmeticResult", swiftName = "CPYUnlockCosmeticResult", exact = true)
sealed interface UnlockCosmeticResult {
	/**
	 * The cosmetic item was newly inserted into `cosmetic_unlocks` and any stamp cost was deducted atomically.
	 *
	 * @property itemId Catalog identifier of the unlocked item.
	 * @property stampsSpent Non-negative Club Stamps deducted from the ledger.
	 * @property newBalance Resulting Club Stamp balance after purchase.
	 * @property equipped Whether the item was also written to its equipped preference slot.
	 * @property widgetSnapshot Refreshed widget snapshot reflecting the change.
	 */
	data class Unlocked(
		val itemId: String,
		val stampsSpent: Int,
		val newBalance: Int,
		val equipped: Boolean,
		val widgetSnapshot: WidgetSnapshot,
	) : UnlockCosmeticResult

	/**
	 * The cosmetic item was already permanently owned; succeeded idempotently without charging stamps again.
	 *
	 * @property itemId Catalog identifier of the already-owned item.
	 * @property balance Unchanged Club Stamp balance.
	 * @property equipped Whether the item was written to its equipped preference slot on this call.
	 * @property widgetSnapshot Refreshed widget snapshot.
	 */
	data class AlreadyOwned(
		val itemId: String,
		val balance: Int,
		val equipped: Boolean,
		val widgetSnapshot: WidgetSnapshot,
	) : UnlockCosmeticResult

	/**
	 * Unlock preconditions were not satisfied and no database changes were made.
	 *
	 * @property reason Rejection details explaining why the unlock was declined.
	 */
	data class Rejected(val reason: UnlockCosmeticRejection) : UnlockCosmeticResult
}

/**
 * Validates cosmetic unlock preconditions, atomically records permanent ownership in `cosmetic_unlocks`
 * alongside any negative `stamp_ledger` purchase entry, optionally equips the item, and updates widget state.
 */
@ObjCName(name = "CPYUnlockCosmeticUseCase", swiftName = "CPYUnlockCosmeticUseCase", exact = true)
class UnlockCosmeticUseCase(
	private val executor: SerialDatabaseExecutor,
	private val cosmeticCatalog: CosmeticCatalog,
	private val widgetSnapshotBuilder: BuildWidgetSnapshotUseCase,
	private val changeBus: DomainChangeBus = DomainChangeBus(),
	private val widgetSnapshotHook: WidgetSnapshotHook = WidgetSnapshotHook {},
) {
	/** Executes the cosmetic unlock flow synchronously on [executor]. */
	fun execute(request: UnlockCosmeticRequest): UnlockCosmeticResult {
		val result =
			executor.transaction { db ->
				unlockInTransaction(db, request)
			}

		when (result) {
			is UnlockCosmeticResult.Unlocked -> {
				changeBus.publish(
					DomainChangeEvent.CosmeticUnlocked(
						itemId = result.itemId,
						balance = result.newBalance,
					),
				)
				changeBus.publish(DomainChangeEvent.WidgetSnapshotUpdated(result.widgetSnapshot))
				widgetSnapshotHook.onSnapshotUpdated(result.widgetSnapshot)
			}
			is UnlockCosmeticResult.AlreadyOwned -> {
				if (result.equipped) {
					changeBus.publish(DomainChangeEvent.WidgetSnapshotUpdated(result.widgetSnapshot))
					widgetSnapshotHook.onSnapshotUpdated(result.widgetSnapshot)
				}
			}
			is UnlockCosmeticResult.Rejected -> Unit
		}
		return result
	}

	private fun unlockInTransaction(db: CapyClubDatabase, request: UnlockCosmeticRequest): UnlockCosmeticResult {
		val item =
			cosmeticCatalog.findById(request.itemId)
				?: return UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.ItemNotFound)
		val snapshotRequest =
			BuildWidgetSnapshotRequest(
				tier = request.tier,
				nowEpochMs = request.nowEpochMs,
				tzOffsetMinutes = request.tzOffsetMinutes,
			)
		val currentBalance = db.currentStampBalance()
		val alreadyOwned = db.cosmeticUnlocksQueries.isUnlocked(item.id).executeAsOne()

		if (alreadyOwned) {
			if (request.equipImmediately) {
				equipItem(db, UserPreferenceKeys.equippedSlotKey(item.category), item.id, request.nowEpochMs)
			}
			val snapshot = widgetSnapshotBuilder.buildFromDatabase(db, snapshotRequest)
			return UnlockCosmeticResult.AlreadyOwned(
				itemId = item.id,
				balance = currentBalance,
				equipped = request.equipImmediately,
				widgetSnapshot = snapshot,
			)
		}

		val costAndSource =
			when (val requirement = item.unlockRequirement) {
				CosmeticUnlockRequirement.Default -> 0 to UNLOCK_SOURCE_DEFAULT
				is CosmeticUnlockRequirement.Stamps -> {
					if (currentBalance < requirement.cost) {
						return UnlockCosmeticResult.Rejected(
							UnlockCosmeticRejection.InsufficientStamps(
								required = requirement.cost,
								available = currentBalance,
							),
						)
					}
					requirement.cost to UNLOCK_SOURCE_STAMPS
				}
				is CosmeticUnlockRequirement.Tier -> {
					if (!tierSatisfies(request.tier, requirement.tier)) {
						return UnlockCosmeticResult.Rejected(
							UnlockCosmeticRejection.RequiresSubscriptionTier(requirement.tier),
						)
					}
					return UnlockCosmeticResult.Rejected(UnlockCosmeticRejection.TierManagedItem)
				}
				is CosmeticUnlockRequirement.TierAndStamps -> {
					if (!tierSatisfies(request.tier, requirement.tier)) {
						return UnlockCosmeticResult.Rejected(
							UnlockCosmeticRejection.RequiresSubscriptionTier(requirement.tier),
						)
					}
					if (currentBalance < requirement.cost) {
						return UnlockCosmeticResult.Rejected(
							UnlockCosmeticRejection.InsufficientStamps(
								required = requirement.cost,
								available = currentBalance,
							),
						)
					}
					requirement.cost to UNLOCK_SOURCE_STAMPS
				}
			}

		val (stampCost, unlockSource) = costAndSource
		db.cosmeticUnlocksQueries.insertUnlock(
			item_id = item.id,
			category = item.category.name,
			unlock_source = unlockSource,
			unlocked_at_epoch_ms = request.nowEpochMs,
			updated_at = request.nowEpochMs,
		)
		if (stampCost > 0) {
			db.stampLedgerQueries.appendLedgerEntry(
				id = "$PURCHASE_LEDGER_PREFIX${item.id}",
				delta = -stampCost.toLong(),
				reason = StampLedgerReason.COSMETIC_PURCHASE.name,
				reference_session_id = null,
				week_key_iso = null,
				created_at_epoch_ms = request.nowEpochMs,
			)
		}
		if (request.equipImmediately) {
			equipItem(db, UserPreferenceKeys.equippedSlotKey(item.category), item.id, request.nowEpochMs)
		}

		val newBalance = db.currentStampBalance()
		val snapshot = widgetSnapshotBuilder.buildFromDatabase(db, snapshotRequest)
		return UnlockCosmeticResult.Unlocked(
			itemId = item.id,
			stampsSpent = stampCost,
			newBalance = newBalance,
			equipped = request.equipImmediately,
			widgetSnapshot = snapshot,
		)
	}

	private fun equipItem(db: CapyClubDatabase, slotKey: String, itemId: String, nowEpochMs: Long) {
		val existingUpdatedAt =
			db.userPreferenceKvQueries.selectPreference(slotKey).executeAsOneOrNull()?.updated_at ?: 0L
		db.userPreferenceKvQueries.upsertPreference(
			key = slotKey,
			value_ = itemId,
			updated_at = maxOf(nowEpochMs, existingUpdatedAt),
		)
	}

	private fun tierSatisfies(actual: SubscriptionTier, required: SubscriptionTier): Boolean =
		required == SubscriptionTier.FREE || actual == SubscriptionTier.PRO

	private companion object {
		const val UNLOCK_SOURCE_DEFAULT: String = "DEFAULT"
		const val UNLOCK_SOURCE_STAMPS: String = "STAMPS"
		const val PURCHASE_LEDGER_PREFIX: String = "COSMETIC_PURCHASE:"
	}
}
