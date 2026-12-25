package com.capyclub.app.model

import kotlin.native.ObjCName

/** Training path affinity used to classify workout modalities and evolution branches. */
@ObjCName(name = "CPYPathAffinity", swiftName = "CPYPathAffinity", exact = true)
enum class PathAffinity {
	STRENGTH,
	AGILITY,
	NEUTRAL,
}

/**
 * Supported workout modalities and their default affinity for evolution branch inference.
 *
 * @property inferredAffinity Path affinity contributed by a full session of this modality.
 */
@ObjCName(name = "CPYWorkoutModality", swiftName = "CPYWorkoutModality", exact = true)
enum class WorkoutModality(val inferredAffinity: PathAffinity) {
	WEIGHTLIFTING(PathAffinity.STRENGTH),
	CALISTHENICS(PathAffinity.STRENGTH),
	CROSS_TRAINING(PathAffinity.STRENGTH),
	RUNNING(PathAffinity.AGILITY),
	WALKING(PathAffinity.AGILITY),
	CYCLING(PathAffinity.AGILITY),
	SWIMMING(PathAffinity.AGILITY),
	YOGA(PathAffinity.AGILITY),
	PILATES(PathAffinity.AGILITY),
	MOBILITY(PathAffinity.NEUTRAL),
	OTHER(PathAffinity.NEUTRAL),
	;

	companion object {
		/**
		 * Parses a wire or persistence modality name into a [WorkoutModality],
		 * falling back to [OTHER] when [raw] does not match a known entry.
		 */
		fun fromWireName(raw: String): WorkoutModality {
			val normalized = raw.trim().uppercase()
			return entries.firstOrNull { it.name == normalized } ?: OTHER
		}
	}
}
