import Foundation

public struct ConsistencyColorsPayload: Codable, Sendable, Equatable {
    public var background: String
    public var border: String
    public var text: String
    public var textMuted: String
    public var textSubtle: String
    public var empty: String
    public var rest: String
    public var work: String
    public var future: String

    public init(
        background: String,
        border: String,
        text: String,
        textMuted: String,
        textSubtle: String,
        empty: String,
        rest: String,
        work: String,
        future: String
    ) {
        self.background = background
        self.border = border
        self.text = text
        self.textMuted = textMuted
        self.textSubtle = textSubtle
        self.empty = empty
        self.rest = rest
        self.work = work
        self.future = future
    }
}

public struct ConsistencySnapshotPayload: Codable, Sendable, Equatable {
    public var v: Int
    public var startDate: String
    public var endDate: String
    public var days: String
    public var hasData: Bool
    public var totalWorkouts: Int
    public var score: Int
    public var activeDays: Int
    public var streak: Int
    public var colors: ConsistencyColorsPayload

    public init(
        v: Int,
        startDate: String,
        endDate: String,
        days: String,
        hasData: Bool,
        totalWorkouts: Int,
        score: Int,
        activeDays: Int,
        streak: Int,
        colors: ConsistencyColorsPayload
    ) {
        self.v = v
        self.startDate = startDate
        self.endDate = endDate
        self.days = days
        self.hasData = hasData
        self.totalWorkouts = totalWorkouts
        self.score = score
        self.activeDays = activeDays
        self.streak = streak
        self.colors = colors
    }
}

public struct DayBucket: Sendable, Equatable {
    public var work: Bool
    public var rest: Bool

    public init(work: Bool = false, rest: Bool = false) {
        self.work = work
        self.rest = rest
    }
}

public enum WidgetSnapshotBuilder {
    public static let appGroupId = "group.com.trackhit.app"
    public static let storageKey = "trackhit.widget.consistency"
    public static let widgetKind = "TrackHitConsistency"
    public static let schemaVersion = 1
    public static let defaultWeeks = 27

    public static let dayEmpty: Character = "0"
    public static let dayWork: Character = "1"
    public static let dayRest: Character = "2"

    public static var localCalendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday
        return cal
    }

    public static func dayKey(for date: Date, calendar: Calendar = localCalendar) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    public static func mondayOf(_ date: Date, calendar: Calendar = localCalendar) -> Date {
        let midnight = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: midnight) // Sun=1 ... Sat=7
        let dow = (weekday + 5) % 7 // Mon=0 ... Sun=6
        return calendar.date(byAdding: .day, value: -dow, to: midnight) ?? midnight
    }

    public static func bucketDays(
        from workoutHistory: [WorkoutSession],
        calendar: Calendar = localCalendar
    ) -> [String: DayBucket] {
        var map: [String: DayBucket] = [:]
        for w in workoutHistory {
            guard let date = w.resolvedDate else { continue }
            let key = dayKey(for: date, calendar: calendar)
            var entry = map[key] ?? DayBucket()
            if w.exercises.isEmpty {
                entry.rest = true
            } else {
                entry.work = true
            }
            map[key] = entry
        }
        return map
    }

    /// Score/Days over previous + current month up to today, matching ConsistencyMap at offset 0.
    public static func computeStats(
        codeFor: (Date) -> Character,
        now: Date = Date(),
        calendar: Calendar = localCalendar
    ) -> (score: Int, activeDays: Int) {
        let today = calendar.startOfDay(for: now)
        let ym = calendar.dateComponents([.year, .month], from: today)
        guard let thisMonth = calendar.date(from: ym),
              var d = calendar.date(byAdding: .month, value: -1, to: thisMonth) else {
            return (0, 0)
        }
        var active = 0
        var valid = 0
        while d <= today {
            let c = codeFor(d)
            if c != dayRest { valid += 1 }
            if c == dayWork { active += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        let denom = max(valid, 1)
        let score = min(Int(floor((Double(active) / Double(denom)) * 100.0 + 0.5)), 100)
        return (score, active)
    }

    /// Consecutive workout days ending today (or yesterday if today not logged); rest days keep streak alive.
    public static func computeStreak(
        codeFor: (Date) -> Character,
        now: Date = Date(),
        calendar: Calendar = localCalendar
    ) -> Int {
        var d = calendar.startOfDay(for: now)
        if codeFor(d) != dayWork, let yesterday = calendar.date(byAdding: .day, value: -1, to: d) {
            d = yesterday
        }
        var n = 0
        for _ in 0..<400 {
            let c = codeFor(d)
            if c == dayWork {
                n += 1
            } else if c != dayRest {
                break
            }
            guard let prev = calendar.date(byAdding: .day, value: -1, to: d) else { break }
            d = prev
        }
        return n
    }

    public static func pickColors(from palette: ResolvedPalette) -> ConsistencyColorsPayload {
        ConsistencyColorsPayload(
            background: palette.surface,
            border: palette.border,
            text: palette.text,
            textMuted: palette.textMuted,
            textSubtle: palette.textSubtle,
            empty: palette.heatmapEmpty,
            rest: palette.heatmapRest,
            work: palette.heatmapWork,
            future: palette.heatmapFuture
        )
    }

    public static func buildWidgetSnapshot(
        workoutHistory: [WorkoutSession],
        palette: ResolvedPalette,
        now: Date = Date(),
        weeks: Int = defaultWeeks,
        calendar: Calendar = localCalendar
    ) -> ConsistencySnapshotPayload {
        let today = calendar.startOfDay(for: now)
        let monday = mondayOf(today, calendar: calendar)
        let start = calendar.date(byAdding: .day, value: -7 * (weeks - 1), to: monday) ?? today
        let buckets = bucketDays(from: workoutHistory, calendar: calendar)

        var days = ""
        var cursor = start
        while cursor <= today {
            if let entry = buckets[dayKey(for: cursor, calendar: calendar)] {
                days.append(entry.work ? dayWork : dayRest)
            } else {
                days.append(dayEmpty)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        let codeFor: (Date) -> Character = { date in
            guard let entry = buckets[dayKey(for: date, calendar: calendar)] else { return dayEmpty }
            return entry.work ? dayWork : dayRest
        }

        let stats = computeStats(codeFor: codeFor, now: today, calendar: calendar)
        let totalWorkouts = workoutHistory.filter { !$0.exercises.isEmpty }.count

        return ConsistencySnapshotPayload(
            v: schemaVersion,
            startDate: dayKey(for: start, calendar: calendar),
            endDate: dayKey(for: today, calendar: calendar),
            days: days,
            hasData: !buckets.isEmpty,
            totalWorkouts: totalWorkouts,
            score: stats.score,
            activeDays: stats.activeDays,
            streak: computeStreak(codeFor: codeFor, now: today, calendar: calendar),
            colors: pickColors(from: palette)
        )
    }

    public static func msUntilNextMidnight(from now: Date = Date(), calendar: Calendar = localCalendar) -> Double {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(86_400)
        return max(0, tomorrow.timeIntervalSince(now) * 1000.0)
    }
}
