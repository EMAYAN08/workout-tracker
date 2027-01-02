import SFGiant
import SwiftUI
import TrackHitCore

enum AppTab: Hashable {
    case routines
    case exercises
    case profile
    case settings
}

struct RootTabView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedTab: AppTab = .routines
    @State private var routinesPath = NavigationPath()
    @State private var exercisesPath = NavigationPath()
    @State private var profilePath = NavigationPath()
    @State private var settingsPath = NavigationPath()
    @State private var scrollToTopToken: [AppTab: Int] = [:]
    @Namespace private var calendarZoomNamespace

    private var showMiniAccessory: Bool {
        workoutStore.activeWorkout != nil && workoutStore.workoutDocked
    }

    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { selectedTab },
            set: { next in
                if next == selectedTab {
                    popToRootAndScrollTop(next)
                } else {
                    HapticEngine.selection()
                    selectedTab = next
                }
            }
        )
    }

    var body: some View {
        @Bindable var workoutStore = workoutStore

        configuredTabView
            .fullScreenCover(isPresented: $workoutStore.isActiveWorkoutPresented) {
                ActiveWorkoutView()
                    .environment(themeStore)
                    .environment(workoutStore)
                    .preferredColorScheme(themeStore.colorScheme)
            }
            .fullScreenCover(item: $workoutStore.completedWorkout) { summary in
                WorkoutSummaryView(workout: summary, unit: workoutStore.unit) {
                    workoutStore.dismissSummary()
                }
                .environment(themeStore)
                .preferredColorScheme(themeStore.colorScheme)
            }
    }

    @ViewBuilder
    private var configuredTabView: some View {
        let base = TabView(selection: tabSelection) {
            Tab(value: AppTab.routines) {
                NavigationStack(path: $routinesPath) {
                    RoutinesListView(scrollToTopToken: scrollToTopToken[.routines] ?? 0)
                }
            } label: {
                Label {
                    Text("Routines")
                } icon: {
                    SFName(.clipboard(container: .dumbbell)).nativeImage()
                        ?? Image(systemName: "list.bullet.rectangle.portrait")
                }
                .accessibilityIdentifier("tab.routines")
            }

            Tab(value: AppTab.exercises) {
                NavigationStack(path: $exercisesPath) {
                    CustomExercisesView(scrollToTopToken: scrollToTopToken[.exercises] ?? 0)
                }
            } label: {
                Label {
                    Text("Exercises")
                } icon: {
                    Image(sfGiant: .dumbbell.fill)
                }
                .accessibilityIdentifier("tab.exercises")
            }

            Tab(value: AppTab.profile) {
                NavigationStack(path: $profilePath) {
                    DashboardView(
                        scrollToTopToken: scrollToTopToken[.profile] ?? 0,
                        onOpenSettings: {
                            HapticEngine.selection()
                            selectedTab = .settings
                        }
                    )
                    .navigationDestination(for: ProfileDestination.self) { destination in
                        switch destination {
                        case .calendar:
                            CalendarView(zoomNamespace: calendarZoomNamespace)
                        case .dayDetail(let dateKey):
                            WorkoutDetailView(dateKey: dateKey, zoomNamespace: calendarZoomNamespace)
                        }
                    }
                }
            } label: {
                Label {
                    Text("Profile")
                } icon: {
                    Image(sfGiant: .chart.bar.and.line)
                }
                .accessibilityIdentifier("tab.profile")
            }

            Tab(value: AppTab.settings) {
                NavigationStack(path: $settingsPath) {
                    SettingsView(scrollToTopToken: scrollToTopToken[.settings] ?? 0)
                }
            } label: {
                Label {
                    Text("Settings")
                } icon: {
                    Image(sfGiant: .slider)
                }
                .accessibilityIdentifier("tab.settings")
            }
        }

        let transition: AnyTransition = reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)

        if #available(iOS 26.1, *) {
            base
                .tabBarMinimizeBehavior(.never)
                .tabViewBottomAccessory(isEnabled: showMiniAccessory) {
                    MiniWorkoutAccessoryView(isInlineAdaptive: true) {
                        HapticEngine.medium()
                        workoutStore.workoutDocked = false
                    }
                }
        } else if #available(iOS 26.0, *) {
            base
                .tabBarMinimizeBehavior(.never)
                .overlay(alignment: .bottom) {
                    if showMiniAccessory {
                        MiniWorkoutAccessoryView(isInlineAdaptive: false) {
                            HapticEngine.medium()
                            workoutStore.workoutDocked = false
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 64)
                        .transition(transition)
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84), value: showMiniAccessory)
        } else {
            base
                .overlay(alignment: .bottom) {
                    if showMiniAccessory {
                        MiniWorkoutAccessoryView(isInlineAdaptive: false) {
                            HapticEngine.medium()
                            workoutStore.workoutDocked = false
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 58)
                        .transition(transition)
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84), value: showMiniAccessory)
        }
    }

    private func popToRootAndScrollTop(_ tab: AppTab) {
        HapticEngine.light()
        switch tab {
        case .routines:
            routinesPath = NavigationPath()
        case .exercises:
            exercisesPath = NavigationPath()
        case .profile:
            profilePath = NavigationPath()
        case .settings:
            settingsPath = NavigationPath()
        }
        scrollToTopToken[tab, default: 0] += 1
    }
}

// MARK: - Profile Navigation Destinations

enum ProfileDestination: Hashable {
    case calendar
    case dayDetail(String)
}

// MARK: - Mini Workout Accessory Pill

struct MiniWorkoutAccessoryView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let isInlineAdaptive: Bool
    let onTap: () -> Void

    var body: some View {
        if isInlineAdaptive {
            if #available(iOS 26.0, *) {
                AdaptiveMiniWorkoutContent(onTap: onTap)
            } else {
                fullPill
            }
        } else {
            fullPill
                .background(
                    themeStore.palette.surfaceColor.opacity(themeStore.isDark ? 0.88 : 0.92),
                    in: .capsule
                )
                .trackHitGlass(in: Capsule(), interactive: true)
                .shadow(color: Color.black.opacity(themeStore.isDark ? 0.45 : 0.14), radius: 14, x: 0, y: 8)
        }
    }

    private var timerDisplay: (text: String, phaseName: String, color: Color) {
        let palette = themeStore.palette
        let clock = workoutStore.clock
        let restRemaining = workoutStore.isResting ? max(0, workoutStore.activeRestTargetSec - clock.restTimer) : 0
        let isCountingRest = workoutStore.isResting && restRemaining > 0
        if workoutStore.playingSet != nil {
            return (Calculations.formatDuration(clock.setTimer), "In set", Color(hex: "#FF453A"))
        } else if isCountingRest {
            return (LiveActivityLogic.formatRestClock(restRemaining), "Resting", Color(hex: "#389EFF"))
        } else {
            return (Calculations.formatDuration(clock.workoutDuration), "Workout active", palette.textColor)
        }
    }

    private var fullPill: some View {
        let palette = themeStore.palette
        let copy = LiveActivityLogic.miniWorkoutCopy(
            workout: workoutStore.activeWorkout,
            playingSet: workoutStore.playingSet
        )
        let display = timerDisplay
        let dotColor: Color = display.phaseName == "Workout active" ? palette.accentColor : display.color

        return Button(action: onTap) {
            HStack(spacing: 12) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 9, height: 9)
                    .shadow(color: dotColor.opacity(0.75), radius: 4)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(copy.heading)
                        .font(TrackHitTypography.ui(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    Text(copy.detail)
                        .font(TrackHitTypography.ui(size: 11, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(display.text)
                    .foregroundStyle(display.color)
                    .font(TrackHitTypography.ui(size: 14, weight: .bold))
                    .monospacedDigit()

                Image(systemName: "chevron.up.circle.fill")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(palette.accentColor)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(display.phaseName), \(copy.heading), \(copy.detail), \(display.text)")
        .accessibilityHint("Opens active workout")
        .accessibilityInputLabels(["Resume workout", "Active workout", copy.heading])
        .accessibilityIdentifier("miniWorkout.pill")
    }
}

@available(iOS 26.0, *)
private struct AdaptiveMiniWorkoutContent: View {
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let onTap: () -> Void

    private var timerDisplay: (text: String, phaseName: String, color: Color) {
        let palette = themeStore.palette
        let clock = workoutStore.clock
        let restRemaining = workoutStore.isResting ? max(0, workoutStore.activeRestTargetSec - clock.restTimer) : 0
        let isCountingRest = workoutStore.isResting && restRemaining > 0
        if workoutStore.playingSet != nil {
            return (Calculations.formatDuration(clock.setTimer), "In set", Color(hex: "#FF453A"))
        } else if isCountingRest {
            return (LiveActivityLogic.formatRestClock(restRemaining), "Resting", Color(hex: "#389EFF"))
        } else {
            return (Calculations.formatDuration(clock.workoutDuration), "Workout active", palette.textColor)
        }
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let copy = LiveActivityLogic.miniWorkoutCopy(
            workout: workoutStore.activeWorkout,
            playingSet: workoutStore.playingSet
        )
        let display = timerDisplay
        let dotColor: Color = display.phaseName == "Workout active" ? palette.accentColor : display.color

        Button(action: onTap) {
            if placement == .inline {
                HStack(spacing: 8) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(copy.heading)
                        .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(display.text)
                        .foregroundStyle(display.color)
                        .font(TrackHitTypography.ui(size: 12, weight: .bold))
                        .monospacedDigit()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(palette.surfaceColor.opacity(isDark ? 0.88 : 0.92), in: .capsule)
                .contentShape(.capsule)
            } else {
                HStack(spacing: 12) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 9, height: 9)
                        .shadow(color: dotColor.opacity(0.75), radius: 4)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(copy.heading)
                            .font(TrackHitTypography.ui(size: 13, weight: .semibold))
                            .foregroundStyle(palette.textColor)
                            .lineLimit(1)
                        Text(copy.detail)
                            .font(TrackHitTypography.ui(size: 11, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Text(display.text)
                        .foregroundStyle(display.color)
                        .font(TrackHitTypography.ui(size: 14, weight: .bold))
                        .monospacedDigit()

                    Image(systemName: "chevron.up.circle.fill")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(palette.accentColor)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(palette.surfaceColor.opacity(isDark ? 0.88 : 0.92), in: .capsule)
                .contentShape(.capsule)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(display.phaseName), \(copy.heading), \(copy.detail), \(display.text)")
        .accessibilityHint("Opens active workout")
        .accessibilityInputLabels(["Resume workout", "Active workout", copy.heading])
        .accessibilityIdentifier("miniWorkout.pill")
    }
}
