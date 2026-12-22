import CryptoKit
import Foundation

public struct LegacyMigrationResult: Sendable, Equatable {
    public var appData: PersistedAppData?
    public var themeSettings: ThemeSettings?
    public var unit: WeightUnit?
    public var restTargetSec: Int?
    public var activeWorkout: ActiveWorkoutState?
    public var workoutDuration: Int?
    public var lastSetCompletedAtMs: Double?
    public var playingSet: PlayingSetState?
    public var useMock: Bool?
    public var rawKeysFound: [String]
    public var sourceDirectory: URL?

    public var didFindLegacyStore: Bool {
        sourceDirectory != nil
    }

    public init(
        appData: PersistedAppData? = nil,
        themeSettings: ThemeSettings? = nil,
        unit: WeightUnit? = nil,
        restTargetSec: Int? = nil,
        activeWorkout: ActiveWorkoutState? = nil,
        workoutDuration: Int? = nil,
        lastSetCompletedAtMs: Double? = nil,
        playingSet: PlayingSetState? = nil,
        useMock: Bool? = nil,
        rawKeysFound: [String] = [],
        sourceDirectory: URL? = nil
    ) {
        self.appData = appData
        self.themeSettings = themeSettings
        self.unit = unit
        self.restTargetSec = restTargetSec
        self.activeWorkout = activeWorkout
        self.workoutDuration = workoutDuration
        self.lastSetCompletedAtMs = lastSetCompletedAtMs
        self.playingSet = playingSet
        self.useMock = useMock
        self.rawKeysFound = rawKeysFound
        self.sourceDirectory = sourceDirectory
    }
}

public final class LegacyAsyncStorageMigrator: Sendable {
    public let searchDirectories: [URL]

    public init(searchDirectories: [URL]? = nil) {
        self.searchDirectories = searchDirectories ?? Self.defaultSearchDirectories()
    }

    public static func md5Hex(_ string: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(string.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func defaultSearchDirectories(fileManager: FileManager = .default) -> [URL] {
        var dirs: [URL] = []
        if let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            dirs.append(
                appSupport
                    .appendingPathComponent("com.trackhit.app", isDirectory: true)
                    .appendingPathComponent("RCTAsyncLocalStorage_V1", isDirectory: true)
            )
            dirs.append(
                appSupport.appendingPathComponent("RCTAsyncLocalStorage_V1", isDirectory: true)
            )
        }
        if let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            dirs.append(
                docs.appendingPathComponent("RCTAsyncLocalStorage_V1", isDirectory: true)
            )
        }
        return dirs
    }

    public func migrate() -> LegacyMigrationResult {
        guard let selectedDir = pickNewestLegacyDirectory() else {
            return LegacyMigrationResult()
        }

        let manifestURL = selectedDir.appendingPathComponent("manifest.json", isDirectory: false)
        guard let manifestData = try? Data(contentsOf: manifestURL),
              let manifest = (try? JSONSerialization.jsonObject(with: manifestData)) as? [String: Any] else {
            return LegacyMigrationResult()
        }

        var result = LegacyMigrationResult(sourceDirectory: selectedDir)
        let sortedKeys = manifest.keys.sorted()
        result.rawKeysFound = sortedKeys

        func readValue(forKey key: String) -> String? {
            guard let entry = manifest[key] else { return nil }
            if let str = entry as? String {
                return str
            }
            if entry is NSNull {
                let hashedURL = selectedDir.appendingPathComponent(Self.md5Hex(key), isDirectory: false)
                return try? String(contentsOf: hashedURL, encoding: .utf8)
            }
            return nil
        }

        if let rawStore = readValue(forKey: "trackit_local_v1"),
           let parsed = try? BackupSchema.parseBackup(jsonString: rawStore) {
            result.appData = PersistedAppData(
                workouts: Calculations.sortWorkouts(parsed.workouts),
                routines: parsed.routines,
                customExercises: parsed.customExercises
            )
        }

        if let rawTheme = readValue(forKey: "trackit_theme") {
            let trimmed = rawTheme.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == "dark" || trimmed == "light" {
                result.themeSettings = ThemeSettings(scheme: trimmed == "light" ? .light : .dark)
            } else if let data = trimmed.data(using: .utf8),
                      let settings = try? JSONDecoder().decode(ThemeSettings.self, from: data) {
                result.themeSettings = settings
            }
        }

        if let rawUnit = readValue(forKey: "workout_unit") {
            let lower = rawUnit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower == "kgs" { result.unit = .kgs }
            else if lower == "lbs" { result.unit = .lbs }
        }

        if let rawRest = readValue(forKey: "workout_rest_target"),
           let parsed = Int(rawRest.trimmingCharacters(in: .whitespacesAndNewlines)),
           parsed > 0 {
            result.restTargetSec = parsed
        }

        let decoder = JSONDecoder()

        if let rawActive = readValue(forKey: "workout_active"),
           let data = rawActive.data(using: .utf8),
           let active = try? decoder.decode(ActiveWorkoutState.self, from: data) {
            result.activeWorkout = active
        }

        if let rawDuration = readValue(forKey: "workout_duration"),
           let parsed = Int(rawDuration.trimmingCharacters(in: .whitespacesAndNewlines)) {
            result.workoutDuration = max(0, parsed)
        }

        if let rawLastSet = readValue(forKey: "workout_last_set_time"),
           let parsed = Double(rawLastSet.trimmingCharacters(in: .whitespacesAndNewlines)),
           parsed.isFinite, parsed > 0 {
            result.lastSetCompletedAtMs = parsed
        }

        if let rawPlaying = readValue(forKey: "workout_playing_set"),
           let data = rawPlaying.data(using: .utf8),
           let playing = try? decoder.decode(PlayingSetState.self, from: data) {
            result.playingSet = playing
        }

        if let rawMock = readValue(forKey: "workout_mock_on") {
            let trimmed = rawMock.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == "1" { result.useMock = true }
            else if trimmed == "0" { result.useMock = false }
        }

        return result
    }

    private func pickNewestLegacyDirectory() -> URL? {
        let fm = FileManager.default
        var bestURL: URL?
        var bestDate = Date.distantPast

        for dir in searchDirectories {
            let manifestURL = dir.appendingPathComponent("manifest.json", isDirectory: false)
            guard fm.fileExists(atPath: manifestURL.path) else { continue }
            let attrs = try? manifestURL.resourceValues(forKeys: [.contentModificationDateKey])
            let modDate = attrs?.contentModificationDate ?? .distantPast
            if bestURL == nil || modDate > bestDate {
                bestURL = dir
                bestDate = modDate
            }
        }
        return bestURL
    }
}
