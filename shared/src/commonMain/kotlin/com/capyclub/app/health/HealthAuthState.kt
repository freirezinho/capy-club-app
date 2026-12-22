package com.capyclub.app.health

/**
 * Honest health authorization state.
 * On iOS, HealthKit hides whether read access was granted or denied; [PROMPT_COMPLETED] must never
 * be presented as "Sync Active!" until real samples are observed.
 */
enum class HealthAuthState {
	NOT_DETERMINED,
	PROMPT_COMPLETED,
	DENIED,
	UNAVAILABLE,
}
