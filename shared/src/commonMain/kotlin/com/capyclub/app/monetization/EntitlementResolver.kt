package com.capyclub.app.monetization

import kotlin.native.ObjCName

/** Deterministic resolver that selects the winning active entitlement from raw records. */
@ObjCName(name = "CPYEntitlementResolver", swiftName = "CPYEntitlementResolver", exact = true)
object EntitlementResolver {
	/**
	 * Resolves the highest-priority active entitlement at [nowEpochMs] (Unix epoch milliseconds).
	 *
	 * Revoked records are excluded. Lifetime, grace-period, and non-expiring records remain active;
	 * expiring records require `expirationEpochMs > nowEpochMs`. Ties break by [PlanType.precedence]
	 * and then furthest expiration (`null` treated as unbounded).
	 */
	fun resolve(records: List<EntitlementRecord>, nowEpochMs: Long): EntitlementState {
		val active = records.filter { isActive(it, nowEpochMs) }
		val winner = active.maxWithOrNull(entitlementComparator) ?: return EntitlementState.Free
		return EntitlementState.Pro(
			plan = winner.planType,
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
