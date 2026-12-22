package com.capyclub.app.monetization

import com.capyclub.app.model.SubscriptionTier

/**
 * Resolves the active [EntitlementState] from raw store entitlement records.
 *
 * Rules:
 * - Revoked records (`revocationEpochMs != null`) are excluded immediately.
 * - `LIFETIME` records never expire unless revoked.
 * - Grace-period records remain active even if `expirationEpochMs` is in the past.
 * - Active precedence is strictly `LIFETIME > ANNUAL > MONTHLY`.
 * - Ties within the same [PlanType] prefer non-expiring or latest `expirationEpochMs`.
 */
object EntitlementResolver {
	fun resolve(records: List<EntitlementRecord>, nowEpochMs: Long): EntitlementState {
		val active = records.filter { isActive(it, nowEpochMs) }
		val winner = active.maxWithOrNull(entitlementComparator) ?: return EntitlementState.FREE
		return EntitlementState(
			tier = SubscriptionTier.PRO,
			activePlan = winner.planType,
			expirationEpochMs = winner.expirationEpochMs,
		)
	}

	private fun isActive(record: EntitlementRecord, nowEpochMs: Long): Boolean {
		if (record.revocationEpochMs != null) return false
		if (record.planType == PlanType.LIFETIME) return true
		if (record.isInGracePeriod) return true
		val expiration = record.expirationEpochMs ?: return true
		return expiration > nowEpochMs
	}

	private val entitlementComparator = Comparator<EntitlementRecord> { a, b ->
		val precedenceDiff = a.planType.precedence.compareTo(b.planType.precedence)
		if (precedenceDiff != 0) return@Comparator precedenceDiff
		val aExpiry = a.expirationEpochMs ?: Long.MAX_VALUE
		val bExpiry = b.expirationEpochMs ?: Long.MAX_VALUE
		aExpiry.compareTo(bExpiry)
	}
}
