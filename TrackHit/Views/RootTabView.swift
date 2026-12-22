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

    @State private var selectedTab: AppTab = .routines
    @State private var routinesPath = NavigationPath()
    @State private var exercisesPath = NavigationPath()
    @State private var profilePath = NavigationPath()
    @State private var settingsPath = NavigationPath()
    @State private var scrollToTopToken: [AppTab: Int] = [:]

    private var showMiniAccessory: Bool {
        workoutStore.activeWorkout != nil && workoutStore.workoutDocked
    }

    private var showActiveWorkoutCover: Binding<Bool> {
        Binding(
            get: { workoutStore.activeWorkout != nil && !workoutStore.workoutDocked },
            set: { presented in
                if !presented && workoutStore.activeWorkout != nil {
                    workoutStore.workoutDocked = true
                }
            }
        )
    }

    private var showSummaryCover: Binding<Bool> {
        Binding(
            get: { workoutStore.completedWorkout != nil },
            set: { presented in
                if !presented {
                    workoutStore.dismissSummary()
                }
            }
        )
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
        configuredTabView
            .fullScreenCover(isPresented: showActiveWorkoutCover) {
                ActiveWorkoutView()
                    .environment(themeStore)
                    .environment(workoutStore)
                    .preferredColorScheme(themeStore.colorScheme)
            }
            .fullScreenCover(isPresented: showSummaryCover) {
                if let summary = workoutStore.completedWorkout {
                    WorkoutSummaryView(workout: summary, unit: workoutStore.unit) {
                        workoutStore.dismissSummary()
                    }
                    .environment(themeStore)
                    .preferredColorScheme(themeStore.colorScheme)
                }
            }
    }

    @ViewBuilder
    private var configuredTabView: some View {
        let base = TabView(selection: tabSelection) {
            NavigationStack(path: $routinesPath) {
                RoutinesListView(scrollToTopToken: scrollToTopToken[.routines] ?? 0)
            }
            .tabItem {
                Label("Routines", systemImage: "list.bullet.rectangle.portrait")
                    .accessibilityIdentifier("tab.routines")
            }
            .tag(AppTab.routines)

            NavigationStack(path: $exercisesPath) {
                CustomExercisesView(scrollToTopToken: scrollToTopToken[.exercises] ?? 0)
            }
            .tabItem {
                Label("Exercises", systemImage: "dumbbell.fill")
                    .accessibilityIdentifier("tab.exercises")
            }
            .tag(AppTab.exercises)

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
                            CalendarView()
                        case .dayDetail(let dateKey):
                            WorkoutDetailView(dateKey: dateKey)
                        }
                    }
            }
            .tabItem {
                Label("Profile", systemImage: "chart.xyaxis.line")
                    .accessibilityIdentifier("tab.profile")
            }
            .tag(AppTab.profile)

            NavigationStack(path: $settingsPath) {
                SettingsView(scrollToTopToken: scrollToTopToken[.settings] ?? 0)
            }
            .tabItem {
                Label("Settings", systemImage: "slider.horizontal.3")
                    .accessibilityIdentifier("tab.settings")
            }
            .tag(AppTab.settings)
        }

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
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.34, dampingFraction: 0.84), value: showMiniAccessory)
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
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.34, dampingFraction: 0.84), value: showMiniAccessory)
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
                    Capsule(style: .continuous)
                        .fill(themeStore.palette.surfaceColor.opacity(themeStore.isDark ? 0.88 : 0.92))
                )
                .trackHitGlass(in: Capsule(), interactive: true)
                .shadow(color: Color.black.opacity(themeStore.isDark ? 0.45 : 0.14), radius: 14, x: 0, y: 8)
        }
    }

    private var fullPill: some View {
        let palette = themeStore.palette
        let clock = workoutStore.clock
        let copy = LiveActivityLogic.miniWorkoutCopy(
            workout: workoutStore.activeWorkout,
            playingSet: workoutStore.playingSet
        )
        let restRemaining = workoutStore.isResting ? max(0, workoutStore.activeRestTargetSec - clock.restTimer) : 0
        let isCountingRest = workoutStore.isResting && restRemaining > 0
        let phaseColor: Color = workoutStore.playingSet != nil
            ? Color(hex: "#FF453A")
            : (isCountingRest ? Color(hex: "#389EFF") : palette.accentColor)

        return Button(action: onTap) {
            HStack(spacing: 12) {
                Circle()
                    .fill(phaseColor)
                    .frame(width: 9, height: 9)
                    .shadow(color: phaseColor.opacity(0.75), radius: 4)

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

                Group {
                    if workoutStore.playingSet != nil {
                        Text(Calculations.formatDuration(clock.setTimer))
                            .foregroundStyle(phaseColor)
                    } else if isCountingRest {
                        Text(LiveActivityLogic.formatRestClock(restRemaining))
                            .foregroundStyle(phaseColor)
                    } else {
                        Text(Calculations.formatDuration(clock.workoutDuration))
                            .foregroundStyle(palette.textColor)
                    }
                }
                .font(TrackHitTypography.ui(size: 14, weight: .bold))
                .monospacedDigit()

                Image(systemName: "chevron.up.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("miniWorkout.pill")
    }
}

@available(iOS 26.0, *)
private struct AdaptiveMiniWorkoutContent: View {
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let onTap: () -> Void

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let clock = workoutStore.clock
        let copy = LiveActivityLogic.miniWorkoutCopy(
            workout: workoutStore.activeWorkout,
            playingSet: workoutStore.playingSet
        )
        let restRemaining = workoutStore.isResting ? max(0, workoutStore.activeRestTargetSec - clock.restTimer) : 0
        let isCountingRest = workoutStore.isResting && restRemaining > 0
        let phaseColor: Color = workoutStore.playingSet != nil
            ? Color(hex: "#FF453A")
            : (isCountingRest ? Color(hex: "#389EFF") : palette.accentColor)

        Button(action: onTap) {
            if placement == .inline {
                HStack(spacing: 8) {
                    Circle()
                        .fill(phaseColor)
                        .frame(width: 7, height: 7)
                    Text(copy.heading)
                        .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Group {
                        if workoutStore.playingSet != nil {
                            Text(Calculations.formatDuration(clock.setTimer))
                                .foregroundStyle(phaseColor)
                        } else if isCountingRest {
                            Text(LiveActivityLogic.formatRestClock(restRemaining))
                                .foregroundStyle(phaseColor)
                        } else {
                            Text(Calculations.formatDuration(clock.workoutDuration))
                                .foregroundStyle(palette.textColor)
                        }
                    }
                    .font(TrackHitTypography.ui(size: 12, weight: .bold))
                    .monospacedDigit()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(palette.surfaceColor.opacity(isDark ? 0.88 : 0.92))
                )
                .contentShape(Capsule())
            } else {
                HStack(spacing: 12) {
                    Circle()
                        .fill(phaseColor)
                        .frame(width: 9, height: 9)
                        .shadow(color: phaseColor.opacity(0.75), radius: 4)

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

                    Group {
                        if workoutStore.playingSet != nil {
                            Text(Calculations.formatDuration(clock.setTimer))
                                .foregroundStyle(phaseColor)
                        } else if isCountingRest {
                            Text(LiveActivityLogic.formatRestClock(restRemaining))
                                .foregroundStyle(phaseColor)
                        } else {
                            Text(Calculations.formatDuration(clock.workoutDuration))
                                .foregroundStyle(palette.textColor)
                        }
                    }
                    .font(TrackHitTypography.ui(size: 14, weight: .bold))
                    .monospacedDigit()

                    Image(systemName: "chevron.up.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(palette.accentColor)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(palette.surfaceColor.opacity(isDark ? 0.88 : 0.92))
                )
                .contentShape(Capsule())
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("miniWorkout.pill")
    }
}
