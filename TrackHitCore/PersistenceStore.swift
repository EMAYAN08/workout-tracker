import Foundation

public actor PersistenceActor {
    private enum Command: Sendable {
        case work(@Sendable (PersistenceStore) -> Void)
        case loadOrMigrate(CheckedContinuation<LoadedStoreSnapshot, Never>)
        case barrier(CheckedContinuation<Void, Never>)
    }

    public let store: PersistenceStore
    private let continuation: AsyncStream<Command>.Continuation
    private let worker: Task<Void, Never>

    public init(store: PersistenceStore = PersistenceStore()) {
        self.store = store
        var capturedContinuation: AsyncStream<Command>.Continuation!
        let stream = AsyncStream<Command>(bufferingPolicy: .unbounded) { cont in
            capturedContinuation = cont
        }
        self.continuation = capturedContinuation
        let localStore = store
        self.worker = Task.detached(priority: .utility) {
            for await command in stream {
                switch command {
                case .work(let op):
                    op(localStore)
                case .loadOrMigrate(let cont):
                    cont.resume(returning: localStore.loadOrMigrate())
                case .barrier(let cont):
                    cont.resume()
                }
            }
        }
    }

    deinit {
        continuation.finish()
        worker.cancel()
    }

    public nonisolated func enqueue(_ op: @escaping @Sendable (PersistenceStore) -> Void) {
        continuation.yield(.work(op))
    }

    public func loadOrMigrate() async -> LoadedStoreSnapshot {
        await withCheckedContinuation { cont in
            continuation.yield(.loadOrMigrate(cont))
        }
    }

    public func flush() async {
        await withCheckedContinuation { cont in
            continuation.yield(.barrier(cont))
        }
    }
}

public struct PersistedSettings: Codable, Sendable, Equatable {
    public var themeSettings: ThemeSettings
    public var unit: WeightUnit
    public var restTargetSec: Int
    public var useMock: Bool
    public var plateSoundEnabled: Bool
    public var hapticsEnabled: Bool

    public static let defaultSettings = PersistedSettings(
        themeSettings: .defaultSettings,
        unit: .lbs,
        restTargetSec: 90,
        useMock: false,
        plateSoundEnabled: true,
        hapticsEnabled: true
    )

    public init(
        themeSettings: ThemeSettings = .defaultSettings,
        unit: WeightUnit = .lbs,
        restTargetSec: Int = 90,
        useMock: Bool = false,
        plateSoundEnabled: Bool = true,
        hapticsEnabled: Bool = true
    ) {
        self.themeSettings = themeSettings
        self.unit = unit
        self.restTargetSec = restTargetSec
        self.useMock = useMock
        self.plateSoundEnabled = plateSoundEnabled
        self.hapticsEnabled = hapticsEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case themeSettings
        case unit
        case restTargetSec
        case useMock
        case plateSoundEnabled
        case hapticsEnabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        themeSettings = try c.decodeIfPresent(ThemeSettings.self, forKey: .themeSettings) ?? .defaultSettings
        unit = try c.decodeIfPresent(WeightUnit.self, forKey: .unit) ?? .lbs
        restTargetSec = try c.decodeIfPresent(Int.self, forKey: .restTargetSec) ?? 90
        useMock = try c.decodeIfPresent(Bool.self, forKey: .useMock) ?? false
        plateSoundEnabled = try c.decodeIfPresent(Bool.self, forKey: .plateSoundEnabled) ?? true
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
    }
}

public struct PersistedSessionState: Codable, Sendable, Equatable {
    public var activeWorkout: ActiveWorkoutState?
    public var workoutDuration: Int
    public var lastSetCompletedAtMs: Double?
    public var playingSet: PlayingSetState?

    public static let empty = PersistedSessionState(
        activeWorkout: nil,
        workoutDuration: 0,
        lastSetCompletedAtMs: nil,
        playingSet: nil
    )

    public init(
        activeWorkout: ActiveWorkoutState? = nil,
        workoutDuration: Int = 0,
        lastSetCompletedAtMs: Double? = nil,
        playingSet: PlayingSetState? = nil
    ) {
        self.activeWorkout = activeWorkout
        self.workoutDuration = workoutDuration
        self.lastSetCompletedAtMs = lastSetCompletedAtMs
        self.playingSet = playingSet
    }
}

public struct LoadedStoreSnapshot: Sendable, Equatable {
    public var appData: PersistedAppData
    public var settings: PersistedSettings
    public var session: PersistedSessionState
    public var didMigrateFromLegacy: Bool

    public init(
        appData: PersistedAppData,
        settings: PersistedSettings,
        session: PersistedSessionState,
        didMigrateFromLegacy: Bool
    ) {
        self.appData = appData
        self.settings = settings
        self.session = session
        self.didMigrateFromLegacy = didMigrateFromLegacy
    }
}

public final class PersistenceStore: Sendable {
    public static let storeFileName = "store_v2.json"
    public static let settingsFileName = "settings_v2.json"
    public static let sessionFileName = "session_v2.json"
    public static let migrationMarkerFileName = "migration_done_v1"

    public let baseDirectory: URL
    public let legacyMigrator: LegacyAsyncStorageMigrator

    public static func defaultBaseDirectory(fileManager: FileManager = .default) -> URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return appSupport.appendingPathComponent("TrackHit", isDirectory: true)
    }

    public init(
        baseDirectory: URL? = nil,
        legacyMigrator: LegacyAsyncStorageMigrator = LegacyAsyncStorageMigrator()
    ) {
        self.baseDirectory = baseDirectory ?? Self.defaultBaseDirectory()
        self.legacyMigrator = legacyMigrator
    }

    public var storeURL: URL {
        baseDirectory.appendingPathComponent(Self.storeFileName, isDirectory: false)
    }

    public var settingsURL: URL {
        baseDirectory.appendingPathComponent(Self.settingsFileName, isDirectory: false)
    }

    public var sessionURL: URL {
        baseDirectory.appendingPathComponent(Self.sessionFileName, isDirectory: false)
    }

    public var migrationMarkerURL: URL {
        baseDirectory.appendingPathComponent(Self.migrationMarkerFileName, isDirectory: false)
    }

    public var hasMigrationCompleted: Bool {
        FileManager.default.fileExists(atPath: migrationMarkerURL.path)
    }

    /// Loads persisted v2 files, running one-time AsyncStorage v1 migration if neither
    /// `store_v2.json` nor `migration_done_v1` exists.
    public func loadOrMigrate() -> LoadedStoreSnapshot {
        let fm = FileManager.default
        let hasStore = fm.fileExists(atPath: storeURL.path)
        let hasMarker = fm.fileExists(atPath: migrationMarkerURL.path)

        if !hasStore && !hasMarker {
            let migrated = legacyMigrator.migrate()
            var appData = PersistedAppData.empty
            var settings = PersistedSettings.defaultSettings
            var session = PersistedSessionState.empty

            if migrated.didFindLegacyStore {
                if let data = migrated.appData {
                    appData = data
                    try? saveAppData(data)
                }
                if migrated.themeSettings != nil || migrated.unit != nil || migrated.restTargetSec != nil || migrated.useMock != nil {
                    settings = PersistedSettings(
                        themeSettings: migrated.themeSettings ?? .defaultSettings,
                        unit: migrated.unit ?? .lbs,
                        restTargetSec: migrated.restTargetSec ?? 90,
                        useMock: migrated.useMock ?? false
                    )
                    try? saveSettings(settings)
                }
                if migrated.activeWorkout != nil || migrated.workoutDuration != nil || migrated.lastSetCompletedAtMs != nil || migrated.playingSet != nil {
                    session = PersistedSessionState(
                        activeWorkout: migrated.activeWorkout,
                        workoutDuration: migrated.workoutDuration ?? 0,
                        lastSetCompletedAtMs: migrated.lastSetCompletedAtMs,
                        playingSet: migrated.playingSet
                    )
                    try? saveSession(session)
                }
            }

            try? markMigrationDone()
            return LoadedStoreSnapshot(
                appData: appData,
                settings: settings,
                session: session,
                didMigrateFromLegacy: migrated.didFindLegacyStore
            )
        }

        return LoadedStoreSnapshot(
            appData: loadAppData(),
            settings: loadSettings(),
            session: loadSession(),
            didMigrateFromLegacy: false
        )
    }

    public func loadAppData() -> PersistedAppData {
        loadJSON(PersistedAppData.self, from: storeURL) ?? .empty
    }

    public func saveAppData(_ data: PersistedAppData) throws {
        try saveJSON(data, to: storeURL)
    }

    public func loadSettings() -> PersistedSettings {
        loadJSON(PersistedSettings.self, from: settingsURL) ?? .defaultSettings
    }

    public func saveSettings(_ settings: PersistedSettings) throws {
        try saveJSON(settings, to: settingsURL)
    }

    public func loadSession() -> PersistedSessionState {
        loadJSON(PersistedSessionState.self, from: sessionURL) ?? .empty
    }

    public func saveSession(_ session: PersistedSessionState) throws {
        try saveJSON(session, to: sessionURL)
    }

    public func clearSession() throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: sessionURL.path) {
            try fm.removeItem(at: sessionURL)
        }
    }

    public func markMigrationDone() throws {
        try ensureBaseDirectory()
        let stamp = DateParsing.isoString(from: Date())
        try Data(stamp.utf8).write(to: migrationMarkerURL, options: [.atomic])
    }

    private func ensureBaseDirectory() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: baseDirectory.path) {
            try fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        }
    }

    private func loadJSON<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func saveJSON<T: Encodable>(_ value: T, to url: URL) throws {
        try ensureBaseDirectory()
        let encoder = JSONEncoder()
        let data = try encoder.encode(value)
        try data.write(to: url, options: [.atomic])
    }
}
