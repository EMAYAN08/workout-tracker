import XCTest
import TrackHitCore

final class CatalogThemeAndMockTests: XCTestCase {

    // MARK: - ExerciseCatalog

    func testExerciseCatalogCountUniqueIdsAndSearch() {
        XCTAssertEqual(ExerciseCatalog.all.count, 263)
        let ids = ExerciseCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, 263)
        XCTAssertTrue(ids.allSatisfy { !$0.isEmpty })

        XCTAssertTrue(ExerciseCatalog.search(query: "").isEmpty)
        XCTAssertTrue(ExerciseCatalog.search(query: "   ").isEmpty)

        // Custom comes first and dedupes matching catalog entry by lowercased name
        let customDup = ExerciseTemplate(id: "custom_bench", name: "barbell bench press", muscleGroup: "chest")
        let customUnique = ExerciseTemplate(id: "custom_press", name: "Custom Press", muscleGroup: "chest")
        let results = ExerciseCatalog.search(query: "press", customExercises: [customDup, customUnique])
        XCTAssertEqual(results.prefix(2).map(\.id), ["custom_bench", "custom_press"])
        let benchMatches = results.filter { $0.name.lowercased() == "barbell bench press" }
        XCTAssertEqual(benchMatches.count, 1)

        // Cap at 40
        let broad = ExerciseCatalog.search(query: "a")
        XCTAssertEqual(broad.count, 40)

        // Muscle group search
        let chest = ExerciseCatalog.search(query: "chest")
        XCTAssertFalse(chest.isEmpty)
        XCTAssertTrue(chest.contains { $0.muscleGroup == "chest" })
    }

    // MARK: - WelcomePhrases

    func testWelcomePhrasesCountAndRandom() {
        XCTAssertEqual(WelcomePhrases.all.count, 40)
        XCTAssertTrue(WelcomePhrases.all.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(Set(WelcomePhrases.all).count, 40)
        XCTAssertTrue(WelcomePhrases.all.contains(WelcomePhrases.random()))
    }

    // MARK: - ThemeTokens

    func testThemeTokensSwatchesHexHsvAndMix() {
        XCTAssertEqual(ThemeTokens.accentSwatches.count, 30)
        XCTAssertEqual(ThemeTokens.chartSwatches.count, 30)
        XCTAssertEqual(Set(ThemeTokens.accentSwatches.map(\.id)).count, 30)
        XCTAssertEqual(Set(ThemeTokens.chartSwatches.map(\.id)).count, 30)

        XCTAssertEqual(ThemeTokens.normalizeHex("f0a"), "#FF00AA")
        XCTAssertEqual(ThemeTokens.normalizeHex(" #4a7c9b "), "#4A7C9B")
        XCTAssertNil(ThemeTokens.normalizeHex("zzzzzz"))
        XCTAssertNil(ThemeTokens.normalizeHex("12345"))

        let rgb = ThemeTokens.hexToRgb("#4A7C9B")
        XCTAssertEqual(rgb, RGBColor(r: 74, g: 124, b: 155))
        XCTAssertEqual(ThemeTokens.rgbToHex(r: 74, g: 124, b: 155).uppercased(), "#4A7C9B")

        for hex in ["#FF0000", "#00FF00", "#0000FF", "#4A7C9B", "#888888", "#FFFFFF", "#000000"] {
            let hsv = ThemeTokens.hexToHsv(hex)
            let back = ThemeTokens.hsvToHex(h: hsv.h, s: hsv.s, v: hsv.v).uppercased()
            XCTAssertEqual(back, hex, "HSV round-trip failed for \(hex)")
        }

        XCTAssertEqual(ThemeTokens.mixHex("#000000", "#FFFFFF", t: 0).uppercased(), "#000000")
        XCTAssertEqual(ThemeTokens.mixHex("#000000", "#FFFFFF", t: 1).uppercased(), "#FFFFFF")
        XCTAssertEqual(ThemeTokens.mixHex("#000000", "#FFFFFF", t: 0.5).uppercased(), "#808080")
    }

    func testResolvePaletteContrastFlipAndCustomHex() {
        let darkSteel = ThemeTokens.resolvePalette(scheme: .dark, accentId: "steel", chartId: "olive")
        XCTAssertEqual(darkSteel.accent, "#E6E6E4")
        XCTAssertEqual(darkSteel.accentFg, "#111111")
        XCTAssertEqual(darkSteel.background, "#070707")

        let darkPearl = ThemeTokens.resolvePalette(scheme: .dark, accentId: "pearl", chartId: "ivory")
        XCTAssertEqual(darkPearl.accent, "#E6E6E4")
        XCTAssertEqual(darkPearl.accentFg, "#111111")
        XCTAssertEqual(darkPearl.chartFg, "#141414")

        let customWhite = ThemeTokens.resolvePalette(
            scheme: .dark,
            accentId: "custom",
            chartId: "custom",
            customAccentHex: "#FFFFFF",
            customChartHex: "#112233"
        )
        XCTAssertEqual(customWhite.accent, "#E6E6E4")
        XCTAssertEqual(customWhite.accentFg, "#111111")
        XCTAssertEqual(customWhite.chartAccent, "#112233")
        XCTAssertEqual(customWhite.chartFg, "#F4F4F2")

        let light = ThemeTokens.resolvePalette(scheme: .light, accentId: "steel", chartId: "olive")
        XCTAssertEqual(light.background, "#EFEFEF")
        XCTAssertEqual(light.surface, "#FFFFFF")
        XCTAssertEqual(light.accent, "#1C1C1E")
        XCTAssertEqual(light.accentFg, "#FFFFFF")
        XCTAssertEqual(light.chartRings.count, 5)
        XCTAssertLessThan(ThemeTokens.hexLuminance(light.textSubtle), 0.45)
        XCTAssertLessThan(ThemeTokens.hexLuminance(light.textMuted), 0.35)

        // Theme color applies exclusively to graph/chart tokens while UI accent remains neutral
        let graphOnly = ThemeTokens.resolvePalette(scheme: .light, accentId: "steel", chartId: "steel")
        XCTAssertEqual(graphOnly.accent, "#1C1C1E")
        XCTAssertEqual(graphOnly.chartAccent, "#2F5C7A")

        XCTAssertEqual(MuscleTagPalette.titleCase("upper_chest-day"), "Upper Chest Day")
        XCTAssertEqual(MuscleTagPalette.colors(for: "unknown", isDark: true), MuscleTagPalette.colors(for: "other", isDark: true))
    }

    func testHighContrastPalettesAndSettingsPersistence() throws {
        // Light normal vs high contrast
        let lightNormal = ThemeTokens.resolvePalette(scheme: .light, accentId: "steel", chartId: "steel", highContrast: false)
        let lightHC = ThemeTokens.resolvePalette(scheme: .light, accentId: "steel", chartId: "steel", highContrast: true)
        XCTAssertEqual(lightHC.background, "#E3E3E5")
        XCTAssertEqual(lightHC.text, "#000000")
        XCTAssertLessThan(ThemeTokens.hexLuminance(lightHC.background), ThemeTokens.hexLuminance(lightNormal.background))
        XCTAssertLessThan(ThemeTokens.hexLuminance(lightHC.textMuted), ThemeTokens.hexLuminance(lightNormal.textMuted))
        XCTAssertLessThan(ThemeTokens.hexLuminance(lightHC.textSubtle), ThemeTokens.hexLuminance(lightNormal.textSubtle))
        XCTAssertLessThan(ThemeTokens.hexLuminance(lightHC.border), ThemeTokens.hexLuminance(lightNormal.border))

        // Dark normal vs high contrast
        let darkNormal = ThemeTokens.resolvePalette(scheme: .dark, accentId: "steel", chartId: "steel", highContrast: false)
        let darkHC = ThemeTokens.resolvePalette(scheme: .dark, accentId: "steel", chartId: "steel", highContrast: true)
        XCTAssertEqual(darkHC.background, "#000000")
        XCTAssertEqual(darkHC.text, "#FFFFFF")
        XCTAssertGreaterThan(ThemeTokens.hexLuminance(darkHC.textMuted), ThemeTokens.hexLuminance(darkNormal.textMuted))
        XCTAssertGreaterThan(ThemeTokens.hexLuminance(darkHC.textSubtle), ThemeTokens.hexLuminance(darkNormal.textSubtle))
        XCTAssertGreaterThan(ThemeTokens.hexLuminance(darkHC.border), ThemeTokens.hexLuminance(darkNormal.border))

        // Muscle tag high-contrast styles
        XCTAssertNotEqual(
            MuscleTagPalette.colors(for: "chest", isDark: true, highContrast: false),
            MuscleTagPalette.colors(for: "chest", isDark: true, highContrast: true)
        )
        XCTAssertNotEqual(
            MuscleTagPalette.colors(for: "chest", isDark: false, highContrast: false),
            MuscleTagPalette.colors(for: "chest", isDark: false, highContrast: true)
        )

        // Backwards-compatible decoding when highContrast key is absent
        let legacyJSON = #"{"scheme":"dark","accentId":"steel","chartId":"olive","accentHex":"","chartHex":""}"#
        let decodedLegacy = try JSONDecoder().decode(ThemeSettings.self, from: Data(legacyJSON.utf8))
        XCTAssertFalse(decodedLegacy.highContrast)

        // Round-trip when highContrast is enabled
        let enabled = ThemeSettings(scheme: .light, accentId: "cobalt", chartId: "cobalt", highContrast: true)
        let encoded = try JSONEncoder().encode(enabled)
        let decodedEnabled = try JSONDecoder().decode(ThemeSettings.self, from: encoded)
        XCTAssertEqual(decodedEnabled, enabled)
        XCTAssertTrue(decodedEnabled.highContrast)
    }

    // MARK: - MockDataGenerator

    func testMockDataGeneratorForLbsAndKgs() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let fixedNow = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!

        for unit in [WeightUnit.lbs, WeightUnit.kgs] {
            let snap = MockDataGenerator.buildMockSnapshot(unit: unit, now: fixedNow, calendar: cal)
            XCTAssertEqual(snap.routines.map(\.name), ["Push Day", "Pull Day", "Leg Day"])
            XCTAssertEqual(snap.routines.map(\.id), ["mock_r_0", "mock_r_1", "mock_r_2"])
            XCTAssertEqual(snap.customExercises.count, 3)
            XCTAssertTrue(snap.workouts.contains { !$0.exercises.isEmpty })
            XCTAssertTrue(snap.workouts.contains { $0.exercises.isEmpty }) // rest days
            XCTAssertTrue(snap.workouts.allSatisfy { $0.unitSaved == unit })
            XCTAssertTrue(snap.customExercises.allSatisfy { $0.unitSaved == unit })
            XCTAssertGreaterThan(snap.workouts.count, 60)
        }
    }

    // MARK: - miniWorkoutCopy & formatRestClock

    func testMiniWorkoutCopyAndFormatRestClock() {
        let playing = PlayingSetState(exerciseIndex: 0, setIndex: 1, startTimeMs: 1000)
        let workout = ActiveWorkoutState(
            id: "wk",
            startTimeMs: 1000,
            routineName: "Push Day",
            exercises: [
                ActiveExercise(
                    id: "e1",
                    name: "Bench Press",
                    muscleGroup: "chest",
                    sets: [
                        ActiveSet(weightText: "135", repsText: "10", completedAt: 2000),
                        ActiveSet(weightText: "155", repsText: "8", completedAt: nil),
                    ]
                )
            ]
        )

        XCTAssertEqual(
            LiveActivityLogic.miniWorkoutCopy(workout: workout, playingSet: playing),
            MiniWorkoutCopy(heading: "Push Day", detail: "Bench Press · Set 2")
        )
        XCTAssertEqual(
            LiveActivityLogic.miniWorkoutCopy(workout: workout, playingSet: nil),
            MiniWorkoutCopy(heading: "Push Day", detail: "Bench Press · Set 2")
        )

        var done = workout
        done.exercises[0].sets[1].completedAt = 3000
        XCTAssertEqual(
            LiveActivityLogic.miniWorkoutCopy(workout: done, playingSet: nil),
            MiniWorkoutCopy(heading: "Push Day", detail: "All sets logged")
        )

        let rest = ActiveWorkoutState(id: "wk_r", startTimeMs: 1000, routineName: "")
        XCTAssertEqual(
            LiveActivityLogic.miniWorkoutCopy(workout: rest, playingSet: nil),
            MiniWorkoutCopy(heading: "Workout", detail: "Rest day")
        )

        XCTAssertEqual(LiveActivityLogic.formatRestClock(-12), "0:00")
        XCTAssertEqual(LiveActivityLogic.formatRestClock(0), "0:00")
        XCTAssertEqual(LiveActivityLogic.formatRestClock(5), "0:05")
        XCTAssertEqual(LiveActivityLogic.formatRestClock(90), "1:30")
        XCTAssertEqual(LiveActivityLogic.formatRestClock(125), "2:05")
    }

    func testRecentCustomHexCacheMRUCapAndDecoding() throws {
        var settings = ThemeSettings.defaultSettings
        XCTAssertTrue(settings.recentCustomHexes.isEmpty)

        // Records normalized hexes in MRU order and caps at 5
        settings.recordRecentCustomHex("#112233")
        settings.recordRecentCustomHex("445566")
        settings.recordRecentCustomHex("#abc") // -> #AABBCC
        settings.recordRecentCustomHex("#778899")
        settings.recordRecentCustomHex("#ff00aa")
        settings.recordRecentCustomHex("#00ff88")
        settings.recordRecentCustomHex("not-a-hex") // ignored

        XCTAssertEqual(
            settings.recentCustomHexes,
            ["#00FF88", "#FF00AA", "#778899", "#AABBCC", "#445566"]
        )

        // Re-selecting an existing hex bumps it to the front without duplicating
        settings.recordRecentCustomHex("#aabbcc")
        XCTAssertEqual(
            settings.recentCustomHexes,
            ["#AABBCC", "#00FF88", "#FF00AA", "#778899", "#445566"]
        )

        // Round-trip Codable persistence
        let encoded = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(ThemeSettings.self, from: encoded)
        XCTAssertEqual(decoded.recentCustomHexes, settings.recentCustomHexes)

        // Backwards-compatible decoding when legacy JSON omits recentCustomHexes
        let legacyJSON = #"{"scheme":"dark","accentId":"steel","chartId":"steel","accentHex":"","chartHex":"","highContrast":true}"#
        let legacyDecoded = try JSONDecoder().decode(ThemeSettings.self, from: Data(legacyJSON.utf8))
        XCTAssertTrue(legacyDecoded.recentCustomHexes.isEmpty)
        XCTAssertTrue(legacyDecoded.highContrast)
    }
}
