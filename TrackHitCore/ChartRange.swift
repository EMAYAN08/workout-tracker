import Foundation

public enum ChartRange: String, Codable, Sendable, CaseIterable, Equatable, Identifiable {
    case m1 = "1m"
    case m3 = "3m"
    case m6 = "6m"
    case y1 = "1y"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .m1: return "1M"
        case .m3: return "3M"
        case .m6: return "6M"
        case .y1: return "1Y"
        }
    }
}

public enum BarGranularity: String, Sendable, Equatable {
    case day
    case week
    case month
}

public enum ChartReduction: Sendable, Equatable {
    case last
    case max
    case sum
}

public struct ChartPoint: Sendable, Equatable {
    public let date: Date
    public let value: Double

    public init(date: Date, value: Double) {
        self.date = date
        self.value = value
    }
}

public struct ChartBucket: Sendable, Equatable, Identifiable {
    public var id: String { key }
    public let key: String
    public let dateLabel: String
    public let fullDate: String
    public let value: Double

    public init(key: String, dateLabel: String, fullDate: String, value: Double) {
        self.key = key
        self.dateLabel = dateLabel
        self.fullDate = fullDate
        self.value = value
    }
}

public enum ChartRangeUtils {
    public static var mondayCalendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday
        return cal
    }

    public static func rangeCutoff(
        _ range: ChartRange,
        now: Date = Date(),
        calendar: Calendar = mondayCalendar
    ) -> Date {
        switch range {
        case .m1:
            return calendar.date(byAdding: .day, value: -30, to: now) ?? now
        case .m3:
            return calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .m6:
            return calendar.date(byAdding: .month, value: -6, to: now) ?? now
        case .y1:
            return calendar.date(byAdding: .month, value: -12, to: now) ?? now
        }
    }

    public static func inChartRange(
        _ date: Date,
        range: ChartRange,
        now: Date = Date(),
        calendar: Calendar = mondayCalendar
    ) -> Bool {
        let cutoff = rangeCutoff(range, now: now, calendar: calendar)
        return date >= cutoff
    }

    public static func barGranularity(for range: ChartRange) -> BarGranularity {
        switch range {
        case .y1: return .month
        case .m3, .m6: return .week
        case .m1: return .day
        }
    }

    public static func seriesGranularity(for range: ChartRange) -> BarGranularity {
        switch range {
        case .y1: return .month
        case .m6: return .week
        case .m1, .m3: return .day
        }
    }

    private static func mondayStart(of date: Date, calendar: Calendar) -> Date {
        let midnight = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: midnight) // Sun=1 ... Sat=7
        let offset = (weekday + 5) % 7 // Mon=0 ... Sun=6
        return calendar.date(byAdding: .day, value: -offset, to: midnight) ?? midnight
    }

    private static let formatterLock = NSLock()
    private nonisolated(unsafe) static var cachedFormatters: [String: DateFormatter] = [:]

    private static func formatDate(_ date: Date, pattern: String, calendar: Calendar) -> String {
        let cacheKey = "\(pattern)|\(calendar.identifier)|\(calendar.timeZone.identifier)"
        formatterLock.lock()
        defer { formatterLock.unlock() }
        let formatter: DateFormatter
        if let existing = cachedFormatters[cacheKey] {
            formatter = existing
        } else {
            let f = DateFormatter()
            f.calendar = calendar
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = calendar.timeZone
            f.dateFormat = pattern
            cachedFormatters[cacheKey] = f
            formatter = f
        }
        return formatter.string(from: date)
    }

    private static func parseKeyDate(_ key: String, granularity: BarGranularity, calendar: Calendar) -> Date? {
        let source = granularity == .month ? "\(key)-01" : key
        let parts = source.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    public static func bucketKey(
        for date: Date,
        granularity: BarGranularity,
        calendar: Calendar = mondayCalendar
    ) -> String {
        switch granularity {
        case .month:
            return formatDate(date, pattern: "yyyy-MM", calendar: calendar)
        case .week:
            return formatDate(mondayStart(of: date, calendar: calendar), pattern: "yyyy-MM-dd", calendar: calendar)
        case .day:
            return formatDate(date, pattern: "yyyy-MM-dd", calendar: calendar)
        }
    }

    public static func bucketKey(
        for date: Date,
        range: ChartRange,
        calendar: Calendar = mondayCalendar
    ) -> String {
        bucketKey(for: date, granularity: seriesGranularity(for: range), calendar: calendar)
    }

    public static func bucketLabel(
        forKey key: String,
        granularity: BarGranularity,
        calendar: Calendar = mondayCalendar
    ) -> String {
        guard !key.isEmpty, let date = parseKeyDate(key, granularity: granularity, calendar: calendar) else {
            return ""
        }
        return formatDate(date, pattern: granularity == .month ? "MMM" : "MMM d", calendar: calendar)
    }

    public static func bucketLabel(
        forKey key: String,
        range: ChartRange,
        calendar: Calendar = mondayCalendar
    ) -> String {
        bucketLabel(forKey: key, granularity: seriesGranularity(for: range), calendar: calendar)
    }

    public static func fullBarDate(
        forKey key: String,
        granularity: BarGranularity,
        calendar: Calendar = mondayCalendar
    ) -> String {
        guard !key.isEmpty, let date = parseKeyDate(key, granularity: granularity, calendar: calendar) else {
            return ""
        }
        return formatDate(date, pattern: granularity == .month ? "MMM yyyy" : "MMM d, yyyy", calendar: calendar)
    }

    public static func seriesFromWorkouts(
        points: [ChartPoint],
        range: ChartRange,
        reduce: ChartReduction = .last,
        grain: BarGranularity? = nil,
        now: Date = Date(),
        calendar: Calendar = mondayCalendar
    ) -> [ChartBucket] {
        let g = grain ?? seriesGranularity(for: range)
        let cutoff = rangeCutoff(range, now: now, calendar: calendar)
        var map: [String: Double] = [:]

        for p in points {
            guard p.value.isFinite, p.date >= cutoff else { continue }
            let key = bucketKey(for: p.date, granularity: g, calendar: calendar)
            if let prev = map[key] {
                switch reduce {
                case .max:
                    map[key] = max(prev, p.value)
                case .sum:
                    map[key] = prev + p.value
                case .last:
                    map[key] = p.value
                }
            } else {
                map[key] = p.value
            }
        }

        return map.keys.sorted().map { key in
            let raw = map[key] ?? 0
            let rounded = floor(raw * 10.0 + 0.5) / 10.0
            return ChartBucket(
                key: key,
                dateLabel: bucketLabel(forKey: key, granularity: g, calendar: calendar),
                fullDate: fullBarDate(forKey: key, granularity: g, calendar: calendar),
                value: rounded
            )
        }
    }

    public static func enumerateBarKeys(
        for range: ChartRange,
        now: Date = Date(),
        calendar: Calendar = mondayCalendar
    ) -> [String] {
        let grain = barGranularity(for: range)
        let end = calendar.startOfDay(for: now)
        let rawStart = rangeCutoff(range, now: now, calendar: calendar)
        let start = rawStart > end ? end : rawStart

        var keys: [String] = []
        switch grain {
        case .month:
            let startComps = calendar.dateComponents([.year, .month], from: start)
            let endComps = calendar.dateComponents([.year, .month], from: end)
            guard var cursor = calendar.date(from: startComps),
                  let endMonth = calendar.date(from: endComps) else {
                return keys
            }
            while cursor <= endMonth {
                keys.append(formatDate(cursor, pattern: "yyyy-MM", calendar: calendar))
                guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
                cursor = next
            }
        case .week:
            var cursor = mondayStart(of: start, calendar: calendar)
            let endWeek = mondayStart(of: end, calendar: calendar)
            while cursor <= endWeek {
                keys.append(formatDate(cursor, pattern: "yyyy-MM-dd", calendar: calendar))
                guard let next = calendar.date(byAdding: .day, value: 7, to: cursor) else { break }
                cursor = next
            }
        case .day:
            var cursor = calendar.startOfDay(for: start)
            while cursor <= end {
                keys.append(formatDate(cursor, pattern: "yyyy-MM-dd", calendar: calendar))
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
            }
        }
        return keys
    }

    public static func filledBarSeries(
        points: [ChartPoint],
        range: ChartRange,
        reduce: ChartReduction = .sum,
        now: Date = Date(),
        calendar: Calendar = mondayCalendar
    ) -> [ChartBucket] {
        let grain = barGranularity(for: range)
        let sparse = seriesFromWorkouts(
            points: points,
            range: range,
            reduce: reduce,
            grain: grain,
            now: now,
            calendar: calendar
        )
        let byKey = Dictionary(uniqueKeysWithValues: sparse.map { ($0.key, $0) })
        return enumerateBarKeys(for: range, now: now, calendar: calendar).map { key in
            if let existing = byKey[key] { return existing }
            return ChartBucket(
                key: key,
                dateLabel: bucketLabel(forKey: key, granularity: grain, calendar: calendar),
                fullDate: fullBarDate(forKey: key, granularity: grain, calendar: calendar),
                value: 0
            )
        }
    }

    /// Average duration in seconds across logged non-rest sessions in range (excludes 0-duration rest days).
    public static func averageSessionDuration(
        workouts: [WorkoutSession],
        range: ChartRange,
        now: Date = Date(),
        calendar: Calendar = mondayCalendar
    ) -> (averageSeconds: Double, sessionCount: Int) {
        let cutoff = rangeCutoff(range, now: now, calendar: calendar)
        var totalSecs: Double = 0
        var count = 0

        for wk in workouts {
            guard wk.duration > 0, let date = wk.resolvedDate, date >= cutoff else {
                continue
            }
            totalSecs += Double(wk.duration)
            count += 1
        }
        guard count > 0 else { return (0, 0) }
        return (totalSecs / Double(count), count)
    }
}
