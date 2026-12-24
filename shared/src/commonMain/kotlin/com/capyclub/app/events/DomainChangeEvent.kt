package com.capyclub.app.events

import com.capyclub.app.model.WidgetSnapshot
import kotlin.native.ObjCName

/**
 * Lightweight domain mutation notification emitted after an atomic SQLite transaction commits.
 *
 * Active UI interactors and view models subscribe to these events so screens refresh immediately
 * after foreground syncs, entitlement changes, or background mutations without stale state.
 */
@ObjCName(name = "CPYDomainChangeEvent", swiftName = "CPYDomainChangeEvent", exact = true)
sealed interface DomainChangeEvent {
	/**
	 * A workout session was validated and persisted.
	 *
	 * @property sessionId Identifier of the newly persisted workout session.
	 * @property stageUnlocked Newly unlocked evolution stage or milestone identifier, or `null` when unchanged.
	 * @property balance Resulting Club Stamp balance after all ledger entries were appended.
	 */
	data class WorkoutCompleted(val sessionId: String, val stageUnlocked: String?, val balance: Int) : DomainChangeEvent

	/**
	 * A previously logged workout session was safely soft-deleted.
	 *
	 * @property sessionId Identifier of the deleted workout session.
	 * @property balance Resulting Club Stamp balance after clamped reversals.
	 */
	data class SessionDeleted(val sessionId: String, val balance: Int) : DomainChangeEvent

	/**
	 * A weekly rested rhythm bonus was newly reconciled and appended to the stamp ledger.
	 *
	 * @property weekKeyIso Deterministic week key for which the bonus was granted.
	 * @property stampsAwarded Positive number of top-up stamps awarded.
	 */
	data class WeeklyBonusReconciled(val weekKeyIso: String, val stampsAwarded: Int) : DomainChangeEvent

	/**
	 * A cosmetic item was permanently unlocked in `cosmetic_unlocks`.
	 *
	 * @property itemId Catalog identifier of the unlocked cosmetic item.
	 * @property balance Resulting Club Stamp balance after any stamp deduction.
	 */
	data class CosmeticUnlocked(val itemId: String, val balance: Int) : DomainChangeEvent

	/**
	 * Pro subscription expiration reverted one or more unowned equipped cosmetic slots to defaults.
	 *
	 * @property revertedSlotKeys Preference keys in `user_preference_kv` that were reverted.
	 */
	data class ProExpiryReconciled(val revertedSlotKeys: List<String>) : DomainChangeEvent

	/** Structural profile fields or user preferences were updated. */
	data object ProfileUpdated : DomainChangeEvent

	/**
	 * A refreshed home-screen widget snapshot was computed after a committed mutation.
	 *
	 * @property snapshot Newly computed widget snapshot.
	 */
	data class WidgetSnapshotUpdated(val snapshot: WidgetSnapshot) : DomainChangeEvent
}
