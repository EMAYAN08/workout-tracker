import XCTest
import TrackHitCore

final class BackupAndMigrationTests: XCTestCase {

    private func makeTempDir(_ prefix: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    // MARK: - BackupSchema

    func testBackupEnvelopeRoundTrip() throws {
        let workout = WorkoutSession(
            id: "wk_1",
            timestamp: "2026-05-01T18:00:00.000Z",
            startTime: "2026-05-01T17:00:00.000Z",
            endTime: "2026-05-01T18:00:00.000Z",
            duration: 3600,
            unitSaved: .kgs,
            routineId: "rt_1",
            routineName: "Push Day",
            autoFinished: false,
            exercises: [
                WorkoutExercise(
                    id: "ex_bench",
                    name: "Bench Press",
                    muscleGroup: "chest",
                    unitSaved: .kgs,
                    sets: [WorkoutSet(type: "Working", reps: 8, weight: 80, completedAt: 1777658400000, restTimeTaken: 90)]
                )
            ]
        )
        let routine = Routine(
            id: "rt_1",
            name: "Push Day",
            exercises: [
                ExerciseTemplate(
                    id: "ex_bench",
                    name: "Bench Press",
                    muscleGroup: "chest",
                    unitSaved: .kgs,
                    defaultSets: [WorkoutSet(type: "Working", reps: 8, weight: 80)]
                )
            ]
        )
        let custom = ExerciseTemplate(
            id: "c_1",
            name: "Cable Lateral Raise",
            muscleGroup: "shoulders",
            unitSaved: .kgs,
            defaultSets: [WorkoutSet(type: "Working", reps: 15, weight: 10)]
        )

        let data = try BackupSchema.encodeBackupData(
            workouts: [workout],
            routines: [routine],
            customExercises: [custom],
            unit: .kgs,
            restTargetSec: 120,
            exportedAt: Date(timeIntervalSince1970: 1777660000)
        )
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)
        XCTAssertEqual(envelope.version, 1)
        XCTAssertEqual(envelope.app, "trackit")
        XCTAssertEqual(envelope.unit, .kgs)
        XCTAssertEqual(envelope.restTargetSec, 120)

        let parsed = try BackupSchema.parseBackup(data: data)
        XCTAssertEqual(parsed.unit, .kgs)
        XCTAssertEqual(parsed.restTargetSec, 120)
        XCTAssertEqual(parsed.workouts, [workout])
        XCTAssertEqual(parsed.routines, [routine])
        XCTAssertEqual(parsed.customExercises, [custom])
    }

    func testParseMongoExportWithOidDateAndStringNumbers() throws {
        let json = """
        {
          "unit": "KGS",
          "restTargetSec": "105",
          "workouts": [
            {
              "_id": { "$oid": "mongo_wk_1" },
              "createdAt": { "$date": "2025-11-20T14:30:00.000Z" },
              "durationSeconds": "2750",
              "unitSaved": "kgs",
              "exercises": [
                {
                  "_id": { "$oid": "mongo_ex_1" },
                  "name": "Incline Press",
                  "bodyPart": "CHEST",
                  "sets": [
                    { "type": "Working", "weight": "62.5", "reps": "10", "restTimeTaken": "90", "completedAt": "1763649000000" }
                  ]
                }
              ]
            }
          ],
          "routines": [
            {
              "_id": { "$oid": "mongo_rt_1" },
              "name": "Upper",
              "exercises": [
                { "id": "ex_row", "name": "Row", "bodyPart": "BACK" }
              ]
            }
          ],
          "customexercises": [
            {
              "_id": { "$oid": "mongo_ce_1" },
              "name": "Belt Squat",
              "bodyPart": "Legs",
              "unitSaved": "lbs",
              "defaultSets": [{ "weight": "180", "reps": "12" }]
            }
          ]
        }
        """

        let parsed = try BackupSchema.parseBackup(jsonString: json)
        XCTAssertEqual(parsed.unit, .kgs)
        XCTAssertEqual(parsed.restTargetSec, 105)
        XCTAssertEqual(parsed.workouts.count, 1)
        XCTAssertEqual(parsed.workouts[0].id, "mongo_wk_1")
        XCTAssertEqual(parsed.workouts[0].duration, 2750)
        XCTAssertEqual(parsed.workouts[0].timestamp, "2025-11-20T14:30:00.000Z")
        XCTAssertEqual(parsed.workouts[0].exercises[0].muscleGroup, "chest")
        XCTAssertEqual(parsed.workouts[0].exercises[0].sets[0].weight, 62.5)
        XCTAssertEqual(parsed.workouts[0].exercises[0].sets[0].reps, 10)
        XCTAssertEqual(parsed.workouts[0].exercises[0].sets[0].completedAt, 1763649000000)

        XCTAssertEqual(parsed.routines.count, 1)
        XCTAssertEqual(parsed.routines[0].id, "mongo_rt_1")
        XCTAssertEqual(parsed.routines[0].exercises[0].defaultSets.count, 1) // default fallback

        XCTAssertEqual(parsed.customExercises.count, 1)
        XCTAssertEqual(parsed.customExercises[0].id, "mongo_ce_1")
        XCTAssertEqual(parsed.customExercises[0].muscleGroup, "legs")
        XCTAssertEqual(parsed.customExercises[0].defaultSets[0].weight, 180)
    }

    func testParseMongooseDocumentsAndCapitalizedAliases() throws {
        let mongooseJSON = """
        {
          "workouts": { "documents": [{ "id": "mw1", "timestamp": 1760000000000, "duration": 1800, "exercises": [] }] },
          "routines": { "docs": [{ "id": "mr1", "name": "Legs", "exercises": [] }] },
          "customExercises": { "docs": [{ "id": "mc1", "name": "Sissy Squat", "muscleGroup": "legs" }] }
        }
        """
        let mongoose = try BackupSchema.parseBackup(jsonString: mongooseJSON)
        XCTAssertEqual(mongoose.workouts.map(\.id), ["mw1"])
        XCTAssertEqual(mongoose.routines.map(\.id), ["mr1"])
        XCTAssertEqual(mongoose.customExercises.map(\.id), ["mc1"])

        let aliasJSON = """
        {
          "Workouts": [{ "id": "aw1", "duration": 900, "exercises": [] }],
          "Routines": [{ "id": "ar1", "name": "Push", "exercises": [] }],
          "CustomExercise": [{ "id": "ac1", "name": "Face Pull", "muscleGroup": "back" }]
        }
        """
        let aliased = try BackupSchema.parseBackup(jsonString: aliasJSON)
        XCTAssertEqual(aliased.workouts.map(\.id), ["aw1"])
        XCTAssertEqual(aliased.routines.map(\.id), ["ar1"])
        XCTAssertEqual(aliased.customExercises.map(\.id), ["ac1"])
    }

    func testParseRawArraysAndInvalidJSON() throws {
        let workoutsArray = """
        [{ "id": "rw1", "timestamp": "2026-01-01T00:00:00.000Z", "duration": 1200, "exercises": [] }]
        """
        let parsedWorkouts = try BackupSchema.parseBackup(jsonString: workoutsArray)
        XCTAssertEqual(parsedWorkouts.workouts.map(\.id), ["rw1"])
        XCTAssertTrue(parsedWorkouts.routines.isEmpty)

        let routinesArray = """
        [{ "id": "rr1", "name": "Pull", "exercises": [] }]
        """
        let parsedRoutines = try BackupSchema.parseBackup(jsonString: routinesArray)
        XCTAssertEqual(parsedRoutines.routines.map(\.id), ["rr1"])
        XCTAssertTrue(parsedRoutines.workouts.isEmpty)

        let customArray = """
        [{ "id": "rc1", "name": "Nordic Curl", "muscleGroup": "legs" }]
        """
        let parsedCustom = try BackupSchema.parseBackup(jsonString: customArray)
        XCTAssertEqual(parsedCustom.customExercises.map(\.id), ["rc1"])

        XCTAssertThrowsError(try BackupSchema.parseBackup(jsonString: "{ invalid json")) { error in
            XCTAssertEqual(error as? BackupSchemaError, .invalidJSON)
        }
    }

    // MARK: - LegacyAsyncStorageMigrator

    func testLegacyAsyncStorageMd5Vector() {
        XCTAssertEqual(LegacyAsyncStorageMigrator.md5Hex("hello"), "5d41402abc4b2a76b9719d911017c592")
    }

    func testLegacyAsyncStorageMigrationInlineAndMd5Files() throws {
        let dir = try makeTempDir("rct_legacy")
        defer { try? FileManager.default.removeItem(at: dir) }

        let storePayload = """
        {
          "workouts": [
            { "id": "w_old", "timestamp": "2025-12-01T10:00:00.000Z", "duration": 2000, "unitSaved": "kgs", "exercises": [] },
            { "id": "w_new", "timestamp": "2026-01-15T10:00:00.000Z", "duration": 3000, "unitSaved": "kgs", "exercises": [] }
          ],
          "routines": [
            { "id": "r_1", "name": "Push", "exercises": [{ "id": "ex_bench", "name": "Bench", "muscleGroup": "chest" }] }
          ],
          "customExercises": [
            { "id": "c_1", "name": "Bayesian Curl", "muscleGroup": "arms" }
          ]
        }
        """
        let activePayload = """
        {
          "id": "active_99",
          "startTime": 1768470000000,
          "routineId": "r_1",
          "routineName": "Push",
          "exercises": [
            {
              "id": "ex_bench",
              "name": "Bench",
              "muscleGroup": "chest",
              "sets": [{ "type": "Working", "weight": "80", "reps": "8", "restTimeTaken": 90 }]
            }
          ]
        }
        """
        let themeJSON = #"{"scheme":"light","accentId":"coral","chartId":"sage","accentHex":"","chartHex":""}"#
        let playingJSON = #"{"exerciseIndex":0,"setIndex":0,"startTime":1768470100000}"#

        let manifest: [String: Any] = [
            "trackit_local_v1": NSNull(),
            "workout_active": NSNull(),
            "workout_unit": "kgs",
            "workout_rest_target": "120",
            "trackit_theme": themeJSON,
            "workout_mock_on": "1",
            "workout_duration": "1845",
            "workout_last_set_time": "1768470050000",
            "workout_playing_set": playingJSON,
        ]
        let manifestData = try JSONSerialization.data(withJSONObject: manifest)
        try manifestData.write(to: dir.appendingPathComponent("manifest.json"))

        try storePayload.write(
            to: dir.appendingPathComponent(LegacyAsyncStorageMigrator.md5Hex("trackit_local_v1")),
            atomically: true,
            encoding: .utf8
        )
        try activePayload.write(
            to: dir.appendingPathComponent(LegacyAsyncStorageMigrator.md5Hex("workout_active")),
            atomically: true,
            encoding: .utf8
        )

        let result = LegacyAsyncStorageMigrator(searchDirectories: [dir]).migrate()
        XCTAssertTrue(result.didFindLegacyStore)
        XCTAssertEqual(result.sourceDirectory, dir)
        XCTAssertEqual(result.unit, .kgs)
        XCTAssertEqual(result.restTargetSec, 120)
        XCTAssertEqual(result.useMock, true)
        XCTAssertEqual(result.workoutDuration, 1845)
        XCTAssertEqual(result.lastSetCompletedAtMs, 1768470050000)
        XCTAssertEqual(result.themeSettings?.scheme, .light)
        XCTAssertEqual(result.themeSettings?.accentId, "coral")
        XCTAssertEqual(result.themeSettings?.chartId, "sage")
        XCTAssertEqual(result.playingSet, PlayingSetState(exerciseIndex: 0, setIndex: 0, startTimeMs: 1768470100000))
        XCTAssertEqual(result.activeWorkout?.id, "active_99")
        XCTAssertEqual(result.activeWorkout?.exercises.first?.sets.first?.weightText, "80")
        XCTAssertEqual(result.activeWorkout?.exercises.first?.sets.first?.repsText, "8")
        XCTAssertEqual(result.appData?.workouts.map(\.id), ["w_new", "w_old"])
        XCTAssertEqual(result.appData?.routines.map(\.id), ["r_1"])
        XCTAssertEqual(result.appData?.customExercises.map(\.id), ["c_1"])
        XCTAssertEqual(result.rawKeysFound.count, 9)
    }

    func testLegacyAsyncStoragePicksNewestManifestAndHandlesSimpleTheme() throws {
        let olderDir = try makeTempDir("rct_older")
        let newerDir = try makeTempDir("rct_newer")
        defer {
            try? FileManager.default.removeItem(at: olderDir)
            try? FileManager.default.removeItem(at: newerDir)
        }

        let olderManifest = olderDir.appendingPathComponent("manifest.json")
        let newerManifest = newerDir.appendingPathComponent("manifest.json")
        try JSONSerialization.data(withJSONObject: ["workout_unit": "lbs", "trackit_theme": "dark"])
            .write(to: olderManifest)
        try JSONSerialization.data(withJSONObject: ["workout_unit": "kgs", "trackit_theme": "light"])
            .write(to: newerManifest)

        let past = Date(timeIntervalSince1970: 1700000000)
        let recent = Date(timeIntervalSince1970: 1760000000)
        try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: olderManifest.path)
        try FileManager.default.setAttributes([.modificationDate: recent], ofItemAtPath: newerManifest.path)

        let result = LegacyAsyncStorageMigrator(searchDirectories: [olderDir, newerDir]).migrate()
        XCTAssertEqual(result.sourceDirectory, newerDir)
        XCTAssertEqual(result.unit, .kgs)
        XCTAssertEqual(result.themeSettings?.scheme, .light)

        let empty = LegacyAsyncStorageMigrator(searchDirectories: [olderDir.appendingPathComponent("missing")]).migrate()
        XCTAssertFalse(empty.didFindLegacyStore)
    }

    // MARK: - PersistenceStore

    func testPersistenceStoreMigratesOnceAndRoundTrips() throws {
        let storeDir = try makeTempDir("store_v2")
        let legacyDir = try makeTempDir("rct_once")
        defer {
            try? FileManager.default.removeItem(at: storeDir)
            try? FileManager.default.removeItem(at: legacyDir)
        }

        let legacyStore = """
        { "workouts": [{ "id": "mig_1", "timestamp": "2026-02-01T12:00:00.000Z", "duration": 2100, "exercises": [] }] }
        """
        let manifest: [String: Any] = [
            "trackit_local_v1": NSNull(),
            "workout_unit": "kgs",
            "workout_rest_target": "75",
            "workout_mock_on": "0",
        ]
        try JSONSerialization.data(withJSONObject: manifest).write(to: legacyDir.appendingPathComponent("manifest.json"))
        try legacyStore.write(
            to: legacyDir.appendingPathComponent(LegacyAsyncStorageMigrator.md5Hex("trackit_local_v1")),
            atomically: true,
            encoding: .utf8
        )

        let migrator = LegacyAsyncStorageMigrator(searchDirectories: [legacyDir])
        let store = PersistenceStore(baseDirectory: storeDir, legacyMigrator: migrator)
        XCTAssertFalse(store.hasMigrationCompleted)

        let firstLoad = store.loadOrMigrate()
        XCTAssertTrue(firstLoad.didMigrateFromLegacy)
        XCTAssertTrue(store.hasMigrationCompleted)
        XCTAssertEqual(firstLoad.appData.workouts.map(\.id), ["mig_1"])
        XCTAssertEqual(firstLoad.settings.unit, .kgs)
        XCTAssertEqual(firstLoad.settings.restTargetSec, 75)

        // Overwrite v2 store and mutate legacy manifest; second load MUST read store_v2.json only
        let updatedData = PersistedAppData(
            workouts: [WorkoutSession(id: "v2_only", timestamp: "2026-03-01T12:00:00.000Z", duration: 1500)],
            routines: [Routine(id: "r_v2", name: "Full Body", exercises: [])],
            customExercises: []
        )
        let updatedSettings = PersistedSettings(
            themeSettings: ThemeSettings(scheme: .light, accentId: "teal", chartId: "jade"),
            unit: .lbs,
            restTargetSec: 150,
            useMock: true
        )
        let updatedSession = PersistedSessionState(
            activeWorkout: ActiveWorkoutState(id: "aw_1", startTimeMs: 1770000000000, routineName: "Full Body"),
            workoutDuration: 420,
            lastSetCompletedAtMs: 1770000300000,
            playingSet: PlayingSetState(exerciseIndex: 0, setIndex: 1, startTimeMs: 1770000350000)
        )
        try store.saveAppData(updatedData)
        try store.saveSettings(updatedSettings)
        try store.saveSession(updatedSession)
        try JSONSerialization.data(withJSONObject: ["workout_unit": "kgs"])
            .write(to: legacyDir.appendingPathComponent("manifest.json"))

        let secondLoad = store.loadOrMigrate()
        XCTAssertFalse(secondLoad.didMigrateFromLegacy)
        XCTAssertEqual(secondLoad.appData, updatedData)
        XCTAssertEqual(secondLoad.settings, updatedSettings)
        XCTAssertEqual(secondLoad.session, updatedSession)

        try store.clearSession()
        XCTAssertEqual(store.loadSession(), .empty)
    }

    func testPersistedSettingsBackwardCompatibleDecoding() throws {
        // Legacy JSON missing plateSoundEnabled and hapticsEnabled should default both to true
        let legacyJSON = #"{"unit":"kgs","restTargetSec":120,"useMock":true}"#
        let decodedLegacy = try JSONDecoder().decode(PersistedSettings.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decodedLegacy.unit, .kgs)
        XCTAssertEqual(decodedLegacy.restTargetSec, 120)
        XCTAssertEqual(decodedLegacy.useMock, true)
        XCTAssertTrue(decodedLegacy.plateSoundEnabled)
        XCTAssertTrue(decodedLegacy.hapticsEnabled)

        // Minimal empty object also gets defaults cleanly
        let decodedEmpty = try JSONDecoder().decode(PersistedSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(decodedEmpty, .defaultSettings)
        XCTAssertTrue(decodedEmpty.plateSoundEnabled)
        XCTAssertTrue(decodedEmpty.hapticsEnabled)

        // Explicit false values round-trip cleanly
        let disabled = PersistedSettings(
            themeSettings: ThemeSettings(scheme: .light, accentId: "steel", chartId: "olive"),
            unit: .lbs,
            restTargetSec: 60,
            useMock: false,
            plateSoundEnabled: false,
            hapticsEnabled: false
        )
        let encoded = try JSONEncoder().encode(disabled)
        let decodedDisabled = try JSONDecoder().decode(PersistedSettings.self, from: encoded)
        XCTAssertEqual(decodedDisabled, disabled)
        XCTAssertFalse(decodedDisabled.plateSoundEnabled)
        XCTAssertFalse(decodedDisabled.hapticsEnabled)
    }
}
