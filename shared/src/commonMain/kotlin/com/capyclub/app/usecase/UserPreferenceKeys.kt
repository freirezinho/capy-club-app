package com.capyclub.app.usecase

import com.capyclub.app.model.CosmeticCategory
import kotlin.native.ObjCName

/** Canonical keys persisted in `user_preference_kv` for user settings and equipped cosmetic slots. */
@ObjCName(name = "CPYUserPreferenceKeys", swiftName = "CPYUserPreferenceKeys", exact = true)
object UserPreferenceKeys {
	/** Companion display name. */
	const val MASCOT_NAME: String = "mascot_name"

	/** Configured weekly workout goal (`1..7`). */
	const val WEEKLY_GOAL: String = "weekly_goal"

	/** Currently equipped head cosmetic item ID. */
	const val EQUIPPED_HEAD_ID: String = "equipped_head_id"

	/** Currently equipped scene cosmetic item ID. */
	const val EQUIPPED_SCENE_ID: String = "equipped_scene_id"

	/** Currently equipped widget frame cosmetic item ID. */
	const val EQUIPPED_WIDGET_FRAME_ID: String = "equipped_widget_frame_id"

	/** Currently equipped share card theme cosmetic item ID. */
	const val EQUIPPED_CARD_THEME_ID: String = "equipped_card_theme_id"

	/** Most recently selected workout modality wire name. */
	const val LAST_MODALITY: String = "last_modality"

	/** Most recently selected rest timer duration in seconds. */
	const val LAST_REST_TIMER_SECONDS: String = "last_rest_timer_seconds"

	/** Returns the preference key storing the equipped cosmetic ID for [category]. */
	fun equippedSlotKey(category: CosmeticCategory): String = when (category) {
		CosmeticCategory.HEAD -> EQUIPPED_HEAD_ID
		CosmeticCategory.SCENE -> EQUIPPED_SCENE_ID
		CosmeticCategory.WIDGET_FRAME -> EQUIPPED_WIDGET_FRAME_ID
		CosmeticCategory.CARD_THEME -> EQUIPPED_CARD_THEME_ID
	}
}
