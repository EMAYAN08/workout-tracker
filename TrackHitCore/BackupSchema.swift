import Foundation

public struct ParsedBackup: Sendable, Equatable {
    public var workouts: [WorkoutSession]
    public var routines: [Routine]
    public var customExercises: [ExerciseTemplate]
    public var unit: WeightUnit?
    public var restTargetSec: Int?

    public init(
        workouts: [WorkoutSession] = [],
        routines: [Routine] = [],
        customExercises: [ExerciseTemplate] = [],
        unit: WeightUnit? = nil,
        restTargetSec: Int? = nil
    ) {
        self.workouts = workouts
        self.routines = routines
        self.customExercises = customExercises
        self.unit = unit
        self.restTargetSec = restTargetSec
    }
}

public struct BackupEnvelope: Codable, Sendable, Equatable {
    public var version: Int
    public var app: String
    public var exportedAt: String
    public var unit: WeightUnit
    public var restTargetSec: Int
    public var workouts: [WorkoutSession]
    public var routines: [Routine]
    public var customExercises: [ExerciseTemplate]

    public init(
        version: Int = 1,
        app: String = "trackit",
        exportedAt: String,
        unit: WeightUnit = .lbs,
        restTargetSec: Int = 90,
        workouts: [WorkoutSession],
        routines: [Routine],
        customExercises: [ExerciseTemplate]
    ) {
        self.version = version
        self.app = app
        self.exportedAt = exportedAt
        self.unit = unit
        self.restTargetSec = restTargetSec
        self.workouts = workouts
        self.routines = routines
        self.customExercises = customExercises
    }
}

public enum BackupSchemaError: Error, Sendable, LocalizedError, Equatable {
    case invalidJSON
    case unsupportedFormat

    public var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "Backup file is not valid JSON."
        case .unsupportedFormat:
            return "Unsupported backup format."
        }
    }
}

public enum BackupSchema {
    private static func isBool(_ value: Any) -> Bool {
        guard let num = value as? NSNumber else { return false }
        return CFGetTypeID(num) == CFBooleanGetTypeID()
    }

    private static func nonEmptyString(_ value: Any?) -> String? {
        guard let value = value, !(value is NSNull) else { return nil }
        if let s = value as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    private static func asId(_ raw: Any?, fallbackPrefix: String = "id") -> String {
        if let s = raw as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let n = raw as? NSNumber, !isBool(n) {
            return n.stringValue
        }
        if let dict = raw as? [String: Any] {
            if let idVal = dict["id"], !(idVal is NSNull) {
                return asId(idVal, fallbackPrefix: fallbackPrefix)
            }
            if let oid = dict["$oid"], !(oid is NSNull) {
                return asId(oid, fallbackPrefix: fallbackPrefix)
            }
            if let underscoreId = dict["_id"], !(underscoreId is NSNull) {
                return asId(underscoreId, fallbackPrefix: fallbackPrefix)
            }
        }
        let ms = Int64(Date().timeIntervalSince1970 * 1000.0)
        let suffix = UUID().uuidString.prefix(6).lowercased()
        return "\(fallbackPrefix)_\(ms)_\(suffix)"
    }

    private static func asDouble(_ value: Any?, fallback: Double = 0) -> Double {
        guard let value = value, !(value is NSNull), !isBool(value) else { return fallback }
        if let d = value as? Double, d.isFinite { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber {
            let d = n.doubleValue
            return d.isFinite ? d : fallback
        }
        if let s = value as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return fallback }
            if let d = Double(trimmed), d.isFinite { return d }
        }
        return fallback
    }

    private static func asOptionalDouble(_ value: Any?) -> Double? {
        guard let value = value, !(value is NSNull), !isBool(value) else { return nil }
        if let d = value as? Double, d.isFinite { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber {
            let d = n.doubleValue
            return d.isFinite ? d : nil
        }
        if let s = value as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let d = Double(trimmed), d.isFinite { return d }
        }
        return nil
    }

    private static func asInt(_ value: Any?, fallback: Int = 0) -> Int {
        Int(floor(asDouble(value, fallback: Double(fallback)) + 0.5))
    }

    private static func nonNull(_ value: Any?) -> Any? {
        guard let value = value, !(value is NSNull) else { return nil }
        return value
    }

    private static func asIso(_ value: Any?, fallbackNow: Bool = true) -> String? {
        if let resolved = DateParsing.isoString(fromAny: value) {
            return resolved
        }
        return fallbackNow ? DateParsing.isoString(from: Date()) : nil
    }

    private static func normalizeSet(_ raw: [String: Any]) -> WorkoutSet {
        let typeStr = nonEmptyString(raw["type"]) ?? SetType.working.rawValue
        return WorkoutSet(
            type: typeStr,
            reps: asDouble(raw["reps"], fallback: 0),
            weight: asDouble(raw["weight"], fallback: 0),
            completedAt: asOptionalDouble(raw["completedAt"]),
            restTimeTaken: asInt(raw["restTimeTaken"], fallback: 0)
        )
    }

    private static func normalizeExerciseTemplate(_ raw: [String: Any]) -> ExerciseTemplate {
        let id = asId(nonNull(raw["id"]) ?? nonNull(raw["_id"]), fallbackPrefix: "ex")
        let name = nonEmptyString(raw["name"]) ?? "Exercise"
        let group = (nonEmptyString(raw["muscleGroup"]) ?? nonEmptyString(raw["bodyPart"]) ?? "other").lowercased()
        let gifUrl = nonEmptyString(raw["gifUrl"])
        let unit = WeightUnit(lossy: raw["unitSaved"] as? String)
        let defaultSets: [WorkoutSet]
        if let setsRaw = raw["defaultSets"] as? [[String: Any]] {
            defaultSets = setsRaw.map(normalizeSet)
        } else if let setsAny = raw["defaultSets"] as? [Any] {
            defaultSets = setsAny.compactMap { $0 as? [String: Any] }.map(normalizeSet)
        } else {
            defaultSets = [WorkoutSet(type: SetType.working.rawValue, reps: 10, weight: 0)]
        }
        return ExerciseTemplate(
            id: id,
            name: name,
            muscleGroup: group,
            gifUrl: gifUrl,
            unitSaved: unit,
            defaultSets: defaultSets
        )
    }

    private static func normalizeWorkoutExercise(_ raw: [String: Any]) -> WorkoutExercise {
        let id = asId(nonNull(raw["id"]) ?? nonNull(raw["_id"]), fallbackPrefix: "ex")
        let name = nonEmptyString(raw["name"]) ?? "Exercise"
        let group = (nonEmptyString(raw["muscleGroup"]) ?? nonEmptyString(raw["bodyPart"]) ?? "other").lowercased()
        let gifUrl = nonEmptyString(raw["gifUrl"])
        let unit = WeightUnit(lossy: raw["unitSaved"] as? String)
        let sets: [WorkoutSet]
        if let setsAny = raw["sets"] as? [Any] {
            sets = setsAny.compactMap { $0 as? [String: Any] }.map(normalizeSet)
        } else {
            sets = []
        }
        return WorkoutExercise(
            id: id,
            name: name,
            muscleGroup: group,
            gifUrl: gifUrl,
            unitSaved: unit,
            sets: sets
        )
    }

    public static func normalizeWorkout(_ raw: [String: Any]) -> WorkoutSession {
        let tsCandidate = nonNull(raw["timestamp"]) ?? nonNull(raw["startTime"]) ?? nonNull(raw["createdAt"]) ?? nonNull(raw["date"])
        let timestamp = asIso(tsCandidate, fallbackNow: true) ?? DateParsing.isoString(from: Date())
        let startTime = asIso(raw["startTime"], fallbackNow: false)
        let endTime = asIso(raw["endTime"], fallbackNow: false)
        let duration = asInt(nonNull(raw["duration"]) ?? nonNull(raw["durationSeconds"]), fallback: 0)
        let unit = WeightUnit(lossy: raw["unitSaved"] as? String)
        let routineId = nonEmptyString(raw["routineId"])
        let routineName = nonEmptyString(raw["routineName"])
        let autoFinished = raw["autoFinished"] as? Bool
        let exercises: [WorkoutExercise]
        if let exAny = raw["exercises"] as? [Any] {
            exercises = exAny.compactMap { $0 as? [String: Any] }.map(normalizeWorkoutExercise)
        } else {
            exercises = []
        }
        return WorkoutSession(
            id: asId(nonNull(raw["id"]) ?? nonNull(raw["_id"]), fallbackPrefix: "wk"),
            timestamp: timestamp,
            startTime: startTime,
            endTime: endTime,
            duration: duration,
            unitSaved: unit,
            routineId: routineId,
            routineName: routineName,
            autoFinished: autoFinished,
            exercises: exercises
        )
    }

    public static func normalizeRoutine(_ raw: [String: Any]) -> Routine {
        let exercises: [ExerciseTemplate]
        if let exAny = raw["exercises"] as? [Any] {
            exercises = exAny.compactMap { $0 as? [String: Any] }.map(normalizeExerciseTemplate)
        } else {
            exercises = []
        }
        return Routine(
            id: asId(nonNull(raw["id"]) ?? nonNull(raw["_id"]), fallbackPrefix: "rt"),
            name: nonEmptyString(raw["name"]) ?? "Routine",
            exercises: exercises
        )
    }

    public static func normalizeCustomExercise(_ raw: [String: Any]) -> ExerciseTemplate {
        normalizeExerciseTemplate(raw)
    }

    private static func pickArray(_ dict: [String: Any]?, keys: [String]) -> [[String: Any]]? {
        guard let dict = dict else { return nil }
        for key in keys {
            if let arr = dict[key] as? [Any] {
                return arr.compactMap { $0 as? [String: Any] }
            }
        }
        return nil
    }

    public static func parseBackup(jsonString: String) throws -> ParsedBackup {
        guard let data = jsonString.data(using: .utf8) else {
            throw BackupSchemaError.invalidJSON
        }
        return try parseBackup(data: data)
    }

    /// Parses TrackHit envelopes, Mongo dumps, Mongoose `{ documents }`/`{ docs }`, and raw top-level arrays.
    public static func parseBackup(data: Data) throws -> ParsedBackup {
        let jsonObject: Any
        do {
            jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw BackupSchemaError.invalidJSON
        }

        if let arr = jsonObject as? [Any] {
            let dicts = arr.compactMap { $0 as? [String: Any] }
            let looksWorkout = dicts.contains { item in
                let hasExercises = item["exercises"] != nil && !(item["exercises"] is NSNull)
                let hasTimestamp = item["timestamp"] != nil && !(item["timestamp"] is NSNull)
                let hasDuration = item["duration"] != nil && !(item["duration"] is NSNull)
                return hasExercises && (hasTimestamp || hasDuration)
            }
            if looksWorkout {
                return ParsedBackup(workouts: dicts.map(normalizeWorkout))
            }
            let looksRoutine = dicts.contains { item in
                let hasName = nonEmptyString(item["name"]) != nil
                let hasExercisesArray = item["exercises"] is [Any]
                let missingTimestamp = item["timestamp"] == nil || item["timestamp"] is NSNull
                return hasName && hasExercisesArray && missingTimestamp
            }
            if looksRoutine {
                return ParsedBackup(routines: dicts.map(normalizeRoutine))
            }
            return ParsedBackup(customExercises: dicts.map(normalizeCustomExercise))
        }

        guard let dict = jsonObject as? [String: Any] else {
            throw BackupSchemaError.unsupportedFormat
        }

        let workoutsRaw = pickArray(dict, keys: ["workouts", "Workouts", "workoutHistory"])
            ?? pickArray(dict["workouts"] as? [String: Any], keys: ["documents", "docs"])
            ?? []
        let routinesRaw = pickArray(dict, keys: ["routines", "Routines"])
            ?? pickArray(dict["routines"] as? [String: Any], keys: ["documents", "docs"])
            ?? []
        let customRaw = pickArray(
            dict,
            keys: ["customExercises", "custom_exercises", "customexercises", "CustomExercise", "customExercise"]
        )
            ?? pickArray(dict["customExercises"] as? [String: Any], keys: ["documents", "docs"])
            ?? []

        let unit: WeightUnit?
        if let u = dict["unit"] as? String {
            let lower = u.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower == "kgs" { unit = .kgs }
            else if lower == "lbs" { unit = .lbs }
            else { unit = nil }
        } else {
            unit = nil
        }

        let restTargetSec: Int?
        if let r = asOptionalDouble(dict["restTargetSec"]) {
            restTargetSec = Int(floor(r + 0.5))
        } else {
            restTargetSec = nil
        }

        return ParsedBackup(
            workouts: workoutsRaw.map(normalizeWorkout),
            routines: routinesRaw.map(normalizeRoutine),
            customExercises: customRaw.map(normalizeCustomExercise),
            unit: unit,
            restTargetSec: restTargetSec
        )
    }

    public static func buildBackup(
        workouts: [WorkoutSession],
        routines: [Routine],
        customExercises: [ExerciseTemplate],
        unit: WeightUnit = .lbs,
        restTargetSec: Int = 90,
        exportedAt: Date = Date()
    ) -> BackupEnvelope {
        BackupEnvelope(
            version: 1,
            app: "trackit",
            exportedAt: DateParsing.isoString(from: exportedAt),
            unit: unit,
            restTargetSec: restTargetSec,
            workouts: workouts,
            routines: routines,
            customExercises: customExercises
        )
    }

    public static func encodeBackupData(
        workouts: [WorkoutSession],
        routines: [Routine],
        customExercises: [ExerciseTemplate],
        unit: WeightUnit = .lbs,
        restTargetSec: Int = 90,
        exportedAt: Date = Date()
    ) throws -> Data {
        let envelope = buildBackup(
            workouts: workouts,
            routines: routines,
            customExercises: customExercises,
            unit: unit,
            restTargetSec: restTargetSec,
            exportedAt: exportedAt
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        return try encoder.encode(envelope)
    }
}
