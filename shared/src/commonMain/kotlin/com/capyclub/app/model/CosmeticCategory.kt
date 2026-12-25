package com.capyclub.app.model

import kotlin.native.ObjCName

@ObjCName(name = "CPYCosmeticCategory", swiftName = "CPYCosmeticCategory", exact = true)
enum class CosmeticCategory {
	HEAD,
	SCENE,
	WIDGET_FRAME,
	CARD_THEME,
}
