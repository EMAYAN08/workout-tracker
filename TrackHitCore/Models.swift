import Foundation

// MARK: - Core Enums

public enum WeightUnit: String, Codable, Sendable, CaseIterable, Equatable, Hashable {
    case lbs
    case kgs

    public var label: String { rawValue }

    public var toggled: WeightUnit {
        self == .lbs ? .kgs : .lbs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        self = raw == "kgs" ? .kgs : .lbs
    }

    public init(lossy raw: String?) {
        self = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "kgs" ? .kgs : .lbs
    }
}

public enum AppColorScheme: String, Codable, Sendable, CaseIterable, Equatable, Hashable {
    case dark
    case light

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        self = raw == "light" ? .light : .dark
    }
}

public enum SetType: String, Codable, Sendable, CaseIterable, Equatable, Hashable {
    case working = "Working"
    case warmup = "Warmup"
    case drop = "Drop"
    case failure = "Failure"

    public init(rawValueOrDefault raw: String?) {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            self = .working
            return
        }
        if let exact = SetType.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            self = exact
        } else {
            self = .working
        }
    }
}

// MARK: - Date Parsing Helpers

public enum DateParsing {
    private static let formatterLock = NSLock()

    private nonisolated(unsafe) static let cachedISOFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private nonisolated(unsafe) static let cachedISOStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private nonisolated(unsafe) static let cachedLocalDateTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f
    }()

    private nonisolated(unsafe) static let cachedLocalDate: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// Howard Hinnant's civil-to-days algorithm (days since 1970-01-01 UTC).
    private static func daysFromCivil(year y: Int, month m: Int, day d: Int) -> Int64 {
        let yr = Int64(m <= 2 ? y - 1 : y)
        let era = (yr >= 0 ? yr : yr - 399) / 400
        let yoe = yr - era * 400
        let mp = Int64(m) + (m > 2 ? -3 : 9)
        let doy = (153 * mp + 2) / 5 + Int64(d) - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    private static func maxDayInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 1, 3, 5, 7, 8, 10, 12: return 31
        case 4, 6, 9, 11: return 30
        case 2:
            let isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)
            return isLeap ? 29 : 28
        default:
            return 0
        }
    }

    private enum FastParseResult {
        case parsed(Date)
        case invalid
        case unrecognized
    }

    /// Zero-allocation ASCII fast path for standard ISO-8601 (`YYYY-MM-DDTHH:mm:ss(.fff)?(Z|±HH:MM|±HHMM)`),
    /// naive local datetime (`YYYY-MM-DDTHH:mm:ss`), and date-only (`YYYY-MM-DD`).
    private static func parseASCIIFast(_ raw: String) -> FastParseResult {
        let bytes = Array(raw.utf8)
        let n = bytes.count
        guard n >= 10 else { return .unrecognized }

        @inline(__always)
        func parseDigits(_ start: Int, _ count: Int) -> Int? {
            guard start + count <= n else { return nil }
            var value = 0
            for i in start..<(start + count) {
                let b = bytes[i]
                guard b >= 48 && b <= 57 else { return nil }
                value = value * 10 + Int(b - 48)
            }
            return value
        }

        // YYYY-MM-DD
        guard bytes[4] == 45, bytes[7] == 45,
              let year = parseDigits(0, 4),
              let month = parseDigits(5, 2),
              let day = parseDigits(8, 2) else {
            return .unrecognized
        }

        guard month >= 1, month <= 12,
              day >= 1, day <= maxDayInMonth(year: year, month: month) else {
            return .invalid
        }

        // Date-only "YYYY-MM-DD" in local timezone (matches DateFormatter behavior)
        if n == 10 {
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = day
            return Calendar.current.date(from: comps).map { .parsed($0) } ?? .invalid
        }

        // Expect 'T' (84) or 't' (116) or space (32) followed by HH:mm:ss
        guard n >= 19,
              (bytes[10] == 84 || bytes[10] == 116 || bytes[10] == 32),
              bytes[13] == 58, bytes[16] == 58,
              let hour = parseDigits(11, 2),
              let minute = parseDigits(14, 2),
              let second = parseDigits(17, 2) else {
            return .unrecognized
        }

        guard hour <= 23, minute <= 59, second <= 59 else {
            return .invalid
        }

        // Naive local datetime "YYYY-MM-DDTHH:mm:ss"
        if n == 19 {
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = day
            comps.hour = hour
            comps.minute = minute
            comps.second = second
            return Calendar.current.date(from: comps).map { .parsed($0) } ?? .invalid
        }

        var idx = 19
        var fractionalSeconds = 0.0

        // Optional fractional seconds ".sss..."
        if idx < n && bytes[idx] == 46 {
            idx += 1
            var digitCount = 0
            var scale = 1.0
            while idx < n {
                let b = bytes[idx]
                guard b >= 48 && b <= 57 else { break }
                scale *= 0.1
                fractionalSeconds += Double(b - 48) * scale
                digitCount += 1
                idx += 1
            }
            guard digitCount > 0 else { return .invalid }
        }

        guard idx < n else {
            // Naive local datetime with fractional seconds
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = day
            comps.hour = hour
            comps.minute = minute
            comps.second = second
            guard let base = Calendar.current.date(from: comps) else { return .invalid }
            return .parsed(base.addingTimeInterval(fractionalSeconds))
        }

        // Timezone specifier: 'Z'/'z' or ±HH:MM / ±HHMM
        let tzOffsetSec: Int
        let tzByte = bytes[idx]
        if tzByte == 90 || tzByte == 122 { // 'Z' or 'z'
            guard idx + 1 == n else { return .invalid }
            tzOffsetSec = 0
        } else if tzByte == 43 || tzByte == 45 { // '+' or '-'
            let sign = tzByte == 43 ? 1 : -1
            idx += 1
            let remaining = n - idx
            let tzHour: Int
            let tzMin: Int
            if remaining == 5 && bytes[idx + 2] == 58 { // HH:MM
                guard let h = parseDigits(idx, 2), let m = parseDigits(idx + 3, 2) else { return .invalid }
                tzHour = h
                tzMin = m
            } else if remaining == 4 { // HHMM
                guard let h = parseDigits(idx, 2), let m = parseDigits(idx + 2, 2) else { return .invalid }
                tzHour = h
                tzMin = m
            } else {
                return .unrecognized
            }
            guard tzHour <= 23, tzMin <= 59 else { return .invalid }
            tzOffsetSec = sign * (tzHour * 3600 + tzMin * 60)
        } else {
            return .unrecognized
        }

        let days = daysFromCivil(year: year, month: month, day: day)
        let wholeSeconds = days * 86_400 + Int64(hour * 3600 + minute * 60 + second) - Int64(tzOffsetSec)
        return .parsed(Date(timeIntervalSince1970: Double(wholeSeconds) + fractionalSeconds))
    }

    public static func parseDate(_ value: String?) -> Date? {
        guard let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        switch parseASCIIFast(raw) {
        case .parsed(let date):
            return date
        case .invalid:
            return nil
        case .unrecognized:
            break
        }

        // Fallback only for rare non-standard date strings
        formatterLock.lock()
        defer { formatterLock.unlock() }
        if let date = cachedISOFractional.date(from: raw) {
            return date
        }
        if let date = cachedISOStandard.date(from: raw) {
            return date
        }
        if let date = cachedLocalDateTime.date(from: raw) {
            return date
        }
        return cachedLocalDate.date(from: raw)
    }

    public static func isoString(from date: Date) -> String {
        formatterLock.lock()
        defer { formatterLock.unlock() }
        return cachedISOFractional.string(from: date)
    }

    public static func parseEpochMs(from raw: Any?) -> Double? {
        guard let raw = raw else { return nil }
        if let d = raw as? Double, d.isFinite {
            return d
        }
        if let i = raw as? Int {
            return Double(i)
        }
        if let n = raw as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() {
            let v = n.doubleValue
            return v.isFinite ? v : nil
        }
        if let s = raw as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let d = Double(trimmed), d.isFinite {
                return d
            }
            if let date = parseDate(trimmed) {
                return date.timeIntervalSince1970 * 1000.0
            }
        }
        return nil
    }

    public static func isoString(fromAny value: Any?) -> String? {
        guard let value = value else { return nil }
        if let dict = value as? [String: Any], let inner = dict["$date"] {
            return isoString(fromAny: inner)
        }
        if let d = value as? Date {
            return isoString(from: d)
        }
        if let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() {
            let ms = n.doubleValue
            guard ms.isFinite else { return nil }
            return isoString(from: Date(timeIntervalSince1970: ms / 1000.0))
        }
        if let s = value as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if let date = parseDate(trimmed) {
                return isoString(from: date)
            }
            return nil
        }
        return nil
    }
}

// MARK: - Flexible Decoding Helpers

enum FlexibleDecode {
    static func double<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K, default defaultValue: Double = 0) -> Double {
        return optionalDouble(from: container, forKey: key) ?? defaultValue
    }

    static func optionalDouble<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K) -> Double? {
        guard container.contains(key) else { return nil }
        if (try? container.decodeNil(forKey: key)) == true { return nil }
        if let d = try? container.decode(Double.self, forKey: key) {
            return d.isFinite ? d : nil
        }
        if let i = try? container.decode(Int.self, forKey: key) {
            return Double(i)
        }
        if let s = try? container.decode(String.self, forKey: key) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let d = Double(trimmed), d.isFinite else { return nil }
            return d
        }
        return nil
    }

    static func int<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K, default defaultValue: Int = 0) -> Int {
        guard container.contains(key) else { return defaultValue }
        if (try? container.decodeNil(forKey: key)) == true { return defaultValue }
        if let i = try? container.decode(Int.self, forKey: key) {
            return i
        }
        if let d = try? container.decode(Double.self, forKey: key), d.isFinite {
            return Int(d.rounded())
        }
        if let s = try? container.decode(String.self, forKey: key) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if let i = Int(trimmed) { return i }
            if let d = Double(trimmed), d.isFinite { return Int(d.rounded()) }
        }
        return defaultValue
    }

    static func textValue<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K) -> String? {
        guard container.contains(key) else { return nil }
        if (try? container.decodeNil(forKey: key)) == true { return nil }
        if let s = try? container.decode(String.self, forKey: key) {
            return s
        }
        if let i = try? container.decode(Int.self, forKey: key) {
            return String(i)
        }
        if let d = try? container.decode(Double.self, forKey: key), d.isFinite {
            return formatRawNumericText(d)
        }
        return nil
    }

    static func isoString<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K) -> String? {
        guard container.contains(key) else { return nil }
        if (try? container.decodeNil(forKey: key)) == true { return nil }
        if let s = try? container.decode(String.self, forKey: key) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let d = try? container.decode(Double.self, forKey: key), d.isFinite {
            return DateParsing.isoString(from: Date(timeIntervalSince1970: d / 1000.0))
        }
        if let i = try? container.decode(Int.self, forKey: key) {
            return DateParsing.isoString(from: Date(timeIntervalSince1970: Double(i) / 1000.0))
        }
        return nil
    }

    static func epochMs<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K) -> Double? {
        guard container.contains(key) else { return nil }
        if (try? container.decodeNil(forKey: key)) == true { return nil }
        if let d = try? container.decode(Double.self, forKey: key), d.isFinite {
            return d
        }
        if let i = try? container.decode(Int.self, forKey: key) {
            return Double(i)
        }
        if let s = try? container.decode(String.self, forKey: key) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if let d = Double(trimmed), d.isFinite {
                return d
            }
            if let date = DateParsing.parseDate(trimmed) {
                return date.timeIntervalSince1970 * 1000.0
            }
        }
        return nil
    }

    static func formatRawNumericText(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        if value.truncatingRemainder(dividingBy: 1) == 0,
           value >= Double(Int.min / 2),
           value <= Double(Int.max / 2) {
            return String(Int(value))
        }
        return String(value)
    }
}

// MARK: - Workout Models

public struct WorkoutSet: Codable, Sendable, Equatable, Hashable {
    public var type: String
    public var reps: Double
    public var weight: Double
    public var completedAt: Double?
    public var restTimeTaken: Int

    public init(
        type: String = SetType.working.rawValue,
        reps: Double = 0,
        weight: Double = 0,
        completedAt: Double? = nil,
        restTimeTaken: Int = 0
    ) {
        self.type = type
        self.reps = reps
        self.weight = weight
        self.completedAt = completedAt
        self.restTimeTaken = restTimeTaken
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case reps
        case weight
        case completedAt
        case restTimeTaken
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedType = (try? container.decodeIfPresent(String.self, forKey: .type))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.type = (decodedType?.isEmpty == false) ? decodedType! : SetType.working.rawValue
        self.reps = FlexibleDecode.double(from: container, forKey: .reps)
        self.weight = FlexibleDecode.double(from: container, forKey: .weight)
        self.completedAt = FlexibleDecode.optionalDouble(from: container, forKey: .completedAt)
        self.restTimeTaken = FlexibleDecode.int(from: container, forKey: .restTimeTaken)
    }
}

public struct ExerciseTemplate: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var name: String
    public var muscleGroup: String
    public var gifUrl: String?
    public var unitSaved: WeightUnit
    public var defaultSets: [WorkoutSet]

    public init(
        id: String,
        name: String,
        muscleGroup: String,
        gifUrl: String? = nil,
        unitSaved: WeightUnit = .lbs,
        defaultSets: [WorkoutSet] = []
    ) {
        self.id = id
        self.name = name
        self.muscleGroup = muscleGroup
        self.gifUrl = gifUrl
        self.unitSaved = unitSaved
        self.defaultSets = defaultSets
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case muscleGroup
        case gifUrl
        case unitSaved
        case defaultSets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "Exercise"
        self.muscleGroup = ((try? container.decodeIfPresent(String.self, forKey: .muscleGroup)) ?? "other").lowercased()
        self.gifUrl = try? container.decodeIfPresent(String.self, forKey: .gifUrl)
        self.unitSaved = (try? container.decodeIfPresent(WeightUnit.self, forKey: .unitSaved)) ?? .lbs
        self.defaultSets = (try? container.decodeIfPresent([WorkoutSet].self, forKey: .defaultSets)) ?? []
    }
}

public typealias CustomExercise = ExerciseTemplate

public struct WorkoutExercise: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var name: String
    public var muscleGroup: String
    public var gifUrl: String?
    public var unitSaved: WeightUnit
    public var sets: [WorkoutSet]

    public init(
        id: String,
        name: String,
        muscleGroup: String,
        gifUrl: String? = nil,
        unitSaved: WeightUnit = .lbs,
        sets: [WorkoutSet] = []
    ) {
        self.id = id
        self.name = name
        self.muscleGroup = muscleGroup
        self.gifUrl = gifUrl
        self.unitSaved = unitSaved
        self.sets = sets
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case muscleGroup
        case gifUrl
        case unitSaved
        case sets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "Exercise"
        self.muscleGroup = ((try? container.decodeIfPresent(String.self, forKey: .muscleGroup)) ?? "other").lowercased()
        self.gifUrl = try? container.decodeIfPresent(String.self, forKey: .gifUrl)
        self.unitSaved = (try? container.decodeIfPresent(WeightUnit.self, forKey: .unitSaved)) ?? .lbs
        self.sets = (try? container.decodeIfPresent([WorkoutSet].self, forKey: .sets)) ?? []
    }
}

public struct WorkoutSession: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var timestamp: String
    public var startTime: String?
    public var endTime: String?
    public var duration: Int
    public var unitSaved: WeightUnit
    public var routineId: String?
    public var routineName: String?
    public var autoFinished: Bool?
    public var exercises: [WorkoutExercise]

    public var isRestDay: Bool {
        exercises.isEmpty
    }

    public var resolvedDate: Date? {
        DateParsing.parseDate(timestamp) ?? DateParsing.parseDate(startTime)
    }

    public init(
        id: String,
        timestamp: String,
        startTime: String? = nil,
        endTime: String? = nil,
        duration: Int = 0,
        unitSaved: WeightUnit = .lbs,
        routineId: String? = nil,
        routineName: String? = nil,
        autoFinished: Bool? = nil,
        exercises: [WorkoutExercise] = []
    ) {
        self.id = id
        self.timestamp = timestamp
        self.startTime = startTime
        self.endTime = endTime
        self.duration = duration
        self.unitSaved = unitSaved
        self.routineId = routineId
        self.routineName = routineName
        self.autoFinished = autoFinished
        self.exercises = exercises
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case startTime
        case endTime
        case duration
        case unitSaved
        case routineId
        case routineName
        case autoFinished
        case exercises
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedStart = FlexibleDecode.isoString(from: container, forKey: .startTime)
        let decodedTimestamp = FlexibleDecode.isoString(from: container, forKey: .timestamp)
        self.timestamp = decodedTimestamp ?? decodedStart ?? DateParsing.isoString(from: Date())
        self.startTime = decodedStart
        self.endTime = FlexibleDecode.isoString(from: container, forKey: .endTime)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.duration = FlexibleDecode.int(from: container, forKey: .duration)
        self.unitSaved = (try? container.decodeIfPresent(WeightUnit.self, forKey: .unitSaved)) ?? .lbs
        self.routineId = try? container.decodeIfPresent(String.self, forKey: .routineId)
        self.routineName = try? container.decodeIfPresent(String.self, forKey: .routineName)
        self.autoFinished = try? container.decodeIfPresent(Bool.self, forKey: .autoFinished)
        self.exercises = (try? container.decodeIfPresent([WorkoutExercise].self, forKey: .exercises)) ?? []
    }
}

public struct Routine: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var name: String
    public var exercises: [ExerciseTemplate]

    public init(id: String, name: String, exercises: [ExerciseTemplate] = []) {
        self.id = id
        self.name = name
        self.exercises = exercises
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case exercises
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "Routine"
        self.exercises = (try? container.decodeIfPresent([ExerciseTemplate].self, forKey: .exercises)) ?? []
    }
}

// MARK: - Active Workout Models

public struct ActiveSet: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: UUID
    public var type: String
    public var weightText: String
    public var repsText: String
    public var completedAt: Double?
    public var restTimeTaken: Int

    public var weightValue: Double {
        let trimmed = weightText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let v = Double(trimmed), v.isFinite else { return 0 }
        return v
    }

    public var repsValue: Double {
        let trimmed = repsText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let v = Double(trimmed), v.isFinite else { return 0 }
        return v
    }

    /// Requires a positive numeric rep count (matches in-app set completion rules).
    public var hasReps: Bool {
        repsValue > 0
    }

    public var isCompleted: Bool {
        guard let completedAt = completedAt else { return false }
        return completedAt != 0
    }

    public init(
        id: UUID = UUID(),
        type: String = SetType.working.rawValue,
        weightText: String = "",
        repsText: String = "",
        completedAt: Double? = nil,
        restTimeTaken: Int = 0
    ) {
        self.id = id
        self.type = type
        self.weightText = weightText
        self.repsText = repsText
        self.completedAt = completedAt
        self.restTimeTaken = restTimeTaken
    }

    public func toWorkoutSet() -> WorkoutSet {
        WorkoutSet(
            type: type,
            reps: repsValue,
            weight: weightValue,
            completedAt: completedAt,
            restTimeTaken: restTimeTaken
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case type
        case weightText
        case repsText
        case weight
        case reps
        case completedAt
        case restTimeTaken
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let uuidString = try? container.decodeIfPresent(String.self, forKey: .id),
           let parsed = UUID(uuidString: uuidString) {
            self.id = parsed
        } else if let uuid = try? container.decodeIfPresent(UUID.self, forKey: .id) {
            self.id = uuid
        } else {
            self.id = UUID()
        }

        let decodedType = (try? container.decodeIfPresent(String.self, forKey: .type))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.type = (decodedType?.isEmpty == false) ? decodedType! : SetType.working.rawValue
        self.weightText = FlexibleDecode.textValue(from: container, forKey: .weightText)
            ?? FlexibleDecode.textValue(from: container, forKey: .weight)
            ?? ""
        self.repsText = FlexibleDecode.textValue(from: container, forKey: .repsText)
            ?? FlexibleDecode.textValue(from: container, forKey: .reps)
            ?? ""
        self.completedAt = FlexibleDecode.optionalDouble(from: container, forKey: .completedAt)
        self.restTimeTaken = FlexibleDecode.int(from: container, forKey: .restTimeTaken)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encode(weightText, forKey: .weightText)
        try container.encode(repsText, forKey: .repsText)
        try container.encodeIfPresent(completedAt, forKey: .completedAt)
        try container.encode(restTimeTaken, forKey: .restTimeTaken)
    }
}

public struct ActiveExercise: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var name: String
    public var muscleGroup: String
    public var gifUrl: String?
    public var sets: [ActiveSet]

    public init(
        id: String,
        name: String,
        muscleGroup: String,
        gifUrl: String? = nil,
        sets: [ActiveSet] = []
    ) {
        self.id = id
        self.name = name
        self.muscleGroup = muscleGroup
        self.gifUrl = gifUrl
        self.sets = sets
    }

    public func toWorkoutExercise(unit: WeightUnit) -> WorkoutExercise {
        WorkoutExercise(
            id: id,
            name: name,
            muscleGroup: muscleGroup,
            gifUrl: gifUrl,
            unitSaved: unit,
            sets: sets.map { $0.toWorkoutSet() }
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case muscleGroup
        case gifUrl
        case sets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "Exercise"
        self.muscleGroup = ((try? container.decodeIfPresent(String.self, forKey: .muscleGroup)) ?? "other").lowercased()
        self.gifUrl = try? container.decodeIfPresent(String.self, forKey: .gifUrl)
        self.sets = (try? container.decodeIfPresent([ActiveSet].self, forKey: .sets)) ?? []
    }
}

public struct ActiveWorkoutState: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var startTimeMs: Double
    public var routineId: String?
    public var routineName: String?
    public var exercises: [ActiveExercise]

    public init(
        id: String,
        startTimeMs: Double,
        routineId: String? = nil,
        routineName: String? = nil,
        exercises: [ActiveExercise] = []
    ) {
        self.id = id
        self.startTimeMs = startTimeMs
        self.routineId = routineId
        self.routineName = routineName
        self.exercises = exercises
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case startTimeMs
        case startTime
        case routineId
        case routineName
        case exercises
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let start = FlexibleDecode.epochMs(from: container, forKey: .startTimeMs)
            ?? FlexibleDecode.epochMs(from: container, forKey: .startTime)
            ?? Date().timeIntervalSince1970 * 1000.0
        self.startTimeMs = start
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? "wk_\(Int(start))"
        self.routineId = try? container.decodeIfPresent(String.self, forKey: .routineId)
        self.routineName = try? container.decodeIfPresent(String.self, forKey: .routineName)
        self.exercises = (try? container.decodeIfPresent([ActiveExercise].self, forKey: .exercises)) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(startTimeMs, forKey: .startTimeMs)
        try container.encodeIfPresent(routineId, forKey: .routineId)
        try container.encodeIfPresent(routineName, forKey: .routineName)
        try container.encode(exercises, forKey: .exercises)
    }
}

public struct PlayingSetState: Codable, Sendable, Equatable, Hashable {
    public var exerciseIndex: Int
    public var setIndex: Int
    public var startTimeMs: Double

    public init(exerciseIndex: Int, setIndex: Int, startTimeMs: Double) {
        self.exerciseIndex = exerciseIndex
        self.setIndex = setIndex
        self.startTimeMs = startTimeMs
    }

    private enum CodingKeys: String, CodingKey {
        case exerciseIndex
        case setIndex
        case startTimeMs
        case startTime
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.exerciseIndex = FlexibleDecode.int(from: container, forKey: .exerciseIndex)
        self.setIndex = FlexibleDecode.int(from: container, forKey: .setIndex)
        self.startTimeMs = FlexibleDecode.epochMs(from: container, forKey: .startTimeMs)
            ?? FlexibleDecode.epochMs(from: container, forKey: .startTime)
            ?? Date().timeIntervalSince1970 * 1000.0
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(exerciseIndex, forKey: .exerciseIndex)
        try container.encode(setIndex, forKey: .setIndex)
        try container.encode(startTimeMs, forKey: .startTimeMs)
    }
}

// MARK: - Settings & App Data

public struct ThemeSettings: Codable, Sendable, Equatable, Hashable {
    public var scheme: AppColorScheme
    public var accentId: String
    public var chartId: String
    public var accentHex: String
    public var chartHex: String
    public var highContrast: Bool
    public var recentCustomHexes: [String]

    public static let maxRecentCustomHexes = 5

    public static let defaultSettings = ThemeSettings(
        scheme: .dark,
        accentId: ThemeTokens.defaultAccentId,
        chartId: ThemeTokens.defaultChartId,
        accentHex: "",
        chartHex: "",
        highContrast: false,
        recentCustomHexes: []
    )

    public init(
        scheme: AppColorScheme = .dark,
        accentId: String = ThemeTokens.defaultAccentId,
        chartId: String = ThemeTokens.defaultChartId,
        accentHex: String = "",
        chartHex: String = "",
        highContrast: Bool = false,
        recentCustomHexes: [String] = []
    ) {
        self.scheme = scheme
        self.accentId = accentId
        self.chartId = chartId
        self.accentHex = accentHex
        self.chartHex = chartHex
        self.highContrast = highContrast
        self.recentCustomHexes = Self.sanitizedRecentHexes(recentCustomHexes)
    }

    public static func sanitizedRecentHexes(_ raw: [String], limit: Int = maxRecentCustomHexes) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        result.reserveCapacity(min(limit, raw.count))
        for item in raw {
            guard let normalized = ThemeTokens.normalizeHex(item) else { continue }
            if seen.insert(normalized).inserted {
                result.append(normalized)
                if result.count >= limit { break }
            }
        }
        return result
    }

    public mutating func recordRecentCustomHex(_ hex: String, limit: Int = maxRecentCustomHexes) {
        guard let normalized = ThemeTokens.normalizeHex(hex) else { return }
        var updated = recentCustomHexes.filter { $0 != normalized }
        updated.insert(normalized, at: 0)
        recentCustomHexes = Array(updated.prefix(limit))
    }

    private enum CodingKeys: String, CodingKey {
        case scheme
        case accentId
        case chartId
        case accentHex
        case chartHex
        case highContrast
        case recentCustomHexes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.scheme = (try? container.decodeIfPresent(AppColorScheme.self, forKey: .scheme)) ?? .dark
        let aId = (try? container.decodeIfPresent(String.self, forKey: .accentId))?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cId = (try? container.decodeIfPresent(String.self, forKey: .chartId))?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.accentId = (aId?.isEmpty == false) ? aId! : ThemeTokens.defaultAccentId
        self.chartId = (cId?.isEmpty == false) ? cId! : ThemeTokens.defaultChartId
        self.accentHex = (try? container.decodeIfPresent(String.self, forKey: .accentHex)) ?? ""
        self.chartHex = (try? container.decodeIfPresent(String.self, forKey: .chartHex)) ?? ""
        self.highContrast = (try? container.decodeIfPresent(Bool.self, forKey: .highContrast)) ?? false
        let rawRecents = (try? container.decodeIfPresent([String].self, forKey: .recentCustomHexes)) ?? []
        self.recentCustomHexes = Self.sanitizedRecentHexes(rawRecents)
    }
}

public struct PersistedAppData: Codable, Sendable, Equatable {
    public var workouts: [WorkoutSession]
    public var routines: [Routine]
    public var customExercises: [ExerciseTemplate]

    public static let empty = PersistedAppData(workouts: [], routines: [], customExercises: [])

    public init(
        workouts: [WorkoutSession] = [],
        routines: [Routine] = [],
        customExercises: [ExerciseTemplate] = []
    ) {
        self.workouts = workouts
        self.routines = routines
        self.customExercises = customExercises
    }
}
