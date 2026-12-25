package com.capyclub.app.model

import kotlin.native.ObjCName

@ObjCName(name = "CPYSubscriptionTier", swiftName = "CPYSubscriptionTier", exact = true)
enum class SubscriptionTier {
	FREE,
	PRO,
}
