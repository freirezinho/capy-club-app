package com.capyclub.app.health

import kotlin.native.ObjCName

/**
 * Honest health authorization state.
 * On iOS, HealthKit hides whether read access was granted or denied; [PROMPT_COMPLETED] must never
 * be presented as "Sync Active!" until real samples are observed.
 */
@ObjCName(name = "CPYHealthAuthState", swiftName = "CPYHealthAuthState", exact = true)
enum class HealthAuthState {
	/** Authorization prompt has not been presented yet, or status could not be determined. */
	NOT_DETERMINED,

	/** Authorization prompt completed; read access remains opaque on iOS until samples arrive. */
	PROMPT_COMPLETED,

	/** Access was explicitly denied or the authorization request failed. */
	DENIED,

	/** Platform health data store is unavailable on this device. */
	UNAVAILABLE,
}
