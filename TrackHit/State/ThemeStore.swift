import Foundation
import Observation
import SwiftUI
import TrackHitCore

@MainActor
@Observable
final class ThemeStore {
    var settings: ThemeSettings
    var schemeOverride: AppColorScheme?

    private(set) var palette: ResolvedPalette
    private(set) var lightPalette: ResolvedPalette

    @ObservationIgnored private let persistence: PersistenceStore
    @ObservationIgnored private let persistenceActor: PersistenceActor
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init(
        persistence: PersistenceStore = PersistenceStore(),
        persistenceActor: PersistenceActor? = nil
    ) {
        self.persistence = persistence
        self.persistenceActor = persistenceActor ?? PersistenceActor(store: persistence)
        let initial = ThemeSettings.defaultSettings
        self.settings = initial
        self.palette = ThemeTokens.resolvePalette(
            scheme: initial.scheme,
            accentId: initial.accentId,
            chartId: initial.accentId,
            customAccentHex: initial.accentHex,
            customChartHex: initial.accentHex,
            highContrast: initial.highContrast
        )
        self.lightPalette = ThemeTokens.resolvePalette(
            scheme: .light,
            accentId: initial.accentId,
            chartId: initial.accentId,
            customAccentHex: initial.accentHex,
            customChartHex: initial.accentHex
        )
    }

    deinit {
        saveTask?.cancel()
    }

    var effectiveScheme: AppColorScheme {
        schemeOverride ?? settings.scheme
    }

    var isDark: Bool {
        effectiveScheme == .dark
    }

    var isHighContrast: Bool {
        settings.highContrast
    }

    var highContrastSetting: Bool {
        get { isHighContrast }
        set {
            HapticEngine.selection()
            setHighContrast(newValue)
        }
    }

    var colorScheme: ColorScheme {
        isDark ? .dark : .light
    }

    private func rebuildPalettes() {
        let next = ThemeTokens.resolvePalette(
            scheme: effectiveScheme,
            accentId: settings.accentId,
            chartId: settings.accentId,
            customAccentHex: settings.accentHex,
            customChartHex: settings.accentHex,
            highContrast: settings.highContrast
        )
        if next != palette {
            palette = next
        }
        let nextLight = ThemeTokens.resolvePalette(
            scheme: .light,
            accentId: settings.accentId,
            chartId: settings.accentId,
            customAccentHex: settings.accentHex,
            customChartHex: settings.accentHex
        )
        if nextLight != lightPalette {
            lightPalette = nextLight
        }
    }

    var currentThemeLabel: String {
        if settings.accentId == ThemeTokens.customColorId {
            return settings.accentHex.isEmpty ? "Custom" : settings.accentHex.uppercased()
        }
        return ThemeTokens.accentSwatches.first(where: { $0.id == settings.accentId })?.label ?? "Steel"
    }

    var currentAccentLabel: String {
        currentThemeLabel
    }

    var currentChartLabel: String {
        currentThemeLabel
    }

    func applyLoaded(_ loaded: ThemeSettings, forcedScheme: AppColorScheme? = nil) {
        settings = loaded
        schemeOverride = forcedScheme
        rebuildPalettes()
    }

    func setScheme(_ scheme: AppColorScheme) {
        schemeOverride = nil
        settings.scheme = scheme
        rebuildPalettes()
        persistNow()
    }

    func toggleTheme() {
        setScheme(effectiveScheme == .dark ? .light : .dark)
    }

    func setHighContrast(_ enabled: Bool) {
        guard settings.highContrast != enabled else { return }
        settings.highContrast = enabled
        rebuildPalettes()
        persistNow()
    }

    func setThemeColor(id: String) {
        settings.accentId = id
        settings.chartId = id
        rebuildPalettes()
        persistNow()
    }

    var recentCustomHexes: [String] {
        settings.recentCustomHexes
    }

    func setThemeCustomColor(hex: String) {
        guard let normalized = ThemeTokens.normalizeHex(hex) else { return }
        settings.accentId = ThemeTokens.customColorId
        settings.chartId = ThemeTokens.customColorId
        settings.accentHex = normalized
        settings.chartHex = normalized
        rebuildPalettes()
        persistDebounced()
    }

    func recordRecentCustomHex(_ hex: String) {
        guard let normalized = ThemeTokens.normalizeHex(hex) else { return }
        settings.recordRecentCustomHex(normalized)
        persistNow()
    }

    func setAccent(id: String) {
        setThemeColor(id: id)
    }

    func setChart(id: String) {
        setThemeColor(id: id)
    }

    func setAccentCustom(hex: String) {
        setThemeCustomColor(hex: hex)
    }

    func setChartCustom(hex: String) {
        setThemeCustomColor(hex: hex)
    }

    private func persistNow() {
        saveTask?.cancel()
        let snapshot = settings
        persistenceActor.enqueue { store in
            var current = store.loadSettings()
            current.themeSettings = snapshot
            try? store.saveSettings(current)
        }
    }

    private func persistDebounced() {
        saveTask?.cancel()
        let snapshot = settings
        let actor = persistenceActor
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            actor.enqueue { store in
                var current = store.loadSettings()
                current.themeSettings = snapshot
                try? store.saveSettings(current)
            }
        }
    }
}
