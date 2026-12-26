import Foundation
import Observation
import SwiftUI
import TrackHitCore

@MainActor
@Observable
final class ThemeStore {
    var settings: ThemeSettings
    var schemeOverride: AppColorScheme?

    private let persistence: PersistenceStore
    private var saveTask: Task<Void, Never>?

    init(persistence: PersistenceStore = PersistenceStore()) {
        self.persistence = persistence
        self.settings = .defaultSettings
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

    var colorScheme: ColorScheme {
        isDark ? .dark : .light
    }

    var palette: ResolvedPalette {
        ThemeTokens.resolvePalette(
            scheme: effectiveScheme,
            accentId: settings.accentId,
            chartId: settings.accentId,
            customAccentHex: settings.accentHex,
            customChartHex: settings.accentHex,
            highContrast: settings.highContrast
        )
    }

    var lightPalette: ResolvedPalette {
        ThemeTokens.resolvePalette(
            scheme: .light,
            accentId: settings.accentId,
            chartId: settings.accentId,
            customAccentHex: settings.accentHex,
            customChartHex: settings.accentHex
        )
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
    }

    func setScheme(_ scheme: AppColorScheme) {
        schemeOverride = nil
        settings.scheme = scheme
        persistNow()
    }

    func toggleTheme() {
        setScheme(effectiveScheme == .dark ? .light : .dark)
    }

    func setHighContrast(_ enabled: Bool) {
        guard settings.highContrast != enabled else { return }
        settings.highContrast = enabled
        persistNow()
    }

    func setThemeColor(id: String) {
        settings.accentId = id
        settings.chartId = id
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
        let store = persistence
        PersistenceIO.queue.async {
            var current = store.loadSettings()
            current.themeSettings = snapshot
            try? store.saveSettings(current)
        }
    }

    private func persistDebounced() {
        saveTask?.cancel()
        let snapshot = settings
        let store = persistence
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            PersistenceIO.queue.async {
                var current = store.loadSettings()
                current.themeSettings = snapshot
                try? store.saveSettings(current)
            }
        }
    }
}
