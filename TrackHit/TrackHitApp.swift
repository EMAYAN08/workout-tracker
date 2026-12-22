import SwiftUI
import TrackHitCore

@main
struct TrackHitApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var themeStore: ThemeStore
    @State private var workoutStore: WorkoutStore
    @State private var showSplash: Bool

    private let isUITesting: Bool
    private let isDemoMode: Bool
    private let forcedScheme: AppColorScheme?

    init() {
        let args = ProcessInfo.processInfo.arguments
        let uiTesting = args.contains("-UITesting")
        let demoMode = args.contains("-DemoMode")
        let forced: AppColorScheme? = args.contains("-DarkMode")
            ? .dark
            : (args.contains("-LightMode") ? .light : nil)

        self.isUITesting = uiTesting
        self.isDemoMode = demoMode
        self.forcedScheme = forced

        let theme = ThemeStore()
        let workout = WorkoutStore(themeStore: theme)
        _themeStore = State(initialValue: theme)
        _workoutStore = State(initialValue: workout)
        _showSplash = State(initialValue: !uiTesting)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()
                    .environment(themeStore)
                    .environment(workoutStore)
                    .preferredColorScheme(themeStore.colorScheme)
                    .tint(themeStore.palette.accentColor)
                    .task {
                        guard !workoutStore.hydrated else { return }
                        workoutStore.hydrate(
                            demoMode: isDemoMode,
                            forcedScheme: forcedScheme,
                            skipPermissions: isUITesting
                        )
                    }
                    .onChange(of: scenePhase) { _, newPhase in
                        if newPhase == .active && workoutStore.hydrated {
                            workoutStore.handleSceneDidBecomeActive()
                        }
                    }
                    .onChange(of: themeStore.settings) { _, _ in
                        if workoutStore.hydrated {
                            workoutStore.syncWidget()
                        }
                    }
                    .onOpenURL { url in
                        // Deep links from widget / Live Activity ("trackit://")
                        if url.scheme == "trackit" {
                            if workoutStore.activeWorkout != nil {
                                workoutStore.workoutDocked = false
                            }
                        }
                    }

                if showSplash {
                    WelcomeSplashView(palette: themeStore.palette, isDark: themeStore.isDark) {
                        withAnimation(.easeOut(duration: 0.4)) {
                            showSplash = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(100)
                }
            }
        }
    }
}
