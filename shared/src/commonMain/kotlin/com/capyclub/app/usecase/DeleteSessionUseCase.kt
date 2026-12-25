package com.capyclub.app.usecase

import com.capyclub.app.DefaultEconomyAndPauseEngine
import com.capyclub.app.EconomyAndPauseEngine
import com.capyclub.app.EconomyConfig
import com.capyclub.app.db.CapyClubDatabase
import com.capyclub.app.db.SerialDatabaseExecutor
import com.capyclub.app.events.DomainChangeBus
import com.capyclub.app.events.DomainChangeEvent
import com.capyclub.app.model.SubscriptionTier
import com.capyclub.app.model.WidgetSnapshot
import kotlin.native.ObjCName

/** Policy governing how check-in photos attached to a deleted workout session are handled. */
@ObjCName(name = "CPYPhotoDeletionPolicy", swiftName = "CPYPhotoDeletionPolicy", exact = true)
enum class PhotoDeletionPolicy {
	/** Unlinks photos from the deleted session (`session_id = null`) while keeping their `calendar_date_iso`. */
	KEEP_ON_DATE,

	/** Deletes photo rows from SQLite and returns their relative paths for on-device file removal. */
	DELETE,
}

/**
 * Input parameters for safely soft-deleting a workout session.
 *
 * @property sessionId Identifier of the workout session to soft-delete.
 * @property nowEpochMs Deletion timestamp in Unix epoch milliseconds.
 * @property photoPolicy Policy applied to any check-in photos attached to [sessionId].
 * @property tier Active subscription tier used when rebuilding the widget snapshot.
 * @property tzOffsetMinutes Local timezone offset from UTC in minutes.
 */
@ObjCName(name = "CPYDeleteSessionRequest", swiftName = "CPYDeleteSessionRequest", exact = true)
data class DeleteSessionRequest(
	val sessionId: String,
	val nowEpochMs: Long,
	val photoPolicy: PhotoDeletionPolicy = PhotoDeletionPolicy.KEEP_ON_DATE,
	val tier: SubscriptionTier = SubscriptionTier.FREE,
	val tzOffsetMinutes: Int = 0,
)

/** Outcome produced by [DeleteSessionUseCase]. */
@ObjCName(name = "CPYDeleteSessionResult", swiftName = "CPYDeleteSessionResult", exact = true)
sealed interface DeleteSessionResult {
	/**
	 * The session was soft-deleted and all safe-deletion invariants were applied atomically.
	 *
	 * @property sessionId Identifier of the deleted session.
	 * @property reversalDelta Non-positive total stamps reversed in the ledger.
	 * @property newBalance Resulting Club Stamp balance after reversal.
	 * @property deletedPhotoRelPaths On-device relative paths of photo records deleted under [PhotoDeletionPolicy.DELETE].
	 * @property widgetSnapshot Refreshed widget snapshot reflecting the deletion.
	 */
	data class Deleted(
		val sessionId: String,
		val reversalDelta: Int,
		val newBalance: Int,
		val deletedPhotoRelPaths: List<String>,
		val widgetSnapshot: WidgetSnapshot,
	) : DeleteSessionResult

	/**
	 * No active session was found for the requested identifier.
	 *
	 * @property sessionId Identifier that did not match any active session.
	 */
	data class NotFound(val sessionId: String) : DeleteSessionResult
}

/**
 * Safely soft-deletes a workout session and its blocks in a single atomic transaction while preserving
 * unlocked evolution stages, cosmetic unlocks, and weekly bonuses, clamping stamp reversals at insert time,
 * restoring Muscle Memory return counters, dismissing external health UUIDs, and applying photo policy.
 */
@ObjCName(name = "CPYDeleteSessionUseCase", swiftName = "CPYDeleteSessionUseCase", exact = true)
class DeleteSessionUseCase(
	private val executor: SerialDatabaseExecutor,
	private val widgetSnapshotBuilder: BuildWidgetSnapshotUseCase,
	private val economyEngine: EconomyAndPauseEngine = DefaultEconomyAndPauseEngine(),
	private val economyConfig: EconomyConfig = EconomyConfig(),
	private val changeBus: DomainChangeBus = DomainChangeBus(),
	private val widgetSnapshotHook: WidgetSnapshotHook = WidgetSnapshotHook {},
) {
	/** Executes safe session deletion synchronously on [executor]. */
	fun execute(request: DeleteSessionRequest): DeleteSessionResult {
		val result =
			executor.transaction { db ->
				deleteInTransaction(db, request)
			}

		if (result is DeleteSessionResult.Deleted) {
			changeBus.publish(
				DomainChangeEvent.SessionDeleted(
					sessionId = result.sessionId,
					balance = result.newBalance,
				),
			)
			changeBus.publish(DomainChangeEvent.WidgetSnapshotUpdated(result.widgetSnapshot))
			widgetSnapshotHook.onSnapshotUpdated(result.widgetSnapshot)
		}
		return result
	}

	private fun deleteInTransaction(db: CapyClubDatabase, request: DeleteSessionRequest): DeleteSessionResult {
		val session =
			db.sessionsQueries.selectSessionById(request.sessionId).executeAsOneOrNull()
				?: return DeleteSessionResult.NotFound(request.sessionId)

		db.sessionsQueries.softDeleteSession(deletedAt = request.nowEpochMs, id = request.sessionId)
		db.sessionBlocksQueries.softDeleteBlocksForSession(deletedAt = request.nowEpochMs, sessionId = request.sessionId)

		val profile = db.userProfileQueries.selectProfile().executeAsOneOrNull()
		val currentBalance = db.currentStampBalance()
		val rawSessionLedger = db.stampLedgerQueries.selectLedgerForSession(request.sessionId).executeAsList()
		val sessionEntries = rawSessionLedger.mapNotNull { it.toDomainEntry() }
		val weekKeyIso = rawSessionLedger.firstOrNull { it.week_key_iso != null }?.week_key_iso

		val recalculation =
			economyEngine.calculateSessionDeletion(
				sessionLedgerEntries = sessionEntries,
				currentBalance = currentBalance,
				currentReturnBonusRemaining = profile?.return_bonus_remaining?.toInt() ?: 0,
				config = economyConfig,
			)

		recalculation.reversalEntries.forEachIndexed { index, reversal ->
			db.stampLedgerQueries.appendLedgerEntry(
				id = "${request.sessionId}:REV:$index:${reversal.reason.name}",
				delta = reversal.delta.toLong(),
				reason = reversal.reason.name,
				reference_session_id = request.sessionId,
				week_key_iso = weekKeyIso,
				created_at_epoch_ms = request.nowEpochMs,
			)
		}

		if (profile != null && recalculation.updatedReturnBonusRemaining.toLong() != profile.return_bonus_remaining) {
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
				return_bonus_remaining = recalculation.updatedReturnBonusRemaining.toLong(),
				pro_card_dismissed_at_epoch_ms = profile.pro_card_dismissed_at_epoch_ms,
				pro_expired_banner_pending = profile.pro_expired_banner_pending,
				last_path_switch_epoch_ms = profile.last_path_switch_epoch_ms,
				courtesy_switch_expires_epoch_ms = profile.courtesy_switch_expires_epoch_ms,
				updated_at = request.nowEpochMs,
			)
		}

		session.external_health_uuid?.let { externalUuid ->
			db.dismissedHealthSamplesQueries.insertDismissed(
				external_uuid = externalUuid,
				dismissed_at_epoch_ms = request.nowEpochMs,
			)
		}

		val deletedPhotoRelPaths =
			when (request.photoPolicy) {
				PhotoDeletionPolicy.KEEP_ON_DATE -> {
					db.checkinPhotosQueries.detachPhotoFromSession(request.sessionId)
					emptyList()
				}
				PhotoDeletionPolicy.DELETE -> {
					val photos = db.checkinPhotosQueries.selectPhotosForSession(request.sessionId).executeAsList()
					photos.forEach { photo ->
						db.checkinPhotosQueries.deletePhoto(photo.id)
					}
					photos.map { it.local_photo_rel_path }
				}
			}

		val newBalance = db.currentStampBalance()
		val snapshot =
			widgetSnapshotBuilder.buildFromDatabase(
				db,
				BuildWidgetSnapshotRequest(
					tier = request.tier,
					nowEpochMs = request.nowEpochMs,
					tzOffsetMinutes = request.tzOffsetMinutes,
				),
			)

		return DeleteSessionResult.Deleted(
			sessionId = request.sessionId,
			reversalDelta = recalculation.reversalDelta,
			newBalance = newBalance,
			deletedPhotoRelPaths = deletedPhotoRelPaths,
			widgetSnapshot = snapshot,
		)
	}
}
