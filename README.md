# TrackHit (Native SwiftUI — iOS 26 Liquid Glass)

A private, local-first workout logger rewritten completely from React Native / Expo to native **Swift & SwiftUI**, designed for **iOS 26 Liquid Glass** with interactive Live Activities, Dynamic Island support, Home Screen widgets, and seamless data migration from TrackHit v1.x.

Routines, sets, rest timers, history, and progression analytics stay 100% on your iPhone. No account. No cloud. No ads.

<p>
  <a href="https://apps.apple.com/ca/app/trackhit/id6813176338"><img src="docs/assets/app-store-badge.png" alt="Download on the App Store" height="54"></a>
  &nbsp;&nbsp;
  <a href="https://emayan08.github.io/workout-tracker/"><img src="docs/assets/icon.png" alt="TrackHit website" height="54"></a>
</p>

[App Store](https://apps.apple.com/ca/app/trackhit/id6813176338) · [Website](https://emayan08.github.io/workout-tracker/) · [Preview & Migration Guide](PREVIEW_AND_MIGRATION_GUIDE.md)

---

## Branch & Release Metadata

| | |
|---|---|
| Branch | **`swift-app`** (legacy React Native app remains untouched on `main`) |
| Version | `2.0.0` (Build `8` — upgrades cleanly over App Store `1.1.0` build `7`) |
| Bundle ID | `com.trackhit.app` |
| Widget Bundle ID | `com.trackhit.app.widget` |
| App Group | `group.com.trackhit.app` |
| Development Team | `8863T44X4L` |
| Deployment Target | iOS 18.0+ (compiled with Xcode 26 SDK; iOS 26 Liquid Glass with graceful iOS 18/19 fallback) |
| Platform | iPhone |

---

## Preview the Compiled App

See **[PREVIEW_AND_MIGRATION_GUIDE.md](PREVIEW_AND_MIGRATION_GUIDE.md)** for full step-by-step instructions to:

1. **Run in your browser via Appetize.io** using the `TrackHit-Simulator-App` artifact from GitHub Actions (`iOS Swift CI`).
2. **Install on your iPhone via TestFlight** (Xcode Cloud or local Xcode Archive) directly over your App Store v1.1 installation with automatic AsyncStorage data migration.
3. **Open locally in Xcode 26** via the committed [`TrackHit.xcodeproj`](TrackHit.xcodeproj).

---

## Architecture

| Path | Target / Role |
|---|---|
| [`TrackHitCore/`](TrackHitCore/) | Pure Swift framework: domain models, 263-exercise catalog, Epley 1RM / volume / streak / radar / chart calculations, `PersistenceStore`, JSON backup v1 codec, `LegacyAsyncStorageMigrator`, `MockDataGenerator`, and widget/Live Activity state logic |
| [`TrackHit/`](TrackHit/) | SwiftUI app: iOS 26 Liquid Glass design system (`LiquidGlassModifiers`, `AmbientBackdrop`, `HapticEngine`), `@Observable` stores (`WorkoutStore`, `ThemeStore`), all 4 tabs (`Routines`, `Exercises`, `Profile`, `Settings`), active workout HUD, custom numpad, PR celebrations, workout summary & PNG share renderer |
| [`Shared/`](Shared/) | Shared `TrackHitActivityAttributes` and `TrackHitActionIntent` (`AppIntents`) for interactive Dynamic Island & Lock Screen controls |
| [`TrackHitWidget/`](TrackHitWidget/) | WidgetKit extension: interactive Live Activity (Dynamic Island compact, minimal, expanded, and Lock Screen banner) + 2-month Consistency Heatmap Home Screen widget |
| [`TrackHitTests/`](TrackHitTests/) | 39 XCTest unit tests covering calculations, backup round-trip, AsyncStorage MD5 migration, mock data generation, and Live Activity logic |
| [`TrackHitUITests/`](TrackHitUITests/) | Automated XCUITest flow covering Dark & Light modes and capturing 21 iPhone 17 Pro (iOS 26) screenshots on CI |
| [`project.yml`](project.yml) & [`scripts/generate-project.sh`](scripts/generate-project.sh) | XcodeGen project spec and regeneration script |
| [`TrackHit.xcodeproj/`](TrackHit.xcodeproj/) | Ready-to-open Xcode project |
| [`.github/workflows/ios-swift-ci.yml`](.github/workflows/ios-swift-ci.yml) | Automated macOS build, unit & UI test runner, screenshot exporter, and Appetize.io simulator `.app.zip` publisher |
| [`docs/`](docs/) | Marketing site, privacy policy, support, and feedback (GitHub Pages deploys from `main`) |

---

## Local Development

### Open directly in Xcode 26

```bash
open TrackHit.xcodeproj
```

Select the **TrackHit** scheme and run on any iOS 26 iPhone simulator (e.g. **iPhone 17 Pro**) or a connected iPhone.

### Regenerate `TrackHit.xcodeproj` after editing `project.yml`

```bash
brew install xcodegen
./scripts/generate-project.sh
```

### Run tests from the command line

```bash
xcodebuild test \
  -project TrackHit.xcodeproj \
  -scheme TrackHit \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

---

## Features

- **Liquid Glass UI (iOS 26)**: Native `.glassEffect(...)`, `GlassEffectContainer` morphing, floating tab bar, and translucent rest/in-set HUDs with clean material fallback on iOS 18–19.
- **Real-Time Live Activities & Dynamic Island**: Live elapsed timer, rest countdown ring, next-set details, and interactive **Start Set / Done Set / Skip Rest** buttons powered by `AppIntents` + `ActivityKit`.
- **Actionable Local Notifications**: Rest-complete banners with foreground **Start Next Set** and **Dismiss** actions.
- **Full Feature Parity**:
  - 263 built-in exercises + custom exercise builder
  - Routine builder with 8 semantic routine colors, drag-to-reorder, and empty rest-day sessions
  - Active workout logger with custom numeric keypad (`+2.5 / -2.5`, `+1 / -1`, decimal, backspace), set tags (`W` Warmup, `D` Dropset, `F` Failure), swipe-to-delete, live PR celebrations, and docked mini-bar
  - Profile analytics: KPI cards, 2-month Consistency Heatmap (with PNG share), 6-muscle Strength Radar (`1M / 3M / 6M / 1Y`), Exercise Progression (Est. 1RM & Volume), Max Weight, and Workout Duration charts
  - Calendar history, editable past workouts, Dark/Light themes, custom chart accent palette, Demo Mode, and 100% compatible JSON backup export/import
- **Automatic v1.x Data Migration**: On first launch over an existing React Native installation, `LegacyAsyncStorageMigrator` reads `RCTAsyncLocalStorage_V1` (including `manifest.json` and MD5-hashed overflow files) and imports your routines, workout history, custom exercises, theme, weight unit, rest timer target, and any active in-progress workout.

---

## Author

Emayan Vadivel — [LinkedIn](https://www.linkedin.com/in/emayan-vadivel/) · [emayanramalingam@gmail.com](mailto:emayanramalingam@gmail.com)
