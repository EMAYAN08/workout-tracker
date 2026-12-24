import Combine
import CoreText
import SwiftUI
import TrackHitCore
import UIKit

extension Notification.Name {
    static let trackHitReplaySplash = Notification.Name("com.trackhit.replaySplash")
}

@main
struct TrackHitApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var themeStore: ThemeStore
    @State private var workoutStore: WorkoutStore
    @State private var showSplash: Bool
    @State private var splashReplayId = UUID()

    private let isUITesting: Bool
    private let isDemoMode: Bool
    private let forcedScheme: AppColorScheme?

    init() {
        Self.ensureBrandFontRegistered()
        Self.configureNavigationBarTypography()
        Self.configureScrollViewAppearance()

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

        // Pre-sync persisted theme, audio, and haptic preferences before the first frame
        // so WelcomeSplashView honors user settings (and stays silent during -UITesting)
        // before its launch choreography triggers at t = 0.24s.
        let savedSettings = PersistenceIO.queue.sync {
            workout.persistence.loadSettings()
        }
        theme.applyLoaded(savedSettings.themeSettings, forcedScheme: forced)
        workout.plateSoundEnabled = savedSettings.plateSoundEnabled
        workout.hapticsEnabled = savedSettings.hapticsEnabled

        let audioEnabled = !uiTesting && savedSettings.plateSoundEnabled
        let hapticsEnabled = !uiTesting && savedSettings.hapticsEnabled
        PlateAudioEngine.shared.isEnabled = audioEnabled
        HapticEngine.isEnabled = hapticsEnabled
        if audioEnabled {
            PlateAudioEngine.shared.warmUpIfNeeded()
        }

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
                    .environment(\.trackHitHighContrast, themeStore.isHighContrast)
                    .preferredColorScheme(themeStore.colorScheme)
                    .tint(themeStore.palette.accentColor)
                    .task {
                        guard !workoutStore.hydrated else { return }
                        workoutStore.hydrate(
                            demoMode: isDemoMode,
                            forcedScheme: forcedScheme,
                            skipPermissions: isUITesting
                        )
                        if isUITesting {
                            PlateAudioEngine.shared.isEnabled = false
                            HapticEngine.isEnabled = false
                        } else if workoutStore.plateSoundEnabled {
                            PlateAudioEngine.shared.warmUpIfNeeded()
                        }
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
                    WelcomeSplashView(palette: themeStore.lightPalette, isDark: false) {
                        withAnimation(.easeOut(duration: 0.4)) {
                            showSplash = false
                        }
                    }
                    .preferredColorScheme(.light)
                    .id(splashReplayId)
                    .transition(.opacity)
                    .zIndex(100)
                }
            }
            .preferredColorScheme(showSplash ? .light : themeStore.colorScheme)
            .onReceive(NotificationCenter.default.publisher(for: .trackHitReplaySplash)) { _ in
                if !isUITesting && workoutStore.plateSoundEnabled {
                    PlateAudioEngine.shared.warmUpIfNeeded()
                }
                splashReplayId = UUID()
                withAnimation(.easeIn(duration: 0.2)) {
                    showSplash = true
                }
            }
        }
    }

    // MARK: - Font Registration, Navigation Bar & ScrollView Appearance

    private static func ensureBrandFontRegistered() {
        let names = [
            ThemeTokens.fontName,
            ThemeTokens.uiFontRegular,
            ThemeTokens.uiFontMedium,
            ThemeTokens.uiFontSemibold,
            ThemeTokens.uiFontBold,
        ]
        let files = [
            "VioletSans-Regular",
            "PublicSans-Regular",
            "PublicSans-Medium",
            "PublicSans-SemiBold",
            "PublicSans-Bold",
        ]
        for (name, file) in zip(names, files) {
            if UIFont(name: name, size: 17) != nil { continue }
            let candidates: [URL?] = [
                Bundle.main.url(forResource: file, withExtension: "ttf"),
                Bundle.main.url(forResource: file, withExtension: "ttf", subdirectory: "Fonts"),
                Bundle.main.url(forResource: file, withExtension: "ttf", subdirectory: "Resources/Fonts"),
            ]
            for candidate in candidates {
                if let url = candidate {
                    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
                    if UIFont(name: name, size: 17) != nil { break }
                }
            }
        }
    }

    private static func configureNavigationBarTypography() {
        let largeFont = UIFont(name: ThemeTokens.fontName, size: 34)
            ?? UIFont.systemFont(ofSize: 34, weight: .bold)
        let inlineFont = UIFont(name: ThemeTokens.fontName, size: 18)
            ?? UIFont.systemFont(ofSize: 18, weight: .semibold)

        let largeAttrs: [NSAttributedString.Key: Any] = [
            .font: largeFont,
            .kern: -0.6,
        ]
        let inlineAttrs: [NSAttributedString.Key: Any] = [
            .font: inlineFont,
            .kern: -0.2,
        ]

        let clear = UINavigationBarAppearance()
        clear.configureWithTransparentBackground()
        clear.shadowColor = .clear
        clear.shadowImage = UIImage()
        clear.backgroundColor = .clear
        clear.largeTitleTextAttributes = largeAttrs
        clear.titleTextAttributes = inlineAttrs

        let navBar = UINavigationBar.appearance()
        navBar.largeTitleTextAttributes = largeAttrs
        navBar.titleTextAttributes = inlineAttrs
        navBar.standardAppearance = clear
        navBar.scrollEdgeAppearance = clear
        navBar.compactAppearance = clear
    }

    private static func configureScrollViewAppearance() {
        UIScrollView.appearance().showsVerticalScrollIndicator = false
        UIScrollView.appearance().showsHorizontalScrollIndicator = false
    }
}
