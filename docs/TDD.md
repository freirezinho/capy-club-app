# Technical Design Document — CapyClub

## 1. Introduction

### 1.1 Context

**CapyClub** is a local-first mobile fitness gamification application built around an affective, zero-cognitive-load mascot—a capybara—that reflects the user's self-care and workout consistency without social competition, public leaderboards, or guilt-inducing daily streaks.

- **Problem & Positioning:** Existing fitness apps either cater to enthusiasts with high-friction technical logging (sets, reps, loads) or rely on competitive/RPG mechanics that alienate mass-market non-gamers (ages 18–45) and returning beginners. CapyClub replaces pressure with empathy and humor: the capybara's earned physical form never regresses, and rest is treated as an explicit part of the weekly rhythm.
- **Core Mechanics & Decoupled Economy:**
  - **Physical Evolution:** Progresses strictly by integer workout count from 0 to 400 accumulated workouts across 8 stages, branching at Stage 3 (12 workouts) into **Strength** (*Força*) and **Agility** (*Definição*).
  - **Mood & Pause States:** Separated from permanent physical stage—short pauses (1–3 days) arm a Rested Rhythm Bonus, medium pauses (4–13 days) shift the mascot to *Chilling* (*De boa*), and long pauses (14+ days) shift it to *Cozy/Onsen* (*Cobertor/Onsen*) with a return bonus.
  - **Club Stamps (*Selos do Clube*):** A separate shop currency earned via workouts (capped at 2 base payouts/day) and weekly Rested Rhythm completion (normalized to 100 stamps/week), tracked in a local append-only SQLite ledger.
- **Input & Platform Strategy:**
  - Users without a smartwatch are first-class citizens via in-app **Training Sessions** (active/rest interval timer), phone steps, 2-tap retroactive logging, private on-device check-in photos, and passive sync (`Apple Health` / `Health Connect`).
  - **v0.9 MVP (Dec 19–31 sprint)** prioritizes iOS first (to avoid Google Play's 14-day closed testing delay) with **no custom backend and no user accounts**. It ships with Stages 1, 2, 3A, and 3B, a `WidgetKit` Home Screen widget (Small & Medium), 12–15 cosmetic items across 4 tabs, 9:16 shareable cards, and monetization via StoreKit 2 / RevenueCat / Adapty.
  - **Post-Launch Roadmap:** Native backup via `iCloud / CloudKit` (v1.0.1), Stages 4A/4B and Coats (v1.1), passive watch companions (`watchOS` v1.1, `Wear OS` post-Android), and structured routine/set-rep-load logging (v1.2–v2.0).

### 1.2 Objective

The objective of this Technical Design Document is to define the client-side architecture, data models, deterministic state engines, and OS integration boundaries required to ship **CapyClub v0.9** within the 12-day release window while keeping the foundation cleanly extensible for **v1.0.1–v2.0**.

---

## 2. Infrastructure

### 2.1 Platform & Runtime Topology

CapyClub is designed as a **100% local-first, zero-backend** mobile application across **iOS** (v0.9 launch priority) and **Android** (post-launch), sharing all business logic through a single cross-platform core.

| Layer | iOS (v0.9+) | Android (Post-Launch) | Shared? |
| :--- | :--- | :--- | :--- |
| **UI & Navigation** | `UIKit` + **VIP (with Router)** | `Jetpack Compose` + **MVVM + Clean** | Platform-native |
| **Home Screen Widget & Live Activity** | `WidgetKit` & `ActivityKit` (SwiftUI leaf views only) | `Jetpack Glance` & Ongoing Notification | Platform-native |
| **Shared Business Core** | **Kotlin Multiplatform (KMP)** `XCFramework` | **Kotlin Multiplatform (KMP)** AAR / Module | **100% Shared** |
| **Local Persistence** | `SQLite` (via `SQLDelight` in KMP) | `SQLite` (via `SQLDelight` in KMP) | **100% Shared** |
| **Health Sync** | `HealthKit` adapter | `Health Connect` adapter | Behind shared port |
| **Monetization** | `StoreKit 2` adapter (swappable) | `Google Play Billing` adapter (swappable) | Behind shared port |
| **Watch Companion (v1.1+)** | `watchOS` (`WatchConnectivity`) | `Wear OS` (`Wearable DataClient`) | Snapshot-driven |

Although `UIKit` powers the entire iOS application, Apple's `WidgetKit` and `ActivityKit` (Live Activities) strictly require `SwiftUI` for extension/lock-screen views. To avoid duplicating any business logic between `UIKit` and `SwiftUI`, `WidgetKit` and `ActivityKit` act purely as stateless rendering leaves: they read a pre-computed snapshot or live session state without linking or invoking domain logic directly.

Business logic—including evolution progression, Stage 3 style inference, the Club Stamps ledger, pause state transitions, and workout deduplication—lives inside a **Kotlin Multiplatform (KMP)** shared library. On iOS, this compiles into an `XCFramework` (with **SKIE** for clean Swift enum/sealed-type bridging) consumed by VIP Interactors; on Android, it compiles directly as a native Kotlin/JVM library consumed by `Compose` ViewModels / Use Cases. To avoid Swift-implemented Kotlin `suspend`/`Flow` protocol friction, the KMP core is **strictly synchronous and pure** (no `suspend` functions or `Flow`s exported to Swift): async OS adapters (`HealthKit`, `StoreKit 2`, `WidgetKit`, `ActivityKit`, `AnalyticsProvider`) are defined as **platform-native interfaces** (Swift protocols on iOS, Kotlin interfaces on Android) and pass plain value DTOs into synchronous KMP use cases. (*Swift for Android* is evaluated against KMP in **Section 4: Alternatives Considered**.)

### 2.2 Local Storage, File Protection & Privacy Boundaries

Because CapyClub v0.9 operates without user accounts or a remote database, on-device storage is partitioned into three distinct trust and lifecycle boundaries:

1. **Primary Relational Store (`SQLite` via `SQLDelight`):**
   - Configured with **WAL mode** (`PRAGMA journal_mode = WAL`), `PRAGMA busy_timeout = 5000`, and executed strictly on a **serial background database executor** (never on the UIKit/Compose main thread), preventing main-thread I/O stalls and `SQLITE_BUSY` errors during concurrent `Transaction.updates` or `HealthKit` syncs.
   - Stores all workout sessions (`sessions`, `session_blocks`), the append-only `stamp_ledger`, user preferences, unlocked cosmetics, and `dismissed_health_samples` UUIDs.
   - Located in the app's private Application Support directory, with stable UUID primary keys, `updated_at` timestamps, and `deleted_at` soft-delete tombstones. This structure allows a future `SyncProvider` port to plug in **iCloud / CloudKit** (`CKSyncEngine` in v1.0.1), **Google Drive** (`appDataFolder` delta/snapshot sync on Android), or a **custom backend** without migrating the local schema. Because `stamp_ledger` is append-only, ledger rows merge conflict-free by UUID union.
2. **App Group Shared Snapshot Container (iOS) / Internal Snapshot Store (Android):**
   - On iOS, a lightweight JSON snapshot (`widget_snapshot.json`) is written atomically to the App Group container using `NSFileProtectionCompleteUntilFirstUserAuthentication`. This ensures `WidgetKit` can read and render the mascot immediately after an overnight device reboot before the user unlocks the phone, while still keeping data encrypted at rest when powered off.
   - No sensitive workout notes or private photos are ever written to the App Group container.
3. **Private Check-In Photo Store:**
   - Check-in photos are saved strictly inside the app's private sandboxed directory (`Documents/private_checkins/`), referenced by relative path from the workout session.
   - Photos are excluded from `WidgetKit` snapshots and 9:16 shareable card exports, preserving the PRD's *"Private · On this device only"* guarantee.

### 2.3 Build, Distribution & Third-Party Boundaries

- **Zero Custom Backend in v0.9:** There are no API servers, authentication tokens, or cloud databases in the launch critical path.
- **Pluggable Monetization Boundary:** StoreKit 2 (iOS) and Google Play Billing (Android) sit behind a unified `SubscriptionProvider` adapter interface inside the application boundary. Swapping to **RevenueCat**, **Adapty**, or a **custom backend** later requires only implementing a new adapter without modifying domain engines or UI ViewModels.
- **Release & Store Constraints:**
  - **iOS (v0.9):** Xcode workspace with two primary targets (`CapyClubApp` in `UIKit`, `CapyClubWidgetExtension` in `WidgetKit`), plus a future `CapyClubWatchExtension` target (v1.1).
  - **Android (Post-Launch):** Gradle multi-module build (`app`, `widget`, shared `kmp-core`, and future `wear` module), accommodating Google Play's 14-day closed testing requirement separately from the Dec 19–31 iOS sprint.

---

## 3. Design

### 3.1 Overview

CapyClub follows a **Ports & Adapters (Hexagonal) Architecture** paired with **VIP (with Router)** on iOS (`UIKit`) and **MVVM + Clean** on Android (`Jetpack Compose`). All product rules reside in the shared KMP core, while OS frameworks (`UIKit`, `WidgetKit`, `ActivityKit`, `HealthKit`, `StoreKit 2`, `Jetpack Compose`, `Health Connect`, `Play Billing`) live at the outer edges behind explicit contracts.

```mermaid
flowchart TB
    subgraph Presentation["Presentation Layer (Platform-Native)"]
        IOS_UI["iOS: UIKit VIP (View / Interactor / Presenter / Router)"]
        AND_UI["Android: Compose MVVM + Clean (View / ViewModel)"]
        WIDGET["Widgets & Live Session: WidgetKit + ActivityKit / Glance"]
    end

    subgraph AppPorts["App-Layer Async OS Adapters (Swift / Kotlin)"]
        HEALTH["HealthKit / Health Connect Adapter"]
        SUB["SubscriptionProvider Adapter\n(StoreKit 2 / Play Billing / RevenueCat / Backend)"]
        SNAP["WidgetSnapshotPublisher & LiveSessionPublisher"]
        NOTIF["NotificationScheduler & AnalyticsProvider\n(TelemetryDeck / GA4 / NoOp)"]
        EVENTS["DomainChangeEvent Publisher"]
    end

    subgraph Core["Shared Core (Synchronous KMP)"]
        UC["Sync Application Use Cases (on Serial DB Executor)"]
        subgraph Domain["Pure Domain Engines"]
            EVO["Evolution & Inference Engine"]
            ECO["Economy & Append-Only Ledger"]
            PAUSE["Pause & Mood State Machine"]
            ING["Ingestion & Deduplication"]
        end
        REPO["Sync Persistence Ports (SQLDelight)"]
    end

    IOS_UI --> AppPorts
    IOS_UI --> UC
    AND_UI --> AppPorts
    AND_UI --> UC
    EVENTS -.notifies.-> IOS_UI
    EVENTS -.notifies.-> AND_UI
    UC --> Domain
    UC --> REPO
    UC -.triggers.-> EVENTS
    SNAP --> WIDGET
```

The dependency rule flows strictly **inward**: iOS VIP Interactors and Android ViewModels orchestrate async OS adapters (`AppPorts`) and dispatch synchronous Application Use Cases in the KMP core on the serial database executor. On iOS, the VIP **Router** handles scene assembly and navigation, the **Presenter** formats shared domain outputs into UIKit display models, and the **View** (`UIViewController`) handles layout, haptics, and `Reduce Motion` animations.

**Reactive UI Updates on Background Mutations:** Because KMP write use cases are strictly synchronous (no `SQLDelight` `Flow`s exported to Swift), any background mutation (`Transaction.updates` revoking Pro, foreground `HealthKit` sync, or `CloudKit` sync) emits a lightweight app-layer `DomainChangeEvent` after committing its SQLite transaction. Active VIP Interactors / ViewModels subscribe to `DomainChangeEvent` so open Home, Storefront, or Calendar screens refresh immediately without stale state.

At the app-layer boundary, async platform adapters (`HealthDataSource`, `SubscriptionProvider`, `WidgetSnapshotPublisher`, `LiveSessionPublisher`, `NotificationScheduler`, and `AnalyticsProvider`) handle OS/vendor I/O and pass plain DTOs into synchronous KMP use cases. Their exact contracts and invariants are detailed in **Section 3.2**.

#### End-to-End Sequence of Events (Core Workout & Widget Loop)

The sequence diagram below illustrates how a completed workout (from either an in-app Training Session or a Health Check-in Claim) flows through the system from user action to persistent storage, Club Receipt presentation, and Home Screen Widget update.

```mermaid
sequenceDiagram
    autonumber
    actor User
    participant VM as iOS VIP / Android VM
    participant UC as CompleteWorkoutUseCase (KMP)
    participant ING as Ingestion & Dedup
    participant EVO as Evolution Engine
    participant ECO as Stamp Ledger (SQLite)
    participant SNAP as WidgetSnapshotPublisher
    participant WK as WidgetKit Extension

    User->>VM: Tap "Finish Session" or "Claim"
    VM->>UC: execute(workoutInput) [sync on DB executor]
    UC->>ING: validateAndDeduplicate(workoutInput)
    ING-->>UC: ValidatedSession (or Duplicate/GuardReject)

    Note over UC,ECO: Single SQLite Transaction (WAL + Serial Executor)
    UC->>ECO: insertSession(session, blocks)
    UC->>EVO: evaluateProgression(derivedCount, recentModalities)
    EVO-->>UC: EvolutionResult(stage, milestoneReached?)
    UC->>ECO: appendStampDelta(base +10, netDailyCap=2, restedBonus?)
    ECO-->>UC: ClubReceipt(stampsEarned, newBalance, milestone)

    UC-->>VM: CompleteWorkoutResult(receipt, widgetSnapshot, endLiveSession)
    VM->>SNAP: publish(widgetSnapshot) + reloadAllTimelines()
    SNAP->>WK: Write App Group JSON
    VM-->>User: Show Club Receipt (+ Private Photo, Share Card, Milestone Handoff)
```

When the user finishes a Training Session or claims pending `HealthKit` workouts, the iOS VIP Interactor (or Android ViewModel) invokes the synchronous `CompleteWorkoutUseCase` on the serial background database executor. First, the ingestion layer enforces guards (rejecting Training Sessions under 2 minutes, filtering auto-detected walks under 10 minutes, and deduplicating against existing timed sessions within ±30 minutes). Next, inside a single atomic SQLite transaction, the core inserts the `Session -> Blocks` records, updates the progression state (triggering Stage 2 at 3 workouts or Stage 3 style inference at 12 workouts), and appends earned Club Stamps to `stamp_ledger` (respecting the 2-session/day net active cap). Rather than calling async OS APIs from inside KMP, `CompleteWorkoutUseCase` returns `CompleteWorkoutResult(receipt, widgetSnapshot, endLiveSession)`—and the Swift Interactor / Android ViewModel executes the async side effects (`LiveSessionPublisher.endSession()`, `WidgetSnapshotPublisher.publish()`, and `reloadAllTimelines()`) before presenting the `ClubReceipt` (with optional 5-second `Undo`, private photo attachment, or Stage Evolution transition).

---

### 3.2 Detailed Design

#### 3.2.1 Data Model & Storage

All persistent state lives in a local `SQLite` database managed by `SQLDelight` inside the shared KMP core. The schema is designed around three core invariants: (1) an extensible `Session -> Blocks` hierarchy that supports v0.9 interval timers and v2.0 sets/reps/loads without table rewrites, (2) an append-only `stamp_ledger` that prevents balance drift or negative debt, and (3) sync-ready UUID keys with soft-delete tombstones (`deleted_at`) for future `CloudKit`, `Google Drive`, or custom backend sync.

```mermaid
erDiagram
    USER_PROFILE ||--o{ SESSIONS : logs
    SESSIONS ||--o{ SESSION_BLOCKS : contains
    SESSIONS |o--o| CHECKIN_PHOTOS : attaches
    USER_PROFILE ||--o{ STAMP_LEDGER : accrues
    USER_PROFILE ||--o{ COSMETIC_UNLOCKS : owns

    USER_PROFILE {
        text id PK
        int onboarded_at_epoch_ms
        text onboarded_date_iso
        int week_start_day
        int pending_week_start_day
        int unlocked_stage_number
        text unlocked_node_id
        text active_path
        int stage3_banner_deferred
        int guard_36_plus_shown
        int return_bonus_remaining
        int pro_card_dismissed_at_epoch_ms
        int pro_expired_banner_pending
        int last_path_switch_epoch_ms
        int courtesy_switch_expires_epoch_ms
        int updated_at
    }

    USER_PREFERENCE_KV {
        text key PK
        text value
        int updated_at
    }

    ACTIVE_SESSION_CHECKPOINT {
        text session_id PK
        text modality
        text current_phase
        int started_at_epoch_ms
        int phase_started_at_epoch_ms
        int target_rest_seconds
        text completed_blocks_json
        int updated_at
    }

    SESSIONS {
        text id PK
        text source
        text modality
        int is_minimum_day
        int started_at_epoch_ms
        int ended_at_epoch_ms
        int duration_seconds
        int active_seconds
        int rest_seconds
        text external_health_uuid
        text calendar_date_iso
        int updated_at
        int deleted_at
    }

    SESSION_BLOCKS {
        text id PK
        text session_id FK
        int sort_order
        text phase_type
        int duration_seconds
        text block_label
        text sets_reps_json
        int updated_at
        int deleted_at
    }

    CHECKIN_PHOTOS {
        text id PK
        text session_id FK
        text calendar_date_iso
        text local_photo_rel_path
        int created_at_epoch_ms
    }

    STAMP_LEDGER {
        text id PK
        int delta
        text reason
        text reference_session_id
        text week_key_iso
        int created_at_epoch_ms
    }

    COSMETIC_UNLOCKS {
        text item_id PK
        text category
        text unlock_source
        int unlocked_at_epoch_ms
        int updated_at
    }

    DISMISSED_HEALTH_SAMPLES {
        text external_uuid PK
        int dismissed_at_epoch_ms
    }

    SYNC_METADATA {
        text entity_key PK
        text record_change_tag
        int pending_upload
        int last_synced_epoch_ms
    }
```

- **`USER_PROFILE` & `USER_PREFERENCE_KV`:** `USER_PROFILE` uses a deterministic singleton `id = "DEFAULT_PROFILE"` (preventing duplicate profile rows across devices on first CloudKit sync). It stores structural/progression state (`onboarded_at_epoch_ms`, `onboarded_date_iso`, `unlocked_stage_number`, `unlocked_node_id`, `active_path`, `stage3_banner_deferred`, `guard_36_plus_shown`, `return_bonus_remaining`, `pro_expired_banner_pending`, and path-switch timestamps). Neither `total_workouts_logged` nor `last_workout_epoch_ms` is cached: both derive directly from `SESSIONS` (`COUNT(*)` and `MAX(ended_at_epoch_ms)` where `deleted_at IS NULL`). Changing `week_start_day` in Settings queues `pending_week_start_day` to take effect at the **next week boundary**, preventing overlapping `week_key_iso` windows from double-firing `RESTED_BONUS`.
- **`USER_PREFERENCE_KV` (Per-Field LWW):** Stores all user-editable preferences and equipped cosmetic slots (`mascot_name`, `weekly_goal`, `equipped_head_id`, `equipped_scene_id`, `equipped_widget_frame_id`, `equipped_card_theme_id`, `last_modality`, `last_rest_timer_seconds`) as `(key, value, updated_at)` rows so v1.0.1 `CloudKit` sync merges each preference independently by `updated_at` LWW—while `USER_PROFILE.unlocked_stage_number` merges monotonically via `max()`. Purely device-local UI flags (such as last sync timestamp) remain in `UserDefaults` / `SharedPreferences`.
- **`ACTIVE_SESSION_CHECKPOINT`:** Persists an in-progress *Train Together* session immediately on start and on every `Rest` / `Next Block` toggle. Durations are computed from wall-clock deltas (`now - phase_started_at_epoch_ms`) so iOS app suspension or OS process termination never loses workout progress.
- **`SESSIONS` & `SESSION_BLOCKS` (`Session -> Blocks`):** In v0.9, `SESSIONS` records the workout `source` (`TIMER`, `TWO_TAP`, `HEALTH_SYNC`, `STEPS_MIN_DAY`), `modality`, `is_minimum_day`, total/active/rest durations, and `external_health_uuid`. `SESSION_BLOCKS` records each active or rest/breathing interval (`phase_type`, `duration_seconds`), with nullable `block_label` and `sets_reps_json` reserved for v1.2–v2.0.
- **`CHECKIN_PHOTOS` & Private Photo Storage:** Decoupling `CHECKIN_PHOTOS` (with nullable `session_id` and `calendar_date_iso`) from `SESSIONS` resolves the PRD §6.7 deletion edge case cleanly: when deleting the only session on a day with a photo, the user can keep the photo linked to `calendar_date_iso` or delete it. `CHECKIN_PHOTOS` is **strictly on-device only and never synced** to `CloudKit` or external storage. Photos live in `Documents/private_checkins/<photo_id>.jpg` and are never copied to the App Group container or exposed to `WidgetKit` / `Live Activities` / 9:16 share cards.
- **`COSMETIC_UNLOCKS`:** Stores **only permanently owned cosmetics** (defaults + Club Stamp purchases), completely separated from the equipped slots in `USER_PREFERENCE_KV`. On Pro expiration, any equipped slot item not present in `COSMETIC_UNLOCKS` reverts to its default.
- **`STAMP_LEDGER` (Append-Only):** Club Stamp balance is always derived via `MAX(0, COALESCE(SUM(delta), 0))` (read-time floor protects against negative totals after offline multi-device merges) **and** reversals are clamped at insert time (`reversal = -min(sessionTotalStamps, currentBalance)`). `STAMP_LEDGER.reason` distinguishes `BASE_WORKOUT`, `MUSCLE_MEMORY_TRIGGER` (workout that initiated `0 -> 3 -> 2`), `MUSCLE_MEMORY_BONUS` (workouts that consumed `2 -> 1` or `1 -> 0`), and `RESTED_RHYTHM_BONUS`. Singleton weekly events use a deterministic primary key (`"RESTED_BONUS:<week_key_iso>"`) so `CloudKit` UUID-union merges (`INSERT OR IGNORE`) never fail a constraint.
- **`DISMISSED_HEALTH_SAMPLES` & `SYNC_METADATA`:** `DISMISSED_HEALTH_SAMPLES` persists dismissed `HealthKit` / `Health Connect` UUIDs and synthetic daily step dismissals (`"STEPS:<dateIso>"`). `SYNC_METADATA` reserves `record_change_tag` and `pending_upload` dirty-tracking for v1.0.1 `CKSyncEngine`.

---

#### 3.2.2 Core Domain Engines

##### A. Ingestion & Deduplication Engine

The Ingestion Engine normalizes three entry paths—in-app *Train Together* (`WorkoutSession`), 2-tap retroactive logging, and passive health sync (`ExternalWorkout`)—into validated `SESSIONS` records.

```kotlin
interface WorkoutIngestionEngine {
    fun ingestSyncTrainingSession(input: SyncTrainingSessionInput): IngestionResult
    fun ingestRetroactiveTrainingSession(modality: WorkoutModality, todayIso: String): IngestionResult
    fun ingestDailySteps(stepsCount: Int, todayIso: String): StepsIngestionOutcome
    fun filterPendingExternal(samples: List<ExternalWorkout>): List<ExternalWorkout>
    fun ingestExternalTrainingSessionBatch(
        items: List<ExternalClaimItem>,
        dismissedUuids: List<String>
    ): BatchClaimResult
}

sealed interface IngestionResult {
    data class Accepted(val sessionId: String, val receipt: ClubReceipt) : IngestionResult
    data class Rejected(val reason: RejectionReason) : IngestionResult
}

enum class RejectionReason {
    DURATION_UNDER_TWO_MINUTES,
    DUPLICATE_WITHIN_WINDOW,
    RETROACTIVE_OUTSIDE_TODAY
}
```

For **Train Together** sessions, any session under `120 seconds` is rejected (`DURATION_UNDER_TWO_MINUTES`) so accidental taps do not pollute evolution or stamps. If the user forgets to stop a session timer, an adaptive recovery guard caps the recorded duration using `clamp(2.0 * rollingMedianDuration, min = 60m, max = 180m)` (defaulting to `90m` when fewer than 3 historical sessions exist, and excluding previously capped outliers from the median).

For **2-Tap Retroactive Logging** (*"I trained today"*), logging is strictly scoped to **today only** (`RETROACTIVE_OUTSIDE_TODAY` if `dateIso != todayIso`), matching the PRD's anti-backfill rule for v0.9.

For **Phone Steps Input** (non-watch users), `ingestDailySteps` evaluates steps fetched from `HealthKit` / `Health Connect`—or from `CMPedometer` (iOS) / `Sensor.TYPE_STEP_COUNTER` (Android, with `ACTIVITY_RECOGNITION` permission and reboot-offset persistence) as a fallback when health permissions are denied—and surfaces a Minimum Day check-in prompt in **Tier 2b of the Home Priority Card Slot** (displayed only when no `HEALTH_SYNC` sample is pending) once the configurable daily step threshold (e.g., `>= 3,000` steps) is reached without an already logged session that day. Dismissing the prompt persists a synthetic key `"STEPS:<dateIso>"` in `DISMISSED_HEALTH_SAMPLES`.

For **Passive Health Sync**, `HealthKitAdapter` / `HealthConnectAdapter` use anchored queries (`HKAnchoredObjectQuery` / `ChangesToken`) or a rolling 7-day lookback window clamped to `>= USER_PROFILE.onboarded_at_epoch_ms`—ensuring delayed wearable writes (e.g., Apple Watch, Garmin, Samsung Health) are never missed while Day 1 users are never flooded with pre-install history. `filterPendingExternal` drops any sample whose `externalUuid` exists in `DISMISSED_HEALTH_SAMPLES` or `SESSIONS.external_health_uuid`, drops auto-detected walks shorter than `10 minutes`, and suppresses any sample whose `[startEpochMs, endEpochMs]` overlaps within **±30 minutes** of an existing timed session (`TIMER` or `HEALTH_SYNC`). `TWO_TAP` and `STEPS_MIN_DAY` sessions record `started_at_epoch_ms = ended_at_epoch_ms` at log time and are excluded from ±30m interval overlap. When claiming a multi-session batch, the user can override individual modalities or dismiss items (`×`) into `DISMISSED_HEALTH_SAMPLES`; tapping `+ Add Private Photo` on a multi-session batch receipt attaches the photo to the **most recent session** in the claimed batch.

##### B. Evolution & Stage 3 Style Inference Engine

Progression is strictly driven by integer workout counts (`0, 3, 12, 36, 75, 150, 260, 400`), with Stage 3 branching into `Strength` (`3A`) or `Agility` (`3B`) based on the user's first 12 workouts.

```kotlin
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
    OTHER(PathAffinity.NEUTRAL)
}

enum class PathAffinity { STRENGTH, AGILITY, NEUTRAL }

data class EvolutionNode(
    val nodeId: String,                 // e.g., "1", "2", "3A", "3B", "6A_POWER"
    val parentNodeId: String?,          // Forms a linked chain back to root "1"
    val stageNumber: Int,
    val pathTag: String?,               // e.g., null, "STRENGTH", "AGILITY"
    val requiredWorkouts: Int,
    val childNodeIds: List<String>      // 0 = max, 1 = linear, 2+ = branch point
)

data class EvolutionConfig(
    val rootNodeId: String = "1",
    val nodes: Map<String, EvolutionNode>,
    val recentWindowSize: Int = 6,
    val recentWeightMultiplier: Double = 1.5
)

interface EvolutionEngine {
    fun evaluateAfterLog(
        currentState: UserProfileState,
        recentSessions: List<SessionSummary>,
        config: EvolutionConfig
    ): EvolutionOutcome

    fun inferEvolutionPath(
        candidateNodes: List<EvolutionNode>,
        sessions: List<SessionSummary>,
        config: EvolutionConfig
    ): StyleInferenceResult

    fun canSwitchPath(currentState: UserProfileState, tier: SubscriptionTier, nowEpochMs: Long): SwitchEligibility
}

data class StyleInferenceResult(
    val selectedNodeId: String,
    val scoresByNodeId: Map<String, Double>,
    val isTieOrNeutralFallback: Boolean
)
```

Instead of a single hardcoded `branchAtStage` scalar, `EvolutionConfig` models the evolution tree as a graph of `EvolutionNode`s where each user's unlocked progression forms a **linked list** (via `parentNodeId` back to `"1"`). When the derived workout count (`COUNT(*) FROM SESSIONS WHERE deleted_at IS NULL`) crosses `>= childNode.requiredWorkouts` (using `>=` so multi-session batch claims never skip milestones) **and `childNode.stageNumber > currentState.unlockedStageNumber`** (preventing an already-celebrated milestone from re-triggering if a user deletes workout #12 and logs another):
- If the current node has **1 child** (e.g., `1 -> 2`, or `3A -> 4A`), progression is linear.
- If the current node has **2+ children** (e.g., `2 -> [3A, 3B]`, or future path-specific sub-branches mapped to a top-level `active_path` family), `inferEvolutionPath` scores `candidateNodes` using the logged sessions' `WorkoutModality.inferredAffinity`—giving **the most recent `recentWindowSize` (6) workouts a `1.5×` weight** and treating `MOBILITY`, `OTHER`, and Minimum Day sessions (`is_minimum_day == 1`) as `NEUTRAL` (`0.0`). On iOS/Android, `HealthKitAdapter` / `HealthConnectAdapter` map native types (`HKWorkoutActivityType.traditionalStrengthTraining` / `functionalStrengthTraining` → `WEIGHTLIFTING`; `running` → `RUNNING`; `walking` → `WALKING`; `cycling` → `CYCLING`; `yoga` → `YOGA`; `pilates` → `PILATES`; `mindAndBody` / `flexibility` → `MOBILITY`; etc.) into `WorkoutModality`, with 1-tap override chips in the Batch Claim UI.

**Minimum Day Classification & Calendar Precedence:** A session sets `is_minimum_day = 1` when `modality == MOBILITY`, `source == STEPS_MIN_DAY`, or `modality == WALKING` with `duration_seconds <= 900` (`TIMER` ≤15m or `HEALTH_SYNC` 10–15m); `TWO_TAP` sets `is_minimum_day = 1` only for `MOBILITY`. In the Monthly Calendar grid, if a day has both a full workout and a Minimum Day session, the full active fill (`#C4522E`) takes visual precedence over the Minimum Day ring (`#E26D47`).

On an exact tie or all-neutral history, the engine applies a warm neutral fallback and surfaces the **24-hour courtesy switch**—which is a **one-time** switch within 24h of revealing Stage 3 and sets `last_path_switch_epoch_ms` (starting the 60-day cooldown for `SubscriptionTier.FREE`; switches remain instant and unlimited for `SubscriptionTier.PRO`).

**Deferred Stage 3 & `36+` Art Guard State Machine:**
- If the user taps *"Later"* on the Stage 3 reveal (`stage3_banner_deferred = 1`), `unlocked_stage_number` remains `2` (so the 24h courtesy switch window does not expire while deferred) and `evaluateAfterLog` suppresses re-running Stage 3 inference on workouts #13+ while `stage3_banner_deferred == 1`, keeping the Home top-slot banner visible until the user reveals Stage 3.
- In **v0.9**, crossing `36` workouts sets `guard_36_plus_shown = 1` on `USER_PROFILE`, firing `evolution_milestone_reached(stage="36_plus_guard")` **once** and holding the mascot at `3A`/`3B` (*"36+ workouts · Next form coming soon"*) until v1.1 ships Stage 4A/4B assets.

##### C. Economy, Pause State Machine & Safe Deletion

The Economy Engine enforces the PRD's anti-guilt rules: permanent physical stage is decoupled from transient mood and from Club Stamps.

```kotlin
data class EconomyConfig(
    val baseWorkoutStamps: Int = 10,
    val dailyBaseCap: Int = 2,
    val weeklyTargetStamps: Int = 100,
    val pauseReturnThresholdDays: Int = 14,
    val muscleMemoryBonusPerWorkout: Int = 5,
    val muscleMemoryDurationWorkouts: Int = 3
)

interface EconomyAndPauseEngine {
    fun calculateWorkoutPayout(
        netActiveBasePayoutsOnSessionDate: Int,
        weeklyGoal: Int,
        distinctActiveDaysThisWeek: Int,
        hasConfirmedRestDay: Boolean,
        hasActiveRecoveryDay: Boolean,
        weeklyBaseStampsAlreadyEarned: Int,
        restedBonusAlreadyAwardedThisWeek: Boolean,
        daysSincePreviousWorkout: Int?,
        returnBonusRemaining: Int,
        config: EconomyConfig = EconomyConfig()
    ): StampPayoutBreakdown

    fun reconcileWeeklyBonus(
        weekKeyIso: String,
        weeklyGoal: Int,
        distinctActiveDaysInWeek: Int,
        hasConfirmedRestDay: Boolean,
        hasActiveRecoveryDay: Boolean,
        weeklyBaseStampsAlreadyEarned: Int,
        restedBonusAlreadyAwarded: Boolean,
        config: EconomyConfig = EconomyConfig()
    ): RestedBonusOutcome?

    fun evaluateMoodState(
        nowEpochMs: Long,
        lastWorkoutEpochMs: Long?
    ): MoodState // ACTIVE_GLOW (<2h), NORMAL (0-3d), CHILLING (4-13d), COZY (14+d)
}
```

Each logged workout awards **+10 base Club Stamps**, capped at **2 net active base payouts per session's `calendar_date_iso`** (`netActiveBasePayoutsOnSessionDate < 2`, evaluated per item date during multi-day Batch Claims). Counting only *net active* (non-reversed) base payouts ensures that logging, using the 5-second `Undo`, and re-logging never burns a daily cap slot. A 3rd+ workout on the same day still increments evolution and appears in the Calendar, with a calm notice that the daily stamp cap was reached.

- **Rested Rhythm Bonus (Reconciliation, Idempotency & Confirmed Rest Days):** Computed against `weeklyBaseStampsAlreadyEarned` (`reason IN ('BASE_WORKOUT', 'BASE_WORKOUT_REVERSAL')` only), capped at `bonus = max(0, 100 - weeklyBaseStampsAlreadyEarned)` so mid-week `weekly_goal` reductions cannot exceed 100 base+rhythm stamps while Muscle Memory `+5` bonuses stack cleanly on top. The eligibility check separates `1x–6x` goals (`hasConfirmedRestDay == true`, meaning at least one 0-session calendar day that has already ended and is `>= USER_PROFILE.onboarded_date_iso`) from `7x` goals (`hasActiveRecoveryDay == true`, meaning at least one `is_minimum_day == 1` session). `ReconcileWeeklyBonusUseCase` runs on **app foreground**, **week rollover**, and **workout completion**—evaluating both the current week and any un-reconciled prior week—and inserts a single deterministic row (`id = "RESTED_BONUS:<week_key_iso>"`, `INSERT OR IGNORE`).
- **Muscle Memory Return Bonus (14+ Days):** When a workout is logged with `daysSincePreviousWorkout >= 14`, `USER_PROFILE.return_bonus_remaining` is set to `3` (and immediately decremented to `2` on that workout), recording `reason = 'MUSCLE_MEMORY_TRIGGER'` (`+5`) in `STAMP_LEDGER`. The next 2 workouts (`returnBonusRemaining > 0`) record `reason = 'MUSCLE_MEMORY_BONUS'` (`+5`) regardless of how many days separate those 3 return sessions.
- **Calendar Summary & Cross-Month Week Attribution:** Monthly Calendar stats (`workoutsCount`, `weeklyGoalsMet`, `photoCount`) derive directly from `SESSIONS`, `STAMP_LEDGER`, and `CHECKIN_PHOTOS`. Any week that spans two calendar months is attributed deterministically to the **month of the week's end date** (matching the Home weekly rhythm's `week_start_day` setting).

**Safe Deletion & 5-Second Undo Invariants:**
- **5-Second `Undo` vs. Evolution:** If a workout triggers a Stage Evolution milestone, entering the Stage Evolution modal finalizes the workout and dismisses the 5-second Undo toast (so Undo never leaves a mascot evolved at `2` or `11` workouts). For non-milestone workouts, 5-second Undo performs a full rollback (soft-deleting the session, reversing its ledger entries, and restoring `return_bonus_remaining` if consumed).
- **Calendar Safe Deletion:** When a user deletes a session from the Calendar Detail Sheet:
  1. The derived workout count decrements by `1`, but `unlocked_node_id` and `unlocked_stage_number` **never regress**.
  2. Reversal looks up **all** `STAMP_LEDGER` entries for `reference_session_id = sessionId` (`BASE_WORKOUT`, `MUSCLE_MEMORY_TRIGGER`, `MUSCLE_MEMORY_BONUS`) and clamps the reversal at **insert time** (`reversal = -min(sessionTotalStamps, currentBalance)`). If the deleted session has `MUSCLE_MEMORY_TRIGGER`, `return_bonus_remaining` resets to `0`; if it has `MUSCLE_MEMORY_BONUS`, `return_bonus_remaining` increments by `+1` (capped at `2`), preventing infinite `+5` farming. Previously unlocked cosmetics are **never** revoked, and an already-awarded Rested Rhythm Bonus is **never** clawed back.
  3. If `external_health_uuid` is present, it is inserted into `DISMISSED_HEALTH_SAMPLES` so the deleted workout is never re-prompted.
  4. If the deleted session has an attached `CHECKIN_PHOTOS` row and is the only session on that date, the confirmation dialog explicitly lets the user keep the photo linked to `calendar_date_iso` or delete it.

**Scope Guard (Anti-Abuse Without False Positives):** Rather than fragile OS clock checks (such as `systemUptime`, which pauses during iOS sleep and would false-positive overnight), v0.9 relies strictly on **today-only** 2-tap retroactive logging and the **2/day base stamp cap**, avoiding any false-positive stamp freezes that would violate the anti-guilt ethos.

---

#### 3.2.3 OS Integrations & Extensions

##### A. Passive Health (`HealthDataSource`)

```kotlin
interface HealthDataSource {
    suspend fun requestAuthorization(): HealthAuthOutcome
    suspend fun fetchWorkouts(anchorOrLookbackSinceEpochMs: Long): List<ExternalWorkout>
    suspend fun fetchDailySteps(dateIso: String): Int
}
```

`HealthKitAdapter` (iOS) and `HealthConnectAdapter` (Android) are platform-native async adapters (Swift protocols / Kotlin interfaces) that normalize external workouts into `ExternalWorkout` and feed them into the synchronous KMP `WorkoutIngestionEngine` **on app foreground** (no `HKObserverQuery` or background delivery entitlement is needed since passive workouts are claimed via the Home Check-in Card). Workout sync uses `HKAnchoredObjectQuery` (`HKQueryAnchor` on iOS) / `ChangesToken` (on Android) or a rolling 7-day lookback clamped to `>= USER_PROFILE.onboarded_at_epoch_ms` so delayed wearable writes are never missed. When `HealthKit` / `Health Connect` step access is denied or unavailable, `fetchDailySteps` falls back to `CMPedometer` (iOS) / `Sensor.TYPE_STEP_COUNTER` (Android, with `ACTIVITY_RECOGNITION` permission and reboot-offset persistence) so phone-only users retain first-class step tracking. Because iOS `HealthKit` hides whether read access was granted or denied, `requestAuthorization()` never displays a false *"Sync Active!"* state; the UI only displays *"Last workout synced [time]"* after real samples are observed. On Android, the Settings/Health Connect screen surfaces the 1-line Galaxy Watch hint (*"Using a Galaxy Watch? Make sure Health Connect is enabled inside Samsung Health"*).

##### B. Home Screen Widget (`WidgetSnapshotPublisher`)

```kotlin
interface WidgetSnapshotPublisher {
    suspend fun publish(snapshot: WidgetSnapshot)
    suspend fun requestTimelineReload()
}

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
    val nextWeekStartEpochMs: Long
)

data class CosmeticAssetRef(
    val itemId: String,
    val bundledResourceName: String?,   // Used in v0.9 bundled art
    val cachedAppGroupRelPath: String?, // Used when backend/CDN assets are cached locally
    val anchorsByStageId: Map<String, StageAnchor> = emptyMap()
)

data class StageAnchor(
    val stageId: String,                // e.g., "1", "2", "3A", "3B"
    val offsetX: Double,
    val offsetY: Double,
    val scale: Double = 1.0,
    val rotationDeg: Double = 0.0,
    val zIndex: Int = 1
)
```

Using `CosmeticAssetRef` with `StageAnchor` keeps `WidgetSnapshot` both future-proof for backend-delivered cosmetics and geometrically consistent across every silhouette (Stage 1 lying down vs. Stage 2 standing vs. Stage 3A/3B) across `UIKit` (Home, Storefront, 9:16 Card) and `SwiftUI` (`WidgetKit`). In v0.9, `bundledResourceName` resolves directly to bundled vector/image assets, while in future releases the main app can download remote cosmetic assets into the shared App Group cache (`cachedAppGroupRelPath`) so `WidgetKit` and `Glance` continue rendering offline without making network calls during timeline refreshes.

On iOS, `WidgetSnapshotPublisher` serializes `WidgetSnapshot` to the App Group container using atomic writes with explicit `.completeFileProtectionUntilFirstUserAuthentication` (`NSFileProtectionCompleteUntilFirstUserAuthentication`, preventing blank widgets after an overnight reboot even with Data Protection enabled) and triggers `WidgetCenter.shared.reloadAllTimelines()`. When `isOnboarded == false`, `WidgetKit` renders the Stage 1 (*Loaf / Batatinha*) pre-onboarding state with *"Tap to join the club."* `WidgetKit` uses the pre-computed timestamps to schedule offline timeline entries for the 2-hour post-workout glow expiration, **`restedBonusReadyAtEpochMs`** (flipping the rested indicator at midnight when a rest day confirms), **`nextWeekStartEpochMs`** (resetting **both** `weeklyCompleted = 0` **and** `restedBonusReady = false` across week boundaries even if the user hasn't opened the app), Day 4 (*Chilling*), and Day 14 (*Cozy/Onsen*). Pro cosmetics are **never** reverted offline by timer (because StoreKit 2 auto-renews in the background); they revert only when `Transaction.updates` or `Transaction.currentEntitlements` confirms expiration/revocation. For Pro users (`tier != FREE`), Medium (`4×2`) widgets replace `"✦ Rested Bonus Ready"` with a clean rhythm indicator (e.g., `"✦ Rested"`, matching PRD §6.7). Small (`2×2`) widgets cap frame insets at `<= 8–10pt` and switch concentric dots to a compact pill (e.g., `4/7`) for `6x–7x` or exceeded weeks. Both Small and Medium (`4×2`) widgets support iOS 18+ `.accented` tinted rendering, write their observed `@Environment(\.widgetRenderingMode)` back to App Group storage for `widget_status_synced` telemetry, and deep-link to `capyclub://home`. Android implements the same contract via `Glance` AppWidgets and `WorkManager` rollover updates.

##### C. Live Session (`LiveSessionPublisher`)

```kotlin
interface LiveSessionPublisher {
    suspend fun startSession(state: LiveSessionState)
    suspend fun updatePhase(state: LiveSessionState)
    suspend fun endSession()
}

data class LiveSessionState(
    val sessionId: String,
    val mascotName: String,
    val modality: WorkoutModality,
    val phase: SessionPhase,         // ACTIVE or REST
    val phaseStartedAtEpochMs: Long,
    val targetRestSeconds: Int?,     // e.g., 30, 45, 60, 90, or null (Off)
    val completedBlocksCount: Int
)
```

During an active *Train Together* session, `LiveSessionPublisher` drives an iOS `ActivityKit` Live Activity (Lock Screen + Dynamic Island) or an Android Foreground Service Ongoing Notification (`NotificationCompat` / Android 16+ Live Updates). Tapping the Live Activity or notification fires `capyclub://session/active`, returning the user directly to the live session screen to toggle between `Rest` (breathing/recovery timer) and `Next Block` without losing timer state. Because iOS suspends the app when the screen locks, the VIP Interactor (1) persists `ACTIVE_SESSION_CHECKPOINT` on start and on every phase toggle, (2) computes elapsed active/rest durations from wall-clock timestamps on foreground resume, and (3) schedules/cancels a local `UNNotificationRequest` (iOS) or `AlarmManager` notification (Android) for the `30s/45s/60s/90s` rest alert so the rest chime fires reliably even while locked. For `ActivityKit` edge cases: rest countdowns use `Text(timerInterval:)` with an explicit `00:00` end-state view while suspended; `ActivityContent` sets an explicit `staleDate` (e.g., `startedAt + 4h`) so iOS visually expires forgotten Live Activities even if the app is suspended or terminated (within iOS's 8-hour limit); and if Live Activities are disabled in iOS Settings, `startSession`/`updatePhase` degrade gracefully to no-ops while the in-app timer and local `UNNotificationRequest` continue working.

##### D. Notifications, Pluggable Analytics (`AnalyticsProvider`) & Shareable 9:16 Card

- **`NotificationScheduler`:** Schedules gentle local reminders and an opt-in 2-day pre-trial-end reminder (only when notification permission is granted). After **5–7 consecutive inactive days** without opening the app, daily pushes automatically pause—leaving the Home Screen Widget as the sole passive retention surface.
- **Pluggable Analytics Adapter (`AnalyticsProvider`):**

```kotlin
interface AnalyticsProvider {
    fun track(event: AnalyticsEvent)
    fun setUserProperties(properties: Map<String, AnalyticsValue>)
    fun resetAnonymousId()
}

sealed interface AnalyticsEvent {
    // Session, Retention & Widget
    data class AppOpened(val daysSinceInstall: Int, val currentStage: String, val isPro: Boolean) : AnalyticsEvent
    data class ReturnedAfterPause(val pauseTier: String, val daysAbsent: Int) : AnalyticsEvent
    data class WidgetStatusSynced(val hasWidget: Boolean, val widgetSize: String, val renderingMode: String) : AnalyticsEvent
    data class WidgetDeeplinkOpened(val daysSinceLastAppOpen: Int, val capyState: String) : AnalyticsEvent

    // Onboarding & Health
    data class OnboardingStepViewed(val stepNumber: Int) : AnalyticsEvent
    data class OnboardingCompleted(val usedDefaultName: Boolean, val weeklyGoal: Int, val healthStatus: String) : AnalyticsEvent
    data class HealthFirstSyncObserved(val platform: String) : AnalyticsEvent

    // Core Loop & Evolution
    data class WorkoutLogged(val source: String, val modality: String?, val isMinimumDay: Boolean?, val muscleMemoryBonusApplied: Boolean) : AnalyticsEvent
    data class WeeklyGoalMet(val weeklyGoal: Int, val restedBonusEarned: Boolean) : AnalyticsEvent
    data class EvolutionMilestoneReached(val stage: String, val daysSinceInstall: Int) : AnalyticsEvent
    data class Stage3InferenceOutcome(val inferredPath: String, val action: String) : AnalyticsEvent
    data class StylePathSwitched(val switchType: String, val fromPath: String, val toPath: String) : AnalyticsEvent

    // Organic Growth
    data class ShareCardExported(val surface: String, val shareCompleted: Boolean, val destinationType: String?) : AnalyticsEvent

    // Monetization & Paywall
    data class StorefrontItemPreviewed(val tab: String, val itemId: String, val isProItem: Boolean) : AnalyticsEvent
    data class StampItemRedeemed(val itemId: String, val tier: String, val stampCost: Int) : AnalyticsEvent
    data class PaywallViewed(val triggerSource: String, val sourceTab: String?, val sourceItemId: String?, val isTrialEligible: Boolean, val partialSkuLoad: Boolean) : AnalyticsEvent
    data class PaywallDismissed(val duringSkeletonLoad: Boolean, val timeOnPaywallSec: Int) : AnalyticsEvent
    data class PurchaseOutcomeTracked(val outcome: String, val plan: String, val regionTier: String, val trialReminderOptedIn: Boolean) : AnalyticsEvent
    data class RestorePurchasesAttempted(val result: String) : AnalyticsEvent
    data object ProExpiredBannerSeen : AnalyticsEvent
}
```

`AnalyticsProvider` decouples instrumentation from any specific analytics vendor: **v0.9** ships with `TelemetryDeckAdapter` (and `NoOpAnalyticsAdapter` for unit/golden tests), while **GA4** (`GA4Adapter`) or any other provider can be swapped in behind the same interface without touching VIP Interactors or ViewModels. All PRD §10.3 **App Store Guideline 5.1.3 guardrails** are enforced centrally inside the KMP event builder before `AnalyticsProvider.track(...)` is called: (1) only a random, resettable installation UUID is used (zero PII, zero IDFA, zero workout notes or private photos), (2) `WorkoutLogged.source` strictly uses PRD §10.1's enum (`"timer" | "2_tap_retro" | "passive_claim"`), and whenever a workout or step-derived Minimum Day originates from `HealthKit` on iOS (`source == "passive_claim"` or HealthKit-backed steps), `modality` and `isMinimumDay` are **strictly nulled out** so zero HealthKit-derived data ever reaches third-party SDKs, (3) `OnboardingCompleted.healthStatus` on iOS emits only `"prompt_completed"` or `"skipped"`, and (4) `WidgetStatusSynced.renderingMode` reads the value written to the App Group container by the `WidgetKit` extension's `@Environment(\.widgetRenderingMode)` (since `WidgetCenter.shared.getCurrentConfigurations` does not expose rendering mode to the host app). For PRD §10.2 subscription metrics (Day 8 Trial-to-Paid, renewals, refunds, win-back): with zero backend and `StoreKit2Adapter` in v0.9, these rely on App Store Connect aggregate reporting; if webhook-level joinable funnels are needed, `RevenueCatAdapter` or `AdaptyAdapter` can be plugged into `SubscriptionProvider` without code changes. Secondary telemetry (PRD §10.4) is deferred to v1.1+.

- **9:16 Shareable Card Renderer:** Renders an offline `UIView` / `Canvas` image (`1080×1920`) featuring the capybara's current stage, equipped head/scene cosmetics, selected card theme, and a discrete CapyClub watermark—never including private check-in photos.

---

#### 3.2.4 Monetization & Compliance

```kotlin
// Platform-native async adapter interface (implemented in Swift on iOS / Kotlin on Android;
// results are bridged into synchronous KMP EntitlementState updates).
interface SubscriptionProvider {
    suspend fun fetchOfferings(): OfferingsResult
    suspend fun isEligibleForIntroOffer(productId: String): Boolean
    suspend fun purchase(productId: String): PurchaseOutcome
    suspend fun restorePurchases(): RestoreResult
    fun observeEntitlements(): EntitlementStream // Swift: AsyncStream<EntitlementState>; Android: Flow<EntitlementState>
}

sealed interface OfferingsResult {
    data class Success(val offerings: List<SubscriptionOffering>) : OfferingsResult
    data class Failure(val reason: String) : OfferingsResult
}

sealed interface RestoreResult {
    data class Success(val entitlement: EntitlementState) : RestoreResult
    data class Failure(val reason: String) : RestoreResult
}

data class SubscriptionOffering(
    val productId: String,
    val planType: PlanType,          // MONTHLY, ANNUAL, LIFETIME
    val formattedPrice: String,
    val priceDecimal: Double,
    val currencyCode: String,
    val introOfferDays: Int?
)

sealed interface PurchaseOutcome {
    data class Success(val entitlement: EntitlementState) : PurchaseOutcome
    data object Cancelled : PurchaseOutcome
    data object PendingApproval : PurchaseOutcome // e.g., iOS Ask to Buy
    data class Failure(val reason: String) : PurchaseOutcome
}

enum class SubscriptionTier {
    FREE,
    PRO
    // Extensible to future tiers (e.g., PRO_PLUS)
}

data class EntitlementState(
    val tier: SubscriptionTier,
    val activePlan: PlanType?,
    val expirationEpochMs: Long?
) {
    val hasProAccess: Boolean get() = tier != SubscriptionTier.FREE
}

data class CosmeticItem(
    val id: String,
    val category: CosmeticCategory,  // HEAD, SCENE, WIDGET_FRAME, CARD_THEME
    val stampCost: Int?,             // Null if not purchasable with Club Stamps
    val requiredTier: SubscriptionTier?, // Null if unlockable via stamps/default
    val assetRef: CosmeticAssetRef,
    val isDefault: Boolean = false
)
```

`SubscriptionProvider` enforces a clean vendor-agnostic boundary: **v0.9 iOS** uses `StoreKit2Adapter` (listening to `Transaction.updates` and evaluating `Transaction.currentEntitlements` with precedence `LIFETIME > ANNUAL > MONTHLY`), **Android** uses `GooglePlayBillingAdapter`, and **RevenueCat**, **Adapty**, or a **custom backend** can be swapped in via a new adapter without touching UI or domain code. Using `SubscriptionTier` instead of a boolean allows additional membership tiers to be introduced later without breaking existing entitlement or widget contracts. `StoreKit2Adapter` explicitly grants `PRO` during Billing Grace Periods, revokes immediately when `revocationDate != nil`, and invokes `AppStore.sync()` **only** on explicit user `Restore Purchases` taps.

- **Entitlement Isolation (`CosmeticItem.requiredTier` vs. `stampCost`):** Every `CosmeticItem` defines `stampCost` and `requiredTier` independently. While `hasProAccess == true`, all `PRO` and stamp-purchasable cosmetics unlock immediately and the UI displays `✦ Pro Pass` (hiding dead stamp counters), while `stamp_ledger` continues accruing silently in the background. If a paid tier expires or is refunded, `observeEntitlements()` emits `SubscriptionTier.FREE`, reverting **any equipped cosmetic slot in `USER_PREFERENCE_KV` that is not permanently owned in `COSMETIC_UNLOCKS`** back to default (preventing unpaid `stampCost` items from leaking after Pro expires), while preserving the user's stage, Album, style path, and accumulated Club Stamps.
- **Store & Guideline 3.1.2 Compliance:**
  - Annual savings `% off` is computed dynamically via `1 - (annual / (monthly * 12))` and displayed whenever savings `> 0%`.
  - The 7-day free trial copy is gated by `isEligibleForIntroOffer(annualProductId)`.
  - The paywall `×` close button remains active during skeleton loading, supports partial SKU loading, handles `Cancelled` silently, surfaces `PendingApproval` (*Ask to Buy*), provides explicit `Restore Purchases` feedback, and states that Lifetime ownership is tied to the Store account while workout data remains local-first until v1.0.1 `CloudKit` backup.

---

## 4. Alternatives Considered

### 4.1 Shared Business Logic: KMP vs. Swift for Android vs. Native Duplication

| Option | Pros | Cons | Decision |
| :--- | :--- | :--- | :--- |
| **Kotlin Multiplatform (KMP)** | Mature Android/Gradle tooling, `SQLDelight` SQLite support, clean `XCFramework` output for iOS, 100% shared domain/ledger logic. | Adds Kotlin/Gradle build step to iOS-first sprint. | **Chosen** |
| **Swift for Android** | Single language (Swift) across iOS and Android. | Immature Android SDK/JNI bridging (`swift-java`), Swift runtime `.so` binary size per ABI, limited multiplatform SQLite tooling. | Rejected |
| **Separate Native Logic (Swift + Kotlin)** | Zero cross-platform build tooling; fastest Day 1 iOS setup. | High risk of drift in evolution inference, Club Stamp ledger, and deduplication rules between iOS and Android. | Rejected |

We chose **KMP** because CapyClub's core value lies in deterministic, bug-free state rules (append-only Club Stamp ledger, non-regressive evolution tree, ±30m deduplication) that must behave identically across iOS and Android. *Swift for Android* remains a compelling concept for Swift-first teams, but its Android tooling and SQLite ecosystem are not yet as battle-tested as KMP + `SQLDelight`.

### 4.2 iOS Presentation Architecture: UIKit + VIP (Router) vs. SwiftUI + MVVM

| Option | Pros | Cons | Decision |
| :--- | :--- | :--- | :--- |
| **UIKit + VIP (with Router)** | Deterministic `UINavigationController` / Router flow, strict separation of View/Interactor/Presenter/Router, fine-grained control over haptics, `375×667pt` layout compression, and `CADisplayLink` procedural animations. | More boilerplate per scene; requires maintaining UIKit mascot/ring rendering alongside `SwiftUI` leaf views for `WidgetKit` / `ActivityKit`. | **Chosen** |
| **SwiftUI + MVVM** | Shares rendering syntax with `WidgetKit` / `ActivityKit`; less per-screen boilerplate. | Team preference is `UIKit + VIP`; less deterministic `UINavigationController` and procedural `CALayer` control. | Rejected |

`UIKit` with **VIP + Router** keeps every screen's control flow explicit and testable while isolating `SwiftUI` strictly to `WidgetKit` and `ActivityKit` stateless leaf views.

### 4.3 Local Persistence: SQLDelight (SQLite) vs. SwiftData / CoreData

| Option | Pros | Cons | Decision |
| :--- | :--- | :--- | :--- |
| **SQLDelight (`SQLite`) in KMP** | 100% shared across iOS/Android, explicit SQL control for `SUM(delta)` ledger and migrations, clean `SyncProvider` portability (`CloudKit`, `Google Drive`, custom backend). | Requires manual `SyncProvider` implementation (`CKSyncEngine` / Drive) in v1.0.1 instead of automatic Apple mirroring. | **Chosen** |
| **SwiftData / CoreData** | Built-in `CloudKit` mirroring on Apple platforms. | iOS-only (cannot share with Android or KMP); opaque conflict resolution for append-only ledgers. | Rejected |

### 4.4 Monetization: Adapter Pattern (`StoreKit 2` first) vs. Direct SDK Lock-In

| Option | Pros | Cons | Decision |
| :--- | :--- | :--- | :--- |
| **`SubscriptionProvider` Adapter (`StoreKit2Adapter` in v0.9)** | Zero billing/monetization SDK lock-in in 12-day sprint; swappable to `RevenueCat`, `Adapty`, `Play Billing`, or a custom backend without touching UI/domain. (Pluggable `AnalyticsProvider`—defaulting to privacy-first `TelemetryDeckAdapter`, swappable to `GA4Adapter`—is disclosed in App Store Privacy Nutrition Labels.) | Requires writing `StoreKit 2` wrapper and `Transaction.updates` listener upfront. | **Chosen** |
| **Direct RevenueCat / Adapty Coupling** | Fast cross-platform dashboard out of the box. | Couples domain/paywall code to a vendor SDK and adds external failure/review surface in v0.9. | Rejected |

---

## 5. Extensibility Roadmap (v1.0.1 – v2.0)

CapyClub's v0.9 architecture is intentionally scoped for a 12-day launch while keeping clean extension seams for post-launch milestones:

1. **v1.0.1 — Native Cloud Backup (`SyncProvider`):**
   - Introduce a `SyncProvider` port in KMP backed by `CloudKitSyncAdapter` (`CKSyncEngine` on iOS) and later `GoogleDriveSyncAdapter` (`appDataFolder` on Android) or a custom backend.
   - `SESSIONS`, `SESSION_BLOCKS`, `USER_PROFILE`, `USER_PREFERENCE_KV`, and `COSMETIC_UNLOCKS` sync via UUID + `updated_at` / `deleted_at` tombstones (with per-field LWW on `USER_PREFERENCE_KV` and monotonic `max()` on `USER_PROFILE.unlocked_stage_number`); `STAMP_LEDGER` merges conflict-free by UUID union; `CHECKIN_PHOTOS` is never synced.
2. **v1.1 — Watch Companions (`watchOS` & `Wear OS`) & Stages 4–8:**
   - **Watch Companion:** Add a `WatchSnapshotPublisher` port syncing lightweight stage/mood/weekly-rhythm snapshots via `WatchConnectivity` (`updateApplicationContext`) on `watchOS` and `DataClient` on `Wear OS`, pre-scheduling midnight, Day 4, and Day 14 transitions locally on the watch.
   - **Evolution Tree & Coats:** Populate Stage 4A/4B–8A/8B `EvolutionNode`s (and any future path-specific sub-branches) plus the `Coat` cosmetic category via `CosmeticAssetRef`, lifting the v0.9 `36+` art guard.
3. **v1.2 – v2.0 — Structured Training Sessions (`Session -> Blocks`):**
   - Activate `SESSION_BLOCKS.block_label` (v1.2 named blocks and 1–2 free templates / unlimited Pro) and `SESSION_BLOCKS.sets_reps_json` (v2.0 sets, reps, load, distance, and PR achievements) without breaking v0.9 workout history.

---

## 6. Testing, Risks & Rollout

### 6.1 Testing Strategy

- **Unit Tests (Shared KMP + Platform VIP/MVVM):**
  - `EvolutionEngine`: Verify `0 -> 3 -> 12` transitions, `EvolutionNode` linked-list traversal, `1.5×` recency weighting on the last 6 workouts, neutral handling of `Mobility`/10-min walks, tie fallbacks, and non-regression on session deletion.
  - `EconomyAndPauseEngine`: Verify 2-session/day base cap, 100-stamp weekly normalization across `1x–7x` goals, 7x active-recovery rule, `RESTED_RHYTHM_BONUS` weekly idempotency, `return_bonus_remaining` (`0..3`) 14+ day Muscle Memory payouts, 5-second undo, actual-delta reversal on capped-day deletion, and Day 4 / Day 14 mood transitions.
  - `WorkoutIngestionEngine`: Verify `< 2 min` rejection, today-only 2-tap retroactive scope, phone-step Minimum Day ingestion, adaptive forgotten-timer recovery (`200%` median clamped `60–180m` without outlier contamination), ≥10m auto-walk filter, and ±30m overlap deduplication.
  - **VIP / MVVM Layer:** Unit test iOS VIP Interactors/Presenters and Android ViewModels against mocked KMP use cases.
- **Functional Automated UI Tests (`XCUITest` / Compose UI Tests):**
  - End-to-end automated flows covering 3-step Onboarding, *Train Together* session start/rest/finish, 2-tap retroactive logging + 5-second Undo, Health Check-in Batch Claim + `×` dismiss, Safe Session Deletion, and Paywall purchase/restore states.
- **Golden / Snapshot Tests (iOS & Android):**
  - **iOS:** `iOSSnapshotTestCase` (successor to `FBSnapshotTestCase`) or `swift-snapshot-testing` covering `UIKit` scenes at standard and compact (`375×667pt` iPhone SE) viewports, `WidgetKit` Small/Medium layouts (including iOS 18+ Tinted mode), and 9:16 Shareable Cards.
  - **Android:** `Paparazzi` or `Roborazzi` covering `Jetpack Compose` screens, `Glance` AppWidgets, and 9:16 Shareable Cards.
- **iOS Physical-Device Verification Matrix (Pre-Submission):**
  - Test `StoreKit 2` sandbox purchases, `isEligibleForIntroOffer`, `Ask to Buy` pending state, `Restore Purchases`, and Pro expiration fallback.
  - Test `HealthKit` permission denial (verifying honest sync status), `WidgetKit` Small/Medium layouts on iPhone SE (`375×667pt`), iOS 18+ Tinted mode, overnight reboot (`NSFileProtectionCompleteUntilFirstUserAuthentication`), and `ActivityKit` Live Activity deep-link (`capyclub://session/active`).

### 6.2 Key Risks & Mitigations

| Risk | Impact | Mitigation |
| :--- | :--- | :--- |
| **App Store Holiday Review Delays (Dec 23–27)** | Missed Dec 31 launch window. | Submit v0.9 early (Dec 23–24) with compliant Guideline 3.1.2 paywall, then ship v0.9.1 polish update. |
| **Data Loss Before v1.0.1 Cloud Backup** | Lifetime/Pro users lose local progress on device wipe. | Display clear local-storage notice on Paywall/Settings; prioritize `CloudKit` backup in v1.0.1 (1st week of Jan). |
| **Widget Blank After Device Reboot** | Broken passive retention on Lock/Home Screen. | Enforce `NSFileProtectionCompleteUntilFirstUserAuthentication` on App Group snapshot and verify on physical device. |
| **Google Play 14-Day Closed Testing Rule** | Delays Android parity if coupled to iOS launch. | Ship iOS first in Dec; run Android closed testing track independently using the same KMP core. |

---

## 7. Implementation Plan (Broken Down by PRs)

**PR Sizing Rule:** Every PR is capped at **≤ 500 lines of diff** (excluding generated/lockfiles and binary art assets) to keep reviews fast and safe, except where a hard technical boundary would otherwise require introducing and later removing temporary stub/fake code. Each feature PR includes its corresponding unit, functional, golden snapshot tests, and EN + PT-BR localized strings (preventing merge conflicts on a single upfront `Localizable.xcstrings` PR).

| PR | Scope & Deliverables | Target Phase | Dependencies & Parallelization |
| :--- | :--- | :--- | :--- |
| **PR 0: Repo Bootstrap, Tooling & CI/CD** | Initialize repo structure, `.gitignore` (Xcode/Gradle/KMP/Fastlane), `SwiftLint` / `ktlint` (`.editorconfig`), free CI (`GitHub Actions` unlimited macOS minutes on open/public repo), and `Fastlane` with local/CI lanes separated from Apple Developer signing/publishing lanes (`fastlane/lanes/publishing.rb` deferred to **PR 9b**). | Day 1 | **Root** (unblocks all) |
| **PR 1: KMP Core Skeleton, SKIE, Shared Models & SQLDelight** | Set up KMP module (`XCFramework` + **SKIE** + Gradle), shared domain value models (`SubscriptionTier`, `StageAnchor`, `CosmeticItem`, `CosmeticAssetRef`), SQLite WAL + `busy_timeout`, `SQLDelight` tables (`USER_PROFILE`, `USER_PREFERENCE_KV`, `ACTIVE_SESSION_CHECKPOINT`, `SESSIONS`, `SESSION_BLOCKS`, `CHECKIN_PHOTOS`, `STAMP_LEDGER`, `COSMETIC_UNLOCKS`, `DISMISSED_HEALTH_SAMPLES`, `SYNC_METADATA`), and `SyncProvider`-ready schema. | Days 1–2 | After PR 0 (**Parallel with PR 4a**) |
| **PR 2a: Evolution Engine & Unit Tests** | Implement `EvolutionEngine` (`EvolutionNode` linked-list tree + `EvolutionConfig` + `WorkoutModality` mapping + `inferEvolutionPath` + deferred Stage 3 / `36_plus_guard` state + non-retrigger guard) and KMP unit test suite. | Days 1–2 | After PR 1 (**Parallel with PR 2b-1, 2b-2, 2d, 2e, 3a, 4a, 6a**) |
| **PR 2b-1: Economy & Pause Engine + Unit Tests** | Implement `EconomyAndPauseEngine` (ledger, `weeklyBaseStampsAlreadyEarned` normalization, `MUSCLE_MEMORY_TRIGGER`/`BONUS` tracking, insert-time debt clamping, safe deletion) with KMP unit tests. | Days 1–2 | After PR 1 (**Parallel with PR 2a, 2b-2, 2d, 2e, 3a, 4a, 6a**) |
| **PR 2b-2: Workout Ingestion Engine + Unit Tests** | Implement `WorkoutIngestionEngine` (`< 2m` guard, today-only 2-tap, phone steps, adaptive timer, ±30m dedup, batch claim) with KMP unit tests. | Days 1–2 | After PR 1 (**Parallel with PR 2a, 2b-1, 2d, 2e, 3a, 4a, 6a**) |
| **PR 2c: KMP Use Cases, Serial DB Executor & Change Bus** | Implement `CompleteWorkoutUseCase`, `ReconcileWeeklyBonusUseCase`, `DeleteSessionUseCase`, `UnlockCosmeticUseCase`, `ReconcileProExpiryUseCase`, `BuildWidgetSnapshotUseCase`, serial DB executor, `DomainChangeEvent` publisher, and centralized `WidgetSnapshotPublisher` hook. | Days 1–2 | After PR 2a, PR 2b-1 & PR 2b-2 (**Parallel with PR 2d, 2e, 3a, 4a, 6a**) |
| **PR 2d: Analytics Adapter (`AnalyticsProvider`) & Guardrails** | Define `AnalyticsProvider` port + typed `AnalyticsEvent` catalog (PRD §10.1), Guideline 5.1.3 HealthKit/steps-stripping mapper, `TelemetryDeckAdapter` (swappable to `GA4Adapter`), `NoOpAnalyticsAdapter`, and session/widget events (`app_opened`, `returned_after_pause`, `widget_status_synced`, `widget_deeplink_opened`) + unit tests. | Days 1–2 | After PR 1 (**Parallel with PR 2a–2c, 2e, 3a, 4a, 6a**) |
| **PR 2e: Local Notifications Scheduler (`NotificationScheduler`)** | Implement `NotificationScheduler` (opt-in 2-day trial reminder, 5–7d respectful silence) + unit tests. | Days 1–2 | After PR 1 & PR 4a (**Parallel with PR 2a–2d, 3a, 6a**) |
| **PR 3a: Monetization Adapter (`StoreKit2Adapter`)** | Implement platform-native `SubscriptionProvider` (`observeEntitlements`, `LIFETIME > ANNUAL > MONTHLY` precedence, grace period, revocation) via `StoreKit2Adapter` (`Transaction.updates`, intro-offer eligibility, `AppStore.sync()` on Restore) + unit tests. | Days 1–2 | After PR 1 (**Parallel with PR 2a–2e, 4a, 6a**) |
| **PR 3b: VIP Paywall Scene & Compliance** | Build Guideline 3.1.2-compliant `UIKit` VIP Paywall scene (dynamic `% off`, `Ask to Buy`, skeleton `×`, opt-in 2-day trial reminder, EN/PT-BR strings), instrument `paywall_viewed` / `paywall_dismissed` / `purchase_outcome` / `restore_purchases_attempted` + VIP unit, functional, and golden snapshot tests. | Days 1–2 | After PR 2d, PR 2e, PR 3a & PR 4a (**Parallel with PR 5a, 7a**) |
| **PR 4a: iOS VIP Shell, Tokens, L10n & Golden Harness** | Build `UIKit` VIP base + Router, WCAG AA tokens, localization helpers (`EN` + `PT-BR`), `Reduce Motion` helpers, and configure `iOSSnapshotTestCase` / `swift-snapshot-testing` golden test harness. | Days 2–3 | After PR 0 (**Parallel with PR 1, 2a–2e, 3a, 6a**) |
| **PR 4b: 3-Step Onboarding VIP Scene** | Implement 3-step Onboarding (name, `1x–7x` goal, tokenized Health permission), instrument `onboarding_step_viewed` / `onboarding_completed` + functional `XCUITest`, EN/PT-BR strings, and golden snapshot tests. | Days 2–3 | After PR 2c, PR 2d, PR 4a & PR 6a (**Parallel with PR 3b, 5a, 7a**) |
| **PR 4c: Offline 9:16 Shareable Card Renderer** | Implement offline 9:16 Shareable Card exporter (`StageAnchor` compositing, discrete CapyClub watermark) and `share_card_exported` + golden snapshot tests. | Days 2–3 | After PR 2d & PR 4a (**Parallel with PR 3b, 4b, 5a, 7a**) |
| **PR 5a: Home VIP Scene & 2-Tap Logging** | Build Home VIP scene (adaptive dock, priority card slot incl. Steps Tier 2b, 2-tap today-only log + 5s undo), instrument `workout_logged` (`2_tap_retro`) / `weekly_goal_met` + VIP unit, functional, EN/PT-BR strings, and golden tests. | Days 3–4 | After PR 2c, PR 2d & PR 4a (**Parallel with PR 3b, 4b, 4c, 7a**) |
| **PR 5b: Train Together Timer & Club Receipt** | Implement *Train Together* session timer (`ACTIVE_SESSION_CHECKPOINT`, rest-timer `UNNotificationRequest`), private photo storage, Club Receipt (wired to `PR 4c` Share Card), and `workout_logged` (`timer`) + functional and golden tests. | Days 3–4 | After PR 4c & PR 5a (**Parallel with PR 5c, 7a, 8a, 8b-1**) |
| **PR 5c: Live Session (`ActivityKit`) Integration** | Implement `LiveSessionPublisher` (`ActivityKit` Lock Screen / Dynamic Island + `00:00` end-state + `staleDate` + `capyclub://session/active`). | Days 3–4 | After PR 5b (**Parallel with PR 6b, 7a, 8a, 8b-1**) |
| **PR 6a: HealthKit Adapter Core & Auth** | Implement `HealthKitAdapter` (`HealthDataSource`, `HKAnchoredObjectQuery` / 7d lookback clamped to `onboarded_at_epoch_ms`, `CMPedometer` fallback) + unit tests. | Days 2–3 | After PR 1 (**Parallel with PR 2a–2e, 3a, 4a**) |
| **PR 6b: Home Batch Check-In Claim UI** | Wire Home Check-in Card batch Claim with modality override, `×` dismiss persistence, multi-session batch receipt photo target, and `health_first_sync_observed` / `workout_logged` (`passive_claim` stripped) + tests. | Days 3–4 | After PR 2d, PR 5a, PR 5b & PR 6a (**Parallel with PR 5c, 7a, 8a, 8b-1**) |
| **PR 7a: WidgetSnapshotPublisher & Timeline Builder** | Implement `WidgetSnapshotPublisher` (`.atomic` + `.completeFileProtectionUntilFirstUserAuthentication` App Group JSON) and offline timeline scheduling (`glow`, `restedBonusReadyAt`, `nextWeekStart` clearing `restedBonusReady`, Day 4/14) + unit tests. | Days 4–5 | After PR 2c, PR 3a & PR 4a (**Parallel with PR 5a–5c, 6b, 8a**) |
| **PR 7b: WidgetKit SwiftUI Views & Golden Tests** | Build `WidgetKit` Small/Medium SwiftUI views (pre-onboarding state, Pro copy, `StageAnchor` layering, iOS 18+ Tinted mode + `widgetRenderingMode` write-back) + golden tests. | Days 4–5 | After PR 7a (**Parallel with PR 5b–5c, 6b, 8a, 8b-1**) |
| **PR 8a: Monthly Calendar & Safe Deletion** | Build Monthly Calendar VIP scene (anti-guilt grid, `#C4522E > #E26D47` precedence, private photo gallery, safe deletion invariants) + functional and golden tests. | Days 5–6 | After PR 2c & PR 4a (**Parallel with PR 5b–5c, 7a/7b, 8b-1, 8c**) |
| **PR 8b-1: Club Album VIP Scene & Tests** | Build Club Album (`Strength \| Agility` tabs, `36+` art guard, wired to `PR 4c` Share Card) and `share_card_exported` (`club_album`) + functional and golden tests. | Days 5–6 | After PR 2c, PR 2d, PR 4a & PR 4c (**Parallel with PR 8a, 8b-2, 8c, 9a-1**) |
| **PR 8b-2: Stage 2/3 Evolution & Courtesy Switch Flows** | Build Stage 2 / Stage 3 reveal + deferred banner + one-time 24h courtesy switch flows, and `evolution_milestone_reached` / `stage3_inference_outcome` / `style_path_switched` + tests. | Days 5–6 | After PR 2c, PR 2d & PR 4a (**Parallel with PR 8a, 8b-1, 8c, 9a-1**) |
| **PR 8c: Settings VIP Scene** | Build Settings VIP scene (mascot name, weekly goal, `pending_week_start_day`, Health sync status, Restore Purchases, Terms/Privacy, local-storage notice) + tests. | Days 5–6 | After PR 2c, PR 3a & PR 4a (**Parallel with PR 8a, 8b-1, 8b-2, 9a-1**) |
| **PR 9a-1: Storefront (*Vitrine*) 4-Tab Grid & Live Preview** | Build 4-tab Storefront (`Head`, `Scene`, `Widget`, `Card`) with `StageAnchor` live preview and `storefront_item_previewed` + golden tests. | Days 7–9 | After PR 2c, PR 2d, PR 3b & PR 4a (**Parallel with PR 8a–8c**) |
| **PR 9a-2: Stamp Redemption & Pro-Expiry Banner** | Implement 2-step stamp confirmation sheet, `ReconcileProExpiryUseCase` UI banner (`pro_expired_banner_seen`), and `stamp_item_redeemed` + functional tests. | Days 7–9 | After PR 9a-1 (**Parallel with PR 8a–8c**) |
| **PR 9b: Apple Developer Signing, Match & Publishing Lanes** | Connect Apple Developer account & App Store Connect API key, configure `Match` repo/certificates/profiles, enable `fastlane/lanes/publishing.rb` (`sync_certs`, `beta`, `release`), add release/TestFlight GitHub Actions workflow, and verify a signed TestFlight upload. | Days 9–10 | After PR 0 & PR 4a (before **PR 10** iOS launch) |
| **PR 10: Pre-Launch Polish & v0.9.1 Release** | Complete 12–15 cosmetic assets, haptic/sound tuning, physical-device QA pass, and `Fastlane` App Store submission. | Days 10–12 | Sequential (after PR 3b–9b) |
| **PR 11: v1.0.1 CloudKit Sync Adapter** | Implement `CloudKitSyncAdapter` (`CKSyncEngine`) behind KMP `SyncProvider` port for automatic cross-device backup + sync tests. | Post-Launch (v1.0.1) | After PR 1 (v1.0.1) |
| **PR 12a: Android Shell, Compose Tokens & Golden Harness** | Set up Android app module (`Jetpack Compose` + MVVM + Clean), WCAG AA tokens, and `Paparazzi` / `Roborazzi` golden test harness wired to KMP core. | Post-Launch (Android) | After PR 1 (**Parallel with PR 12b**) |
| **PR 12b: Android Billing (`GooglePlayBillingAdapter`) & Paywall** | Implement `GooglePlayBillingAdapter` (`SubscriptionProvider`) and Compose Paywall screen + unit, functional, and golden tests. | Post-Launch (Android) | After PR 3a & PR 12a (**Parallel with PR 13a, 14**) |
| **PR 13a: Android Onboarding, Home & 2-Tap Logging** | Build Compose Onboarding, Home (adaptive dock, priority slot, 2-tap + 5s undo), and ViewModels + Compose UI and golden tests. | Post-Launch (Android) | After PR 12a (**Parallel with PR 12b, 14, 15a**) |
| **PR 13b: Android Train Together, Live Notification & Health Connect** | Implement *Train Together*, `AndroidLiveSessionAdapter` (Foreground Service / Live Updates + `PendingIntent` deep-link), `HealthConnectAdapter` (with Samsung Health hint), and batch Claim + tests. | Post-Launch (Android) | After PR 13a (**Parallel with PR 14, 15a, 15b**) |
| **PR 14: Android `Glance` Widget & `WorkManager` Timelines** | Implement `WidgetSnapshotPublisher` for `Jetpack Glance` Small/Medium widgets and `WorkManager` Day 4/14/midnight rollovers + golden tests. | Post-Launch (Android) | After PR 12a (**Parallel with PR 12b, 13a, 13b, 15a**) |
| **PR 15a: Android Calendar, Album & Evolution Flows** | Build Compose Monthly Calendar (safe deletion), Club Album, and Stage 2/3 evolution flows + functional and golden tests. | Post-Launch (Android) | After PR 12a (**Parallel with PR 13a, 13b, 14, 15b**) |
| **PR 15b: Android Storefront, 9:16 Card & Play Closed Testing** | Build Compose 4-tab Storefront, offline Canvas 9:16 Shareable Card, and launch Google Play 14-day closed testing track. | Post-Launch (Android) | After PR 12a & PR 12b (**Parallel with PR 13b, 14, 15a**) |
| **PR 16: Android `GoogleDriveSyncAdapter` (`SyncProvider`)** | Implement `GoogleDriveSyncAdapter` (`appDataFolder` delta/snapshot sync) behind KMP `SyncProvider` port + sync tests. | Post-Launch (Android) | After PR 1 & PR 12a |



