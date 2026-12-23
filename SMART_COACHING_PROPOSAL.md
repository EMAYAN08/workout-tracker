# TrackHit — Zero-Backend On-Device Coaching & Intelligence Proposal

> **100% On-Device · Zero Backend · Zero Accounts · Zero Cloud APIs.**  
> Every feature below runs locally from TrackHit's existing Swift workout history, routines, active session, and native iOS frameworks — jointly researched by a Fitness Coach / Sports-Science strategist and audited for Swift/Xcode 26 feasibility, performance, and TestFlight signing impact.

---

## Executive Summary & Architecture Principles

1. **Deterministic Sports-Science Core (`TrackHitCore`)**: All progression targets, plate math, recovery decay, milestones, and symmetry ratios run as pure Swift functions in **`< 1 ms`** inside the existing single-pass [`buildExerciseHistoryIndex`](TrackHitCore/Calculations.swift#L227-L305) rebuild — **0% extra battery, zero 120Hz scroll/dial impact, zero hallucinated weights**, and works on every iPhone running iOS 18.0+.
2. **Optional iOS 26 On-Device `FoundationModels`**: Reserved strictly as an optional polish layer for natural-language **Weekly/Monthly Coach Digest** phrasing on Apple Intelligence–capable iPhones (`#if canImport(FoundationModels)` + `SystemLanguageModel.default.availability == .available`), always rendering crisp deterministic copy immediately with zero blocking.
3. **Zero Clutter & Cold-Start Safe**: Every feature slots naturally into existing TrackHit cards/ribbons (`ActiveExerciseCardView`, `TactilePlateDialSheet`, `StrengthRadarCard`, `RoutinesListView`, `WorkoutSummaryView`) and stays completely hidden until enough real data exists.
4. **3 Hidden Codebase Fixes Included Automatically in Phase 1**:
   - Fix [`WorkoutStore.startSet`](TrackHit/State/WorkoutStore.swift#L626-L644) clearing `lastSetCompletedAtMs` (currently saves `restTimeTaken = 0` on the Start→Complete flow) by capturing `restTakenSec: Int?` on `PlayingSetState`.
   - Unify working-set volume & PR detection to exclude `.warmup` sets consistently across Profile charts and [`detectPersonalRecord`](TrackHitCore/Calculations.swift#L345-L442) (while keeping existing `CalculationsTests` green).
   - Add one shared static 263-exercise `ExerciseMetadata` table (`movementPattern`, `equipmentType`, `isCompound`, optional `secondaryMuscles`) over [`ExerciseCatalog.swift`](TrackHitCore/ExerciseCatalog.swift) that powers 6 features at once.

---

## Complete 12-Feature Proposal & Feasibility Matrix

### Pillar 1 — Live Smart Coaching & Progressive Overload

| # | Feature | What the User Sees (Real Data Example) | Feasibility & Effort | Engineering & UX Guardrails |
| :---: | :--- | :--- | :---: | :--- |
| **1** | **Adaptive Double-Progression Coach (`NEXT` Target + Plateau/Deload Radar)** | `TARGET 185×6 (+5 lb)` badge on the exercise card + 1-tap `NEXT 185` pill in `TactilePlateDialSheet`; dismissible banner only when 3+ sessions stall or systemic fatigue spikes. | **High** · `M` (`<0.5 ms`) | Extend `buildExerciseHistoryIndex` to track top-5 newest working sessions in the same O(N) pass; handle straight sets, ascending pyramids (`10/8/6`), and bodyweight rep-only progression; avoid 375pt ribbon overflow. |
| **2** | **Smart Warm-Up Ramp Generator** | 1-tap `"+ Warm-up for 225 lb"` ghost pill (and `...` menu) inserts `W 45×10 → W 135×5 → W 185×2` above Working Set 1 on heavy lifts (`≥ 95 lb / 45 kg`). | **High** · `S` (`<0.1 ms`) | Update `WorkoutStore.updateSet` Set-0 propagation to target `firstWorkingIndex` (only propagating to incomplete working sets), align `PREV` working-set-to-working-set, display working-set ordinals on badges, and shift `playingSet`/`dialSetIndex` on prepend. |
| **3** | **Live Session Pace & Volume Delta** | `VOL +6%` micro-badge on HUD label row (apples-to-apples on exercises started today) + `"+840 lb (+5.4%) vs Push Day · 6d ago · Avg rest 1:34"` on Summary. | **High** · `S` (`<0.05 ms`) | Cache baseline comparable session once on workout start (zero 1Hz scans); place `+6%` on the 8.5pt label row so 375pt HUD never overflows; pass precomputed `SummaryInsights` to `WorkoutSummaryView` & `ShareRenderer`. |

### Pillar 2 — Real-Data Milestones, Comparisons & Motivation

| # | Feature | What the User Sees (Real Data Example) | Feasibility & Effort | Engineering & UX Guardrails |
| :---: | :--- | :--- | :---: | :--- |
| **4** | **Tangible Real-World Weight Equivalents** | Workout Summary & shareable PNG: `"You moved 16,450 lbs — equivalent to a full-grown T-Rex"` · Profile KPI: `"1.2M lbs · ≈ 4.0 Blue Whales lifted"`. | **High** · `S` (`<0.01 ms`) | Pure static anchor table (lb & kg native); suppressed on Rest Days or `< 500 lb / 225 kg`; editorial SF Symbols + Public Sans styling; matched 2×2 KPI card heights. |
| **5** | **Strength Club & Plate Milestone Countdowns** | Compact `"ON DECK"` strip on Profile (`"5 lbs away from 2-Plate Bench (225 lb)"`, `"1,000 lb Club · 35 lb to go"`, `"2 sessions to 100 workouts"`) + unified gold unlock badge in `PRCelebrationOverlay`. | **High** · `S–M` (`<0.5 ms`) | Unit-native ladders (`135/225/315/405 lb` vs `60/100/140/180 kg`); uses actual lifted weight (`allTimePR`), not e1RM; embed `milestoneBadge` in `PersonalRecordEvent` so PR & milestone overlays never collide; never persist unlocks in Demo Mode. |
| **6** | **Personal Coach Digest, Session PR Recap & Weekly Rhythm** | Collapsible `"WEEKLY COACH NOTE"` (`"4 sessions · 8-wk rhythm · 68 hard sets (+8%) · 3 PRs · Fastest mover: Incline DB Press +6.2%"`) + gold `"2 NEW PRs"` ribbon on Summary & PNG share. | **High** · `M` (`<1.0 ms`) | Compute deduplicated `sessionPRs` in `finishWorkout` against `priorHistory` before inserting `finished`; Monday-first comeback-safe weekly rhythm with current-week grace (preserving `Calculations.calculateStreaks`). |

### Pillar 3 — Training Intelligence, Recovery & Balance

| # | Feature | What the User Sees (Real Data Example) | Feasibility & Effort | Engineering & UX Guardrails |
| :---: | :--- | :--- | :---: | :--- |
| **7** | **Muscle Readiness & Recovery Heatmap** | 4th metric (`Readiness`) inside `StrengthRadarCard`'s existing menu — 96h exponential decay (`Recency × Effective Sets`); tap any sector: `"Legs · 62% Recovering · 12 sets 34h ago"`. | **High** · `S` (`<0.5 ms`) | Swap `1M–1Y` range pills for `"LIVE · 96H RECOVERY"` badge when `.readiness` is selected; guard empty history; cache in `WorkoutStore` / `MuscleReadinessEngine` (shared with Feature #9). |
| **8** | **Weekly Effective Sets & Push/Pull Symmetry Audit** | Upgrades `StrengthRadarCard`'s insight pill (`"Push:Pull 1.45:1 · Back 4 sets short"`) into a clean sheet showing rolling 7-day `10–20 set` hypertrophy bars + Push/Pull balance. | **High** · `M` (`<0.5 ms`) | Uses 263-ID `ExerciseMetadata` so Deadlifts/RDLs aren't miscounted as Pull and Rear-Delts/Triceps split accurately; rolling 7-day window avoids false Monday-morning resets; keep sheet trigger reachable even when a radar sector is selected. |
| **9** | **Smart "Up Next" Routine Recommender** | Sleek `"UP NEXT"` badge + freshness hint (`"Back 96% fresh · 4d ago"`) directly inside the recommended card in `RoutinesListView`. | **High** · `S` (`<0.5 ms`) | Composite score (`45% Readiness + 35% Rotation Transition + 20% Recency`); cached in `WorkoutStore` (eliminates per-render `lastDoneDate` scans in `RoutinesListView`); softens to `"NEXT SESSION"` if user already trained today. |

### Pillar 4 — On-Device Utilities & iOS-Native Superpowers

| # | Feature | What the User Sees (Real Data Example) | Feasibility & Effort | Engineering & UX Guardrails |
| :---: | :--- | :--- | :---: | :--- |
| **10** | **Live Barbell Plate Calculator in `TactilePlateDialSheet`** | Fixed `24pt` barbell strip live at 120Hz while scrubbing weight: `[45][25][10]  45 + 25 + 10 / side · 45 lb bar` (tap bar chip to cycle `45/35/25 lb` or `20/15/10 kg`). | **Medium** · `S–M` (`<0.01 ms`) | Auto-shown only on barbell lifts in Weight mode (`≥ barWeight`); fixed `24pt` height preserves visibility on 667pt iPhones without sheet jumping; zero animated `ForEach` transitions during 120Hz scrolling; optional bar/plate prefs in `PersistedSettings`. |
| **11a** | **Pinned Exercise Form Cues & Session Notes** | 1-line pinned cue under exercise title (`"Pin #4 · 1s pause on chest"`) + session notes in Summary, History Detail, and PDF export. | **Medium** · `S` (`<0.1 ms`) | **Mandatory custom `init(from:)`** on `PersistedAppData` using `decodeIfPresent` (prevents decoding failure on existing `store_v2.json`) + full `BackupSchema` v1 normalizer, merge/replace, and `wipeAllData()` updates. |
| **11b** | **Superset / Giant-Set Pairing** | Paired cards share a `3pt` leading accent rail + `SUPERSET A` pill; Live Activity / Dynamic Island automatically alternates `A1 → B1 → Rest → A2`. | **Medium** · `M` (`<0.1 ms`) | Isolated from 11a due to round-robin `LiveActivityLogic.findNextIncompleteSet` state machine, reorder adjacency preservation, and orphan single-exercise group cleanup. |
| **12b** | **Siri `AppIntents` & Lock Screen `ControlWidget`** | `"Hey Siri, start Pull Day in TrackHit"` / `"Log a rest day in TrackHit"` + 1-tap Lock Screen / Action Button / Control Center Quick Start. | **High** · `M` | **Zero new entitlements.** Mirrors compact `[RoutineSummary]` into existing `group.com.trackhit.app` (without moving `store_v2.json`); uses `AppDependencyManager` for live `WorkoutStore` access and `\(.applicationName)` in all shortcut phrases. |
| **12a** | **Apple HealthKit Workout Sync** | Opt-in toggle in Settings writes completed sessions (`Traditional Strength Training` + estimated MET calories) via `HKWorkoutBuilder`. | **Caution** · `M` | Requires manually enabling **HealthKit** on `com.trackhit.app` in Apple Developer Portal + `NSHealthUpdateUsageDescription` in `Info.plist` + Privacy Policy update (Guideline 5.1.3) before TestFlight cloud signing; hard-guarded with `!useMock && !isDemoLaunch` + `HKMetadataKeyExternalUUID`. |

---

## Recommended Phased Rollout

### Phase 1 — Instant Daily Gym Impact *(Zero Schema Migration · Zero New Entitlements)*
- **Shared Core Foundation:** Static 263-ID `ExerciseMetadata` table + `restTimeTaken` fix (`PlayingSetState.restTakenSec`) + unified `excludeWarmups` analytics/PR volume + working-set `updateSet` / `PREV` / badge fixes + 5-session `buildExerciseHistoryIndex`.
- **Features:** **#1** Overload Coach, **#2** Smart Warm-Up Ramp, **#3** Live Pace & Volume Delta, **#4** Real-World Weight Equivalents, **#5** Strength Club & Plate Countdowns, **#10** Live Barbell Plate Calculator.
- **Risk:** Very low — zero migration, zero CI signing changes, immediate in-gym delight.

### Phase 2 — Recovery Intelligence, Personal Coach, Cues & OS Quick Start *(Additive Schema · Zero New Entitlements)*
- **Features:** **#7** Muscle Readiness Heatmap, **#8** Weekly Effective Sets & Push/Pull Symmetry, **#9** Smart `"UP NEXT"` Routine Recommender, **#6** Weekly Coach Digest + Session PR Recap + Weekly Rhythm, **#11a** Pinned Form Cues & Session Notes, **#12b** Siri `AppIntents` & Lock Screen `ControlWidget`.
- **Risk:** Low–Medium — additive `Codable` keys covered by `BackupAndMigrationTests`; zero Apple Developer Portal changes needed.

### Phase 3 — Superset Engine & Apple HealthKit *(Portal Capability Gate)*
- **Features:** **#11b** Superset Pairing + **#12a** Apple HealthKit Sync *(plus optional iOS 26 on-device `FoundationModels` copy polish for Feature #6)*.
- **Pre-Flight Gate:** Enable **HealthKit** on App ID `com.trackhit.app` in Apple Developer Portal, update the hosted Privacy Policy for Guideline 5.1.3, and validate `ios-testflight.yml` `-exportArchive` before tagging TestFlight.
