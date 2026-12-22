# TrackHit Swift Migration & Preview Guide

This guide explains how to preview the compiled **TrackHit v2.0 (Native SwiftUI / iOS 26 Liquid Glass)** app built on the `swift-app` branch, how it maps to the legacy React Native app on `main`, and how to safely upgrade over your existing App Store v1.1 installation without losing any workout data.

---

## 1. How to View & Test the Compiled App

### Option A — Instant Browser Preview via Appetize.io (No Mac Needed)

GitHub Actions compiles a simulator `.app` bundle on every green run of **`iOS Swift CI`** and uploads it as an artifact (`TrackHit-Simulator-App`) ready for [Appetize.io](https://appetize.io).

1. Open the repository's **Actions** tab on GitHub and click the latest green **`iOS Swift CI`** run on the `swift-app` branch:
   `https://github.com/EMAYAN08/workout-tracker/actions/workflows/ios-swift-ci.yml`
2. Under **Artifacts**, download **`TrackHit-Simulator-App`** (or from a terminal with GitHub CLI: `gh run download <run-id> -n TrackHit-Simulator-App`).
3. Unzip the outer GitHub artifact wrapper if needed so you have **`TrackHit-Simulator.app.zip`** (a zip containing `TrackHit.app`).
4. Go to **[appetize.io/upload](https://appetize.io/upload)** (free tier works out of the box), upload **`TrackHit-Simulator.app.zip`**, and select **iOS** with an iPhone device on the newest available iOS version.
5. Open the generated Appetize link and tap **Tap to Play**.
   - **Tip:** Open **Settings → Demo Mode** inside the app to populate 90+ realistic workouts, routines, streaks, strength radar, and progression charts immediately.

> **Note on iOS version in Appetize:** Full iOS 26 Liquid Glass optics render when running on an iOS 26 runtime; on older Appetize iOS runtimes, TrackHit automatically uses its native SwiftUI frosted material fallback while preserving identical layout, animations, and functionality.

---

### Option B — Real iPhone via TestFlight (Best for Liquid Glass + Dynamic Island)

To experience real hardware haptics, **iOS 26 Liquid Glass**, **Dynamic Island / Live Activities**, **Lock Screen controls**, and **real data migration** over your installed v1.1 app:

#### Path B1: Xcode Cloud (No Mac Required)
1. In **App Store Connect → TrackHit → Xcode Cloud**, create a workflow pointing to branch **`swift-app`**.
2. Set the Xcode version to **Xcode 26 (latest)** and the Archive scheme to **`TrackHit`**.
3. Add a **TestFlight (Internal Testing Only)** post-action.
4. Trigger a build — Xcode Cloud builds directly from the committed `TrackHit.xcodeproj` (same Team ID `8863T44X4L`, Bundle ID `com.trackhit.app`, App Group `group.com.trackhit.app`, version `2.0.0` build `8`).
5. Install the TestFlight build on your iPhone over your existing App Store app.

#### Path B2: Local Mac with Xcode 26
1. Clone or pull the `swift-app` branch:
   ```bash
   git fetch origin
   git checkout swift-app
   open TrackHit.xcodeproj
   ```
2. In Xcode, select **Any iOS Device (arm64)** (or your plugged-in iPhone).
3. Either press **⌘R** to run directly on your device, or choose **Product → Archive → Distribute App → TestFlight & App Store**.

---

### Option C — Local iOS 26 Simulator in Xcode 26

```bash
git checkout swift-app
open TrackHit.xcodeproj
```

Choose **iPhone 17 Pro (iOS 26)** and press **⌘R**.
If you ever modify `project.yml`, regenerate the Xcode project with:

```bash
brew install xcodegen
./scripts/generate-project.sh
```

---

### Option D — CI Simulator Screenshots

Every `iOS Swift CI` run on `swift-app` executes `TrackHitUITests` on an iPhone 17 Pro (iOS 26.2) simulator and uploads **`ios26-simulator-screenshots`** (21 screenshots spanning Dark & Light themes, Routines, Routine Builder, Active Workout, Resting HUD, Custom Numpad, Docked Mini-Bar, Workout Summary, Custom Exercises, Profile Dashboard, Strength Radar, Progression & Duration Charts, Calendar History, Workout Detail, and Settings).

---

## 2. React Native → Native Swift Architecture Mapping

| Legacy React Native (`main`) | Native SwiftUI (`swift-app`) | Notes |
|---|---|---|
| `frontend/App.js` & navigation | `TrackHit/TrackHitApp.swift`, `Views/RootTabView.swift` | Native SwiftUI `TabView` (4 tabs) + floating Liquid Glass docked active-workout bar |
| `frontend/src/context/WorkoutContext.js` | `TrackHit/State/WorkoutStore.swift` | `@Observable @MainActor` store with live timer, rest timer, PR detection, and persistence |
| `frontend/src/context/ThemeContext.js` | `TrackHit/State/ThemeStore.swift`, `TrackHitCore/ThemeTokens.swift` | Dark/Light mode + custom chart accent palette + `VioletSans` brand typography |
| `frontend/src/data/exercises.js` | `TrackHitCore/ExerciseCatalog.swift` | All **263** built-in exercises preserved verbatim |
| `frontend/src/utils/calculations.js` | `TrackHitCore/Calculations.swift`, `ChartRange.swift` | Epley 1RM, lbs↔kg conversion, streaks, 6-axis muscle radar, bucketed charts |
| `frontend/src/utils/mockData.js` | `TrackHitCore/MockDataGenerator.swift` | Deterministic 90-day demo generator with progressive overload & balanced muscle groups |
| `frontend/src/utils/storage.js` / AsyncStorage | `TrackHitCore/PersistenceStore.swift`, `LegacyAsyncStorageMigrator.swift` | Native JSON persistence in App Group + automatic one-time migration from `RCTAsyncLocalStorage_V1` |
| `frontend/src/screens/RoutinesScreen.js` | `TrackHit/Views/Routines/RoutinesListView.swift`, `RoutineBuilderView.swift`, `ExerciseSearchSheet.swift` | Glass cards, routine color picker, exercise search, drag-to-reorder |
| `frontend/src/screens/ActiveWorkoutScreen.js` | `TrackHit/Views/WorkoutFlow/ActiveWorkoutView.swift`, `CustomNumpadOverlay.swift`, `PRCelebrationOverlay.swift`, `WorkoutSummaryView.swift` | Morphing Ready/In-Set/Rest HUD, tactile custom numpad, PR confetti overlay, PNG share card |
| `frontend/src/screens/ExercisesScreen.js` | `TrackHit/Views/Exercises/CustomExercisesView.swift`, `CustomExerciseEditorView.swift` | Muscle filter chips, search, custom exercise CRUD |
| `frontend/src/screens/ProfileScreen.js` | `TrackHit/Views/Profile/DashboardView.swift`, `ConsistencyMapCard.swift`, `StrengthRadarCard.swift`, `ProgressionCharts.swift`, `WorkoutDurationChartCard.swift` | Swift Charts with interactive selection callouts & smooth range pills |
| `frontend/src/screens/CalendarScreen.js` & `WorkoutDetailScreen.js` | `TrackHit/Views/History/CalendarView.swift`, `WorkoutDetailView.swift` | Interactive month grid + full editable workout detail sheet |
| `frontend/src/screens/SettingsScreen.js` | `TrackHit/Views/Settings/SettingsView.swift`, `ColorPickerSheet.swift` | Theme, unit, rest target, chart color, Demo Mode, JSON backup export/import |
| `frontend/targets/widget/` | `Shared/TrackHitActivityAttributes.swift`, `Shared/TrackHitActionIntent.swift`, `TrackHitWidget/` | Interactive Dynamic Island & Lock Screen Live Activity + Consistency Home Screen Widget |
| Expo Notifications | `TrackHit/Services/NotificationService.swift` | Native `UNUserNotificationCenter` with actionable `Start Next Set` / `Dismiss` buttons |

---

## 3. Zero-Data-Loss Upgrade Checklist (v1.1 → v2.0)

Before installing the v2.0 TestFlight build over your live v1.1 App Store app:

1. **Take a safety backup in v1.1 first:** Open your current TrackHit app → **Settings → Export Backup** and save the `.json` file to iCloud Drive / Files. (TrackHit v2.0 uses the exact same `BackupSchema` v1 format, so you can re-import it anytime.)
2. **Verify upgrade identifiers match App Store v1.1:**
   - Bundle ID: `com.trackhit.app` (matches)
   - App Group: `group.com.trackhit.app` (matches)
   - Team ID: `8863T44X4L` (matches)
   - Version / Build: `2.0.0` / `8` (higher than live `1.1.0` / `7`)
   - Deployment Target: `iOS 18.0` (preserves compatibility with existing iOS 18/19 users while enabling iOS 26 Liquid Glass)
3. **Automatic AsyncStorage Migration:** On first launch, `LegacyAsyncStorageMigrator` automatically scans the app container's `RCTAsyncLocalStorage_V1` directory (both inline `manifest.json` entries and MD5-hashed overflow files) for:
   - `trackit_local_v1` (routines, workout history, custom exercises)
   - `trackit_theme` (mode & custom chart accent)
   - `workout_unit`, `workout_rest_target`, `workout_mock_on`
   - `workout_active`, `workout_duration`, `workout_last_set_time`, `workout_playing_set`
4. **Post-upgrade smoke check on your iPhone:**
   - Confirm all your routines, past workouts on the History calendar, and custom exercises appear immediately.
   - Start a routine, log a set, lock the phone, and verify the **Live Activity / Dynamic Island** rest countdown and **Rest is over** notification fire cleanly.
   - Add the **TrackHit Consistency** widget to your Home Screen and verify it mirrors your heatmap.
   - Test **Settings → Export Backup** and confirm the exported JSON is valid.

---

## 4. GitHub Actions CI Notes

- `.github/workflows/ios-swift-ci.yml` defaults to `macos-15` and automatically selects **Xcode 26+** (`/Applications/Xcode_26.3.app`) with the **iPhone 17 Pro (iOS 26.2)** simulator.
- Why `macos-15` instead of `macos-26`? GitHub's `macos-26` arm64 runner pool currently experiences multi-minute capacity queues, whereas `macos-15` acquires a runner within seconds and already ships Xcode 26.3 + iOS 26.2 simulators.
- You can manually dispatch the workflow with any runner label (`macos-15`, `macos-26-intel`, `xcode-27`, `macos-26`) from **Actions → iOS Swift CI → Run workflow**.
