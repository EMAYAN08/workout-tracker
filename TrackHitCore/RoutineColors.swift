import Foundation

public struct DayRoutineEntry: Sendable, Equatable, Identifiable {
    public var id: String { key }
    public let key: String
    public let label: String
    public let color: String

    public init(key: String, label: String, color: String) {
        self.key = key
        self.label = label
        self.color = color
    }
}

public struct RoutineLegendEntry: Sendable, Equatable, Identifiable {
    public var id: String { key }
    public let key: String
    public let label: String
    public let color: String
    public let count: Int

    public init(key: String, label: String, color: String, count: Int) {
        self.key = key
        self.label = label
        self.color = color
        self.count = count
    }
}

public struct RoutineColorResolver: Sendable {
    private let assigned: [String: Int]
    private let used: Set<Int>
    private let restColor: String
    private let customColor: String

    public init(
        routines: [Routine] = [],
        restColor: String = RoutineColors.defaultRestColor,
        customColor: String = RoutineColors.customColor
    ) {
        var assignedMap: [String: Int] = [:]
        var usedSet = Set<Int>()
        for (i, r) in routines.enumerated() {
            let idx = i % RoutineColors.palette.count
            if !r.id.isEmpty, assignedMap["id:\(r.id)"] == nil {
                assignedMap["id:\(r.id)"] = idx
            }
            let normalized = RoutineColors.normalizeRoutineName(r.name)
            if !normalized.isEmpty, assignedMap["name:\(normalized)"] == nil {
                assignedMap["name:\(normalized)"] = idx
            }
            usedSet.insert(idx)
        }
        self.assigned = assignedMap
        self.used = usedSet
        self.restColor = restColor
        self.customColor = customColor
    }

    public func color(forKey key: String) -> String {
        if key == RoutineColors.restKey { return restColor }
        if key == RoutineColors.customKey || key.isEmpty { return customColor }
        if let idx = assigned[key] {
            return RoutineColors.palette[idx]
        }
        let paletteCount = RoutineColors.palette.count
        let start = Int(RoutineColors.hashString(key) % UInt32(paletteCount))
        var chosen = start
        for k in 0..<paletteCount {
            let cand = (start + k) % paletteCount
            if !used.contains(cand) {
                chosen = cand
                break
            }
        }
        return RoutineColors.palette[chosen]
    }

    public func color(for workout: WorkoutSession?) -> String {
        color(forKey: RoutineColors.routineKey(for: workout))
    }
}

public enum RoutineColors {
    public static let palette: [String] = [
        "#B85C5C", // muted crimson
        "#4E77A6", // editorial steel blue
        "#5A8F6B", // sage pine
        "#7D66A3", // dusty violet
        "#C47B46", // burnt amber
        "#3F868C", // slate teal
        "#A65E82", // muted plum rose
        "#94684B", // warm sienna
        "#768F4A", // athletic olive
        "#B29444", // antique gold
        "#44628A", // deep navy slate
        "#9C4E68", // muted berry
    ]

    public static let customKey = "custom"
    public static let restKey = "rest"
    public static let customColor = "#7B8088"
    public static let defaultRestColor = "#9A9A9A"

    public static func normalizeRoutineName(_ name: String?) -> String {
        guard let raw = name else { return "" }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return trimmed
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .lowercased()
    }

    /// Unsigned 32-bit djb2 hash matching JS `((h << 5) + h + str.charCodeAt(i)) >>> 0`.
    public static func hashString(_ str: String) -> UInt32 {
        var h: UInt32 = 5381
        for codeUnit in str.utf16 {
            h = (h &<< 5) &+ h &+ UInt32(codeUnit)
        }
        return h
    }

    public static func routineKey(for workout: WorkoutSession?) -> String {
        guard let workout = workout else { return customKey }
        if workout.exercises.isEmpty { return restKey }
        if let rid = workout.routineId, !rid.isEmpty { return "id:\(rid)" }
        let normalized = normalizeRoutineName(workout.routineName)
        if !normalized.isEmpty { return "name:\(normalized)" }
        return customKey
    }

    public static func label(for workout: WorkoutSession?) -> String {
        let key = routineKey(for: workout)
        let trimmedName = workout?.routineName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if key == restKey {
            return trimmedName.isEmpty ? "Rest day" : trimmedName
        }
        if key == customKey {
            return "Custom workout"
        }
        return trimmedName.isEmpty ? "Routine" : trimmedName
    }

    public static func dayRoutineEntries(
        for dayWorkouts: [WorkoutSession],
        resolver: RoutineColorResolver,
        max: Int = 3
    ) -> [DayRoutineEntry] {
        var out: [DayRoutineEntry] = []
        var seen = Set<String>()
        for wk in dayWorkouts {
            let key = routineKey(for: wk)
            if seen.contains(key) { continue }
            seen.insert(key)
            out.append(DayRoutineEntry(key: key, label: label(for: wk), color: resolver.color(forKey: key)))
            if out.count >= max { break }
        }
        return out
    }

    public static func legendEntries(
        for workouts: [WorkoutSession],
        resolver: RoutineColorResolver
    ) -> [RoutineLegendEntry] {
        struct Accumulator {
            let key: String
            var label: String
            let color: String
            var count: Int
            var lastTs: TimeInterval
        }

        var map: [String: Accumulator] = [:]
        for wk in workouts {
            let key = routineKey(for: wk)
            var entry = map[key] ?? Accumulator(
                key: key,
                label: label(for: wk),
                color: resolver.color(forKey: key),
                count: 0,
                lastTs: 0
            )
            entry.count += 1
            let ts = wk.resolvedDate?.timeIntervalSince1970 ?? 0
            if ts >= entry.lastTs {
                entry.lastTs = ts
                entry.label = label(for: wk)
            }
            map[key] = entry
        }

        func rank(_ key: String) -> Int {
            if key == restKey { return 2 }
            if key == customKey { return 1 }
            return 0
        }

        return map.values
            .sorted { a, b in
                let ra = rank(a.key)
                let rb = rank(b.key)
                if ra != rb { return ra < rb }
                if a.count != b.count { return a.count > b.count }
                return a.label.localizedCompare(b.label) == .orderedAscending
            }
            .map { RoutineLegendEntry(key: $0.key, label: $0.label, color: $0.color, count: $0.count) }
    }
}
