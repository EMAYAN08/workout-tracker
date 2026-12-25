import Foundation

public struct PreviousPerformance: Sendable, Equatable, Codable {
    public var allTimePR: Double
    public var allTime1RM: Double
    public var lastSessionHeaviest: Double
    public var allTimeBestReps: Double
    public var lastSessionBestReps: Double
    public var lastSessionTotalReps: Double
    public var allTimeBestSessionReps: Double

    /// `true` when no external weight (> 0) has ever been logged for this exercise.
    /// Automatically flips to `false` as soon as the user logs any weighted set.
    public var isBodyweightOnly: Bool {
        allTimePR <= 0
    }

    public init(
        allTimePR: Double,
        allTime1RM: Double,
        lastSessionHeaviest: Double,
        allTimeBestReps: Double = 0,
        lastSessionBestReps: Double = 0,
        lastSessionTotalReps: Double = 0,
        allTimeBestSessionReps: Double = 0
    ) {
        self.allTimePR = allTimePR
        self.allTime1RM = allTime1RM
        self.lastSessionHeaviest = lastSessionHeaviest
        self.allTimeBestReps = allTimeBestReps
        self.lastSessionBestReps = lastSessionBestReps
        self.lastSessionTotalReps = lastSessionTotalReps
        self.allTimeBestSessionReps = allTimeBestSessionReps
    }
}

public struct ExerciseHistorySnapshot: Sendable, Equatable {
    public var performance: PreviousPerformance
    public var previousSets: [WorkoutSet]

    public init(performance: PreviousPerformance, previousSets: [WorkoutSet]) {
        self.performance = performance
        self.previousSets = previousSets
    }
}

public struct PersonalRecordEvent: Sendable, Equatable, Identifiable {
    public var id: String {
        "\(name)|\(unit.rawValue)|\(weight)|\(reps)|\(e1rm)|\(repPr)"
    }

    public let name: String
    public let unit: WeightUnit
    public let weight: Double
    public let reps: Double
    public let e1rm: Double
    public let weightPr: Bool
    public let rmPr: Bool
    public let repPr: Bool
    public let previousWeight: Double
    public let previousE1rm: Double
    public let previousReps: Double

    public var isBodyweightRepPR: Bool {
        repPr && !weightPr && !rmPr
    }

    public init(
        name: String,
        unit: WeightUnit,
        weight: Double,
        reps: Double,
        e1rm: Double,
        weightPr: Bool,
        rmPr: Bool,
        previousWeight: Double,
        previousE1rm: Double,
        repPr: Bool = false,
        previousReps: Double = 0
    ) {
        self.name = name
        self.unit = unit
        self.weight = weight
        self.reps = reps
        self.e1rm = e1rm
        self.weightPr = weightPr
        self.rmPr = rmPr
        self.repPr = repPr
        self.previousWeight = previousWeight
        self.previousE1rm = previousE1rm
        self.previousReps = previousReps
    }
}

public struct StreakStats: Sendable, Equatable {
    public var current: Int
    public var best: Int

    public init(current: Int, best: Int) {
        self.current = current
        self.best = best
    }
}

public enum Calculations {
    public static let lbsToKgs: Double = 0.453592

    /// Matches JS `Math.round(x)` (half toward +infinity) for parity on unit rounding.
    private static func jsRound(_ x: Double) -> Double {
        floor(x + 0.5)
    }

    public static func convertWeight(_ weight: Double, from fromUnit: WeightUnit, to toUnit: WeightUnit) -> Double {
        let n = weight.isFinite ? weight : 0
        if fromUnit == toUnit {
            return toUnit == .kgs ? jsRound(n * 100.0) / 100.0 : jsRound(n * 10.0) / 10.0
        }
        if fromUnit == .lbs && toUnit == .kgs {
            return jsRound(n * lbsToKgs * 100.0) / 100.0
        }
        if fromUnit == .kgs && toUnit == .lbs {
            return jsRound((n / lbsToKgs) * 10.0) / 10.0
        }
        return n
    }

    /// Brzycki 1RM with Epley fallback at `reps >= 37` or non-positive denominator.
    public static func calculate1RM(weight: Double, reps: Double) -> Double {
        let w = weight.isFinite ? weight : 0
        let r = reps.isFinite ? reps : 0
        if w <= 0 || r <= 0 { return 0 }
        if r == 1 { return w }
        if r >= 37 { return jsRound(w * (1.0 + r / 30.0)) }
        let denom = 1.0278 - 0.0278 * r
        if denom <= 0 { return jsRound(w * (1.0 + r / 30.0)) }
        let result = jsRound(w / denom)
        if !result.isFinite || result < 0 { return jsRound(w * (1.0 + r / 30.0)) }
        return result
    }

    public static func getBest1RM(sets: [WorkoutSet]) -> Double {
        guard !sets.isEmpty else { return 0 }
        var best: Double = 0
        var found = false
        for s in sets {
            guard s.weight.isFinite, s.reps.isFinite, s.weight > 0, s.reps > 0 else { continue }
            let rm = calculate1RM(weight: s.weight, reps: s.reps)
            guard rm.isFinite, rm >= 0 else { continue }
            if !found || rm > best {
                best = rm
                found = true
            }
        }
        return found ? best : 0
    }

    public static func calculateVolume(sets: [WorkoutSet]) -> Double {
        sets.reduce(0) { total, s in
            let w = s.weight.isFinite ? s.weight : 0
            let r = s.reps.isFinite ? s.reps : 0
            return total + (w * r)
        }
    }

    public static func calculateVolume(activeSets: [ActiveSet], completedOnly: Bool = false) -> Double {
        activeSets.reduce(0) { total, s in
            if completedOnly && !s.isCompleted { return total }
            return total + (s.weightValue * s.repsValue)
        }
    }

    public static func calculateTotalReps(sets: [WorkoutSet]) -> Double {
        sets.reduce(0) { total, s in
            let r = (s.reps.isFinite && s.reps > 0) ? s.reps : 0
            return total + r
        }
    }

    /// Single O(N) pass over `history` (no sorting) to compute previous performance for `exerciseId`.
    public static func getPreviousPerformance(
        exerciseId: String,
        history: [WorkoutSession],
        currentUnit: WeightUnit = .lbs
    ) -> PreviousPerformance? {
        guard !history.isEmpty else { return nil }

        var newestDate: Date?
        var lastSessionHeaviest: Double?
        var lastSessionBestReps: Double = 0
        var lastSessionTotalReps: Double = 0
        var allTimePR: Double = 0
        var allTime1RM: Double = 0
        var allTimeBestReps: Double = 0
        var allTimeBestSessionReps: Double = 0

        for workout in history {
            guard let foundExercise = workout.exercises.first(where: { $0.id == exerciseId }),
                  !foundExercise.sets.isEmpty else {
                continue
            }

            let historyUnit = workout.unitSaved
            var sessionMax = -Double.infinity
            var session1RM = -Double.infinity
            var sessionMaxReps: Double = 0
            var sessionTotalReps: Double = 0

            for s in foundExercise.sets {
                let convertedW = convertWeight(s.weight, from: historyUnit, to: currentUnit)
                if convertedW > sessionMax { sessionMax = convertedW }
                let rm = calculate1RM(weight: convertedW, reps: s.reps)
                if rm > session1RM { session1RM = rm }
                let cleanReps = (s.reps.isFinite && s.reps > 0) ? s.reps : 0
                if cleanReps > sessionMaxReps { sessionMaxReps = cleanReps }
                sessionTotalReps += cleanReps
            }

            let workoutDate = workout.resolvedDate ?? .distantPast
            if newestDate == nil || workoutDate > newestDate! {
                newestDate = workoutDate
                lastSessionHeaviest = sessionMax
                lastSessionBestReps = sessionMaxReps
                lastSessionTotalReps = sessionTotalReps
            }
            if sessionMax > allTimePR { allTimePR = sessionMax }
            if session1RM > allTime1RM { allTime1RM = session1RM }
            if sessionMaxReps > allTimeBestReps { allTimeBestReps = sessionMaxReps }
            if sessionTotalReps > allTimeBestSessionReps { allTimeBestSessionReps = sessionTotalReps }
        }

        guard let heaviest = lastSessionHeaviest else { return nil }
        return PreviousPerformance(
            allTimePR: allTimePR,
            allTime1RM: allTime1RM,
            lastSessionHeaviest: heaviest,
            allTimeBestReps: allTimeBestReps,
            lastSessionBestReps: lastSessionBestReps,
            lastSessionTotalReps: lastSessionTotalReps,
            allTimeBestSessionReps: allTimeBestSessionReps
        )
    }

    /// Single O(N) pass over `history` (no sorting) returning the per-set list from the most recent
    /// logged session containing `exerciseId`, with weights converted into `currentUnit`.
    public static func getPreviousSets(
        exerciseId: String,
        history: [WorkoutSession],
        currentUnit: WeightUnit = .lbs
    ) -> [WorkoutSet] {
        guard !history.isEmpty else { return [] }

        var newestDate: Date?
        var newestExercise: WorkoutExercise?
        var newestUnit: WeightUnit = currentUnit

        for workout in history {
            guard let foundExercise = workout.exercises.first(where: { $0.id == exerciseId }),
                  !foundExercise.sets.isEmpty else {
                continue
            }
            let workoutDate = workout.resolvedDate ?? .distantPast
            if newestDate == nil || workoutDate > newestDate! {
                newestDate = workoutDate
                newestExercise = foundExercise
                newestUnit = workout.unitSaved
            }
        }

        guard let ex = newestExercise else { return [] }
        return ex.sets.map { s in
            WorkoutSet(
                type: s.type,
                reps: s.reps,
                weight: convertWeight(s.weight, from: newestUnit, to: currentUnit),
                completedAt: s.completedAt,
                restTimeTaken: s.restTimeTaken
            )
        }
    }

    /// Computes both `PreviousPerformance` and `previousSets` for EVERY exercise in `history`
    /// in a single O(N) pass (parsing each workout's date exactly once).
    public static func buildExerciseHistoryIndex(
        history: [WorkoutSession],
        currentUnit: WeightUnit = .lbs
    ) -> [String: ExerciseHistorySnapshot] {
        guard !history.isEmpty else { return [:] }

        struct Accumulator {
            var newestDate: Date
            var lastSessionHeaviest: Double
            var allTimePR: Double
            var allTime1RM: Double
            var allTimeBestReps: Double
            var lastSessionBestReps: Double
            var lastSessionTotalReps: Double
            var allTimeBestSessionReps: Double
            var previousSets: [WorkoutSet]
        }

        var map: [String: Accumulator] = [:]
        map.reserveCapacity(48)

        for workout in history {
            guard !workout.exercises.isEmpty else { continue }
            let workoutDate = workout.resolvedDate ?? .distantPast
            let historyUnit = workout.unitSaved

            for ex in workout.exercises where !ex.sets.isEmpty {
                var sessionMax = -Double.infinity
                var session1RM = -Double.infinity
                var sessionMaxReps: Double = 0
                var sessionTotalReps: Double = 0
                var convertedSets: [WorkoutSet] = []
                convertedSets.reserveCapacity(ex.sets.count)

                for s in ex.sets {
                    let convertedW = convertWeight(s.weight, from: historyUnit, to: currentUnit)
                    if convertedW > sessionMax { sessionMax = convertedW }
                    let rm = calculate1RM(weight: convertedW, reps: s.reps)
                    if rm > session1RM { session1RM = rm }
                    let cleanReps = (s.reps.isFinite && s.reps > 0) ? s.reps : 0
                    if cleanReps > sessionMaxReps { sessionMaxReps = cleanReps }
                    sessionTotalReps += cleanReps
                    convertedSets.append(
                        WorkoutSet(
                            type: s.type,
                            reps: s.reps,
                            weight: convertedW,
                            completedAt: s.completedAt,
                            restTimeTaken: s.restTimeTaken
                        )
                    )
                }

                if var existing = map[ex.id] {
                    if workoutDate > existing.newestDate {
                        existing.newestDate = workoutDate
                        existing.lastSessionHeaviest = sessionMax
                        existing.lastSessionBestReps = sessionMaxReps
                        existing.lastSessionTotalReps = sessionTotalReps
                        existing.previousSets = convertedSets
                    }
                    if sessionMax > existing.allTimePR { existing.allTimePR = sessionMax }
                    if session1RM > existing.allTime1RM { existing.allTime1RM = session1RM }
                    if sessionMaxReps > existing.allTimeBestReps { existing.allTimeBestReps = sessionMaxReps }
                    if sessionTotalReps > existing.allTimeBestSessionReps { existing.allTimeBestSessionReps = sessionTotalReps }
                    map[ex.id] = existing
                } else {
                    map[ex.id] = Accumulator(
                        newestDate: workoutDate,
                        lastSessionHeaviest: sessionMax,
                        allTimePR: max(0, sessionMax),
                        allTime1RM: max(0, session1RM),
                        allTimeBestReps: sessionMaxReps,
                        lastSessionBestReps: sessionMaxReps,
                        lastSessionTotalReps: sessionTotalReps,
                        allTimeBestSessionReps: sessionTotalReps,
                        previousSets: convertedSets
                    )
                }
            }
        }

        var result: [String: ExerciseHistorySnapshot] = [:]
        result.reserveCapacity(map.count)
        for (id, acc) in map {
            result[id] = ExerciseHistorySnapshot(
                performance: PreviousPerformance(
                    allTimePR: acc.allTimePR,
                    allTime1RM: acc.allTime1RM,
                    lastSessionHeaviest: acc.lastSessionHeaviest,
                    allTimeBestReps: acc.allTimeBestReps,
                    lastSessionBestReps: acc.lastSessionBestReps,
                    lastSessionTotalReps: acc.lastSessionTotalReps,
                    allTimeBestSessionReps: acc.allTimeBestSessionReps
                ),
                previousSets: acc.previousSets
            )
        }
        return result
    }

    /// Returns the most recent date a routine was logged, matching by routine ID or normalized name.
    public static func lastDoneDate(
        forRoutine routine: Routine,
        history: [WorkoutSession]
    ) -> Date? {
        let normalizedTarget = RoutineColors.normalizeRoutineName(routine.name)
        var latest: Date?
        for wk in history {
            guard let date = wk.resolvedDate else { continue }
            let idMatch = !routine.id.isEmpty && wk.routineId == routine.id
            let nameMatch = !normalizedTarget.isEmpty &&
                RoutineColors.normalizeRoutineName(wk.routineName) == normalizedTarget
            guard idMatch || nameMatch else { continue }
            if latest == nil || date > latest! {
                latest = date
            }
        }
        return latest
    }

    /// Formats a concise relative label such as "Today", "Yesterday", "3d ago", or "2w ago".
    public static func relativeDaysLabel(
        since date: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let start = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        if days <= 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        if days < 14 { return "\(days)d ago" }
        let weeks = days / 7
        if weeks < 8 { return "\(weeks)w ago" }
        let months = max(1, days / 30)
        return "\(months)mo ago"
    }

    public static func detectPersonalRecord(
        exercise: WorkoutExercise,
        set: WorkoutSet,
        setIndex: Int,
        currentExerciseIndex: Int? = nil,
        history: [WorkoutSession],
        currentExercises: [WorkoutExercise],
        unit: WeightUnit = .lbs
    ) -> PersonalRecordEvent? {
        let weight = set.weight.isFinite ? max(0, set.weight) : 0
        let reps = set.reps.isFinite ? set.reps : 0
        guard reps > 0 else { return nil }

        let prev = getPreviousPerformance(exerciseId: exercise.id, history: history, currentUnit: unit)
        var bestW = prev?.allTimePR ?? 0
        var bestRm = prev?.allTime1RM ?? 0
        var bestReps = prev?.allTimeBestReps ?? 0

        for (ei, ex) in currentExercises.enumerated() where ex.id == exercise.id {
            for (si, s) in ex.sets.enumerated() {
                if let targetEI = currentExerciseIndex {
                    if ei == targetEI && si == setIndex { continue }
                } else if ex == exercise && si == setIndex {
                    continue
                }
                guard let completedAt = s.completedAt, completedAt != 0 else { continue }
                let w = s.weight.isFinite ? max(0, s.weight) : 0
                let r = s.reps.isFinite ? s.reps : 0
                if w > bestW { bestW = w }
                let rm = calculate1RM(weight: w, reps: r)
                if rm > bestRm { bestRm = rm }
                if r > bestReps { bestReps = r }
            }
        }

        // Bodyweight set (no added weight): track by rep count!
        if weight <= 0 {
            guard reps > bestReps else { return nil }
            return PersonalRecordEvent(
                name: exercise.name.isEmpty ? "Exercise" : exercise.name,
                unit: unit,
                weight: 0,
                reps: reps,
                e1rm: 0,
                weightPr: false,
                rmPr: false,
                previousWeight: bestW,
                previousE1rm: bestRm,
                repPr: true,
                previousReps: bestReps
            )
        }

        // Weighted set: track weight & estimated 1RM (seamless transition from bodyweight once weight > 0)
        let e1rm = calculate1RM(weight: weight, reps: reps)
        let weightPr = weight > bestW
        let rmPr = e1rm > bestRm
        guard weightPr || rmPr else { return nil }

        return PersonalRecordEvent(
            name: exercise.name.isEmpty ? "Exercise" : exercise.name,
            unit: unit,
            weight: weight,
            reps: reps,
            e1rm: e1rm,
            weightPr: weightPr,
            rmPr: rmPr,
            previousWeight: bestW,
            previousE1rm: bestRm,
            repPr: false,
            previousReps: bestReps
        )
    }

    public static func detectPersonalRecord(
        exercise: ActiveExercise,
        set: ActiveSet,
        setIndex: Int,
        currentExerciseIndex: Int? = nil,
        history: [WorkoutSession],
        currentExercises: [ActiveExercise],
        unit: WeightUnit = .lbs
    ) -> PersonalRecordEvent? {
        let weight = max(0, set.weightValue)
        let reps = set.repsValue
        guard reps > 0 else { return nil }

        let prev = getPreviousPerformance(exerciseId: exercise.id, history: history, currentUnit: unit)
        var bestW = prev?.allTimePR ?? 0
        var bestRm = prev?.allTime1RM ?? 0
        var bestReps = prev?.allTimeBestReps ?? 0

        for (ei, ex) in currentExercises.enumerated() where ex.id == exercise.id {
            for (si, s) in ex.sets.enumerated() {
                if s.id == set.id { continue }
                if let targetEI = currentExerciseIndex, ei == targetEI && si == setIndex { continue }
                guard s.isCompleted else { continue }
                let w = max(0, s.weightValue)
                let r = s.repsValue
                if w > bestW { bestW = w }
                let rm = calculate1RM(weight: w, reps: r)
                if rm > bestRm { bestRm = rm }
                if r > bestReps { bestReps = r }
            }
        }

        // Bodyweight set (no added weight): track by rep count!
        if weight <= 0 {
            guard reps > bestReps else { return nil }
            return PersonalRecordEvent(
                name: exercise.name.isEmpty ? "Exercise" : exercise.name,
                unit: unit,
                weight: 0,
                reps: reps,
                e1rm: 0,
                weightPr: false,
                rmPr: false,
                previousWeight: bestW,
                previousE1rm: bestRm,
                repPr: true,
                previousReps: bestReps
            )
        }

        // Weighted set: track weight & estimated 1RM (seamless transition from bodyweight once weight > 0)
        let e1rm = calculate1RM(weight: weight, reps: reps)
        let weightPr = weight > bestW
        let rmPr = e1rm > bestRm
        guard weightPr || rmPr else { return nil }

        return PersonalRecordEvent(
            name: exercise.name.isEmpty ? "Exercise" : exercise.name,
            unit: unit,
            weight: weight,
            reps: reps,
            e1rm: e1rm,
            weightPr: weightPr,
            rmPr: rmPr,
            previousWeight: bestW,
            previousE1rm: bestRm,
            repPr: false,
            previousReps: bestReps
        )
    }

    /// DST-safe streak calculation matching `WorkoutContext.getStreaks`.
    public static func calculateStreaks(
        history: [WorkoutSession],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> StreakStats {
        guard !history.isEmpty else { return StreakStats(current: 0, best: 0) }

        var uniqueDays = Set<Date>()
        for workout in history {
            if let date = workout.resolvedDate {
                uniqueDays.insert(calendar.startOfDay(for: date))
            }
        }
        let dates = uniqueDays.sorted(by: >)
        guard !dates.isEmpty else { return StreakStats(current: 0, best: 0) }

        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today

        var currentStreak = 0
        if dates[0] == today || dates[0] == yesterday {
            currentStreak = 1
            for i in 1..<dates.count {
                let diff = calendar.dateComponents([.day], from: dates[i], to: dates[i - 1]).day
                if diff == 1 {
                    currentStreak += 1
                } else {
                    break
                }
            }
        }

        var bestStreak = 0
        var tempStreak = 0
        for i in 0..<dates.count {
            if i == 0 {
                tempStreak = 1
            } else {
                let diff = calendar.dateComponents([.day], from: dates[i], to: dates[i - 1]).day
                if diff == 1 {
                    tempStreak += 1
                } else {
                    if tempStreak > bestStreak { bestStreak = tempStreak }
                    tempStreak = 1
                }
            }
        }
        if tempStreak > bestStreak { bestStreak = tempStreak }

        return StreakStats(current: currentStreak, best: bestStreak)
    }

    public static func formatWeight(_ value: Double, unit: WeightUnit) -> String {
        let converted = value.isFinite ? value : 0
        let rounded = unit == .kgs ? jsRound(converted * 100.0) / 100.0 : jsRound(converted * 10.0) / 10.0
        if rounded.truncatingRemainder(dividingBy: 1) == 0,
           rounded >= Double(Int.min / 2),
           rounded <= Double(Int.max / 2) {
            return String(Int(rounded))
        }
        let formatted = unit == .kgs
            ? String(format: "%.2f", rounded)
            : String(format: "%.1f", rounded)
        var s = formatted
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) {
            s.removeLast()
        }
        return s
    }

    public static func formatReps(_ value: Double) -> String {
        let clean = (value.isFinite && value > 0) ? value : 0
        let rounded = jsRound(clean * 10.0) / 10.0
        if rounded.truncatingRemainder(dividingBy: 1) == 0,
           rounded >= Double(Int.min / 2),
           rounded <= Double(Int.max / 2) {
            return String(Int(rounded))
        }
        var s = String(format: "%.1f", rounded)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) {
            s.removeLast()
        }
        return s
    }

    public static func formatDuration(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        let secs = s % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// Schwartzian transform: parses each workout's date once before sorting newest-first.
    public static func sortWorkouts(_ workouts: [WorkoutSession]) -> [WorkoutSession] {
        let keyed = workouts.map { ($0, $0.resolvedDate ?? .distantPast) }
        return keyed
            .sorted { a, b in
                if a.1 != b.1 { return a.1 > b.1 }
                return a.0.timestamp > b.0.timestamp
            }
            .map(\.0)
    }
}
