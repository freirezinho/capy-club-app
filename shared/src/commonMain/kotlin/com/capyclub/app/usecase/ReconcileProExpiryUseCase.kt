package com.capyclub.app.usecase

import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.model.CosmeticCategory
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.WidgetSnapshot
import kotlin.native.ObjCName

/**
 * Input parameters for reconciling equipped cosmetics when subscription entitlement changes.
 *
 * @property currentTier Newly observed subscription tier.
 * @property nowEpochMs Reconciliation timestamp in Unix epoch milliseconds.
 * @property tzOffsetMinutes Local timezone offset from UTC in minutes.
 */
@ObjCName(name = "CPYReconcileProExpiryRequest", swiftName = "CPYReconcileProExpiryRequest", exact = true)
data class ReconcileProExpiryRequest(
	val currentTier: SubscriptionTier,
	val nowEpochMs: Long,
	val tzOffsetMinutes: Int = 0,
)

/**
 * Result of executing [ReconcileProExpiryUseCase].
 *
 * @property revertedSlotKeys Preference keys in `user_preference_kv` that were reverted to catalog defaults.
 * @property bannerMarkedPending Whether `user_profile.pro_expired_banner_pending` was set to `1`.
 * @property widgetSnapshot Refreshed widget snapshot reflecting any reverted equipped cosmetics.
 */
@ObjCName(name = "CPYReconcileProExpiryResult", swiftName = "CPYReconcileProExpiryResult", exact = true)
data class ReconcileProExpiryResult(
	val revertedSlotKeys: List<String>,
	val bannerMarkedPending: Boolean,
	val widgetSnapshot: WidgetSnapshot,
)

/**
 * Enforces cosmetic entitlement isolation when a subscription reverts to [SubscriptionTier.FREE].
 *
 * Inspects all four equipped slots in `user_preference_kv`, reverts any item not permanently owned in
 * `cosmetic_unlocks` back to its catalog default, marks `pro_expired_banner_pending` when any slot changes,
 * and publishes updated events and widget state.
 */
@ObjCName(name = "CPYReconcileProExpiryUseCase", swiftName = "CPYReconcileProExpiryUseCase", exact = true)
class ReconcileProExpiryUseCase(
	private val executor: SerialDatabaseExecutor,
	private val cosmeticCatalog: CosmeticCatalog,
	private val widgetSnapshotBuilder: BuildWidgetSnapshotUseCase,
	private val changeBus: DomainChangeBus = DomainChangeBus(),
	private val widgetSnapshotHook: WidgetSnapshotHook = WidgetSnapshotHook {},
) {
	/** Reconciles equipped cosmetics against permanent ownership synchronously on [executor]. */
	fun execute(request: ReconcileProExpiryRequest): ReconcileProExpiryResult {
		val result =
			executor.transaction { db ->
				reconcileInTransaction(db, request)
			}

		if (result.revertedSlotKeys.isNotEmpty()) {
			changeBus.publish(DomainChangeEvent.ProExpiryReconciled(result.revertedSlotKeys))
			changeBus.publish(DomainChangeEvent.WidgetSnapshotUpdated(result.widgetSnapshot))
			widgetSnapshotHook.onSnapshotUpdated(result.widgetSnapshot)
		}
		return result
	}

	private fun reconcileInTransaction(
		db: CapyClubDatabase,
		request: ReconcileProExpiryRequest,
	): ReconcileProExpiryResult {
		val snapshotRequest =
			BuildWidgetSnapshotRequest(
				tier = request.currentTier,
				nowEpochMs = request.nowEpochMs,
				tzOffsetMinutes = request.tzOffsetMinutes,
			)

		if (request.currentTier != SubscriptionTier.FREE) {
			return ReconcileProExpiryResult(
				revertedSlotKeys = emptyList(),
				bannerMarkedPending = false,
				widgetSnapshot = widgetSnapshotBuilder.buildFromDatabase(db, snapshotRequest),
			)
		}

		val revertedSlotKeys = mutableListOf<String>()
		CosmeticCategory.entries.forEach { category ->
			val slotKey = UserPreferenceKeys.equippedSlotKey(category)
			val existingPref = db.userPreferenceKvQueries.selectPreference(slotKey).executeAsOneOrNull()
			val equippedId = existingPref?.value_
			if (equippedId.isNullOrBlank()) return@forEach

			val defaultId = cosmeticCatalog.defaultItemFor(category)?.id.orEmpty()
			val isPermanentlyOwned = db.cosmeticUnlocksQueries.isUnlocked(equippedId).executeAsOne()
			if (!isPermanentlyOwned && equippedId != defaultId) {
				db.userPreferenceKvQueries.upsertPreference(
					key = slotKey,
					value_ = defaultId,
					updated_at = maxOf(request.nowEpochMs, existingPref.updated_at),
				)
				revertedSlotKeys.add(slotKey)
			}
		}

		var bannerMarkedPending = false
		if (revertedSlotKeys.isNotEmpty()) {
			val profile = db.userProfileQueries.selectProfile().executeAsOneOrNull()
			if (profile != null) {
				db.userProfileQueries.upsertProfile(
					id = profile.id,
					onboarded_at_epoch_ms = profile.onboarded_at_epoch_ms,
					onboarded_date_iso = profile.onboarded_date_iso,
					week_start_day = profile.week_start_day,
					pending_week_start_day = profile.pending_week_start_day,
					unlocked_stage_number = profile.unlocked_stage_number,
					unlocked_node_id = profile.unlocked_node_id,
					active_path = profile.active_path,
					stage3_banner_deferred = profile.stage3_banner_deferred,
					guard_36_plus_shown = profile.guard_36_plus_shown,
					return_bonus_remaining = profile.return_bonus_remaining,
					pro_card_dismissed_at_epoch_ms = profile.pro_card_dismissed_at_epoch_ms,
					pro_expired_banner_pending = 1L,
					last_path_switch_epoch_ms = profile.last_path_switch_epoch_ms,
					courtesy_switch_expires_epoch_ms = profile.courtesy_switch_expires_epoch_ms,
					updated_at = request.nowEpochMs,
				)
				bannerMarkedPending = true
			}
		}

		val snapshot = widgetSnapshotBuilder.buildFromDatabase(db, snapshotRequest)
		return ReconcileProExpiryResult(
			revertedSlotKeys = revertedSlotKeys,
			bannerMarkedPending = bannerMarkedPending,
			widgetSnapshot = snapshot,
		)
	}
}
