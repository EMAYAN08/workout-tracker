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
            chartId: settings.chartId,
            customAccentHex: settings.accentHex,
            customChartHex: settings.chartHex,
            highContrast: settings.highContrast
        )
    }

    var lightPalette: ResolvedPalette {
        ThemeTokens.resolvePalette(
            scheme: .light,
            accentId: settings.accentId,
            chartId: settings.chartId,
            customAccentHex: settings.accentHex,
            customChartHex: settings.chartHex
        )
    }

    var currentAccentLabel: String {
        if settings.accentId == ThemeTokens.customColorId {
            return settings.accentHex.isEmpty ? "Custom" : settings.accentHex.uppercased()
        }
        return ThemeTokens.accentSwatches.first(where: { $0.id == settings.accentId })?.label ?? "Steel"
    }

    var currentChartLabel: String {
        if settings.chartId == ThemeTokens.customColorId {
            return settings.chartHex.isEmpty ? "Custom" : settings.chartHex.uppercased()
        }
        return ThemeTokens.chartSwatches.first(where: { $0.id == settings.chartId })?.label ?? "Olive"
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

    func setAccent(id: String) {
        settings.accentId = id
        persistNow()
    }

    func setChart(id: String) {
        settings.chartId = id
        persistNow()
    }

    func setAccentCustom(hex: String) {
        guard let normalized = ThemeTokens.normalizeHex(hex) else { return }
        settings.accentId = ThemeTokens.customColorId
        settings.accentHex = normalized
        persistDebounced()
    }

    func setChartCustom(hex: String) {
        guard let normalized = ThemeTokens.normalizeHex(hex) else { return }
        settings.chartId = ThemeTokens.customColorId
        settings.chartHex = normalized
        persistDebounced()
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
