package com.capyclub.app.model

import com.capyclub.app.MoodState
import kotlin.native.ObjCName

/**
 * Precomputed companion and weekly rhythm snapshot serialized for home-screen widgets.
 *
 * @property isOnboarded Whether the user has completed initial onboarding.
 * @property mascotName Display name of the user's companion.
 * @property stageId Identifier of the currently unlocked evolution node (for example `"1"`, `"2"`, `"3A"`).
 * @property moodState Companion mood state evaluated at snapshot generation time.
 * @property weeklyCompleted Count of distinct active calendar days logged in the current week.
 * @property weeklyGoal Configured weekly workout goal (`1..7`).
 * @property restedBonusReady Whether the weekly rested rhythm bonus is currently earned or ready.
 * @property restedBonusReadyAtEpochMs Future Unix epoch millisecond timestamp when a rest day confirms offline, or `null`.
 * @property tier Active subscription tier governing widget copy and entitlement display.
 * @property equippedHeadAsset Resolved visual asset for the equipped head cosmetic slot, or `null` when empty.
 * @property equippedSceneAsset Resolved visual asset for the equipped scene cosmetic slot, or `null` when empty.
 * @property equippedWidgetFrameAsset Resolved visual asset for the equipped widget frame slot, or `null` when empty.
 * @property glowExpiresAtEpochMs Unix epoch millisecond timestamp when the 2-hour post-workout glow expires, or `null`.
 * @property day4TransitionEpochMs Unix epoch millisecond timestamp when mood transitions to `CHILLING`, or `0L` if no workout exists.
 * @property day14TransitionEpochMs Unix epoch millisecond timestamp when mood transitions to `COZY`, or `0L` if no workout exists.
 * @property nextMidnightEpochMs Unix epoch millisecond timestamp of the next local calendar midnight.
 * @property nextWeekStartEpochMs Unix epoch millisecond timestamp of the next local week rollover boundary.
 */
@ObjCName(name = "CPYWidgetSnapshot", swiftName = "CPYWidgetSnapshot", exact = true)
data class WidgetSnapshot(
	val isOnboarded: Boolean,
	val mascotName: String,
	val stageId: String,
	val moodState: MoodState,
	val weeklyCompleted: Int,
	val weeklyGoal: Int,
	val restedBonusReady: Boolean,
	val restedBonusReadyAtEpochMs: Long?,
	val tier: SubscriptionTier,
	val equippedHeadAsset: CosmeticAssetRef?,
	val equippedSceneAsset: CosmeticAssetRef?,
	val equippedWidgetFrameAsset: CosmeticAssetRef?,
	val glowExpiresAtEpochMs: Long?,
	val day4TransitionEpochMs: Long,
	val day14TransitionEpochMs: Long,
	val nextMidnightEpochMs: Long,
	val nextWeekStartEpochMs: Long,
)
