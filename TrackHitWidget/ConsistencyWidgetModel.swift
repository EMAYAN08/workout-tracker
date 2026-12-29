import SwiftUI
import WidgetKit

// Home Screen Consistency widget model.
// Reads JSON written to UserDefaults(suiteName: "group.com.trackhit.app")
// under key "trackhit.widget.consistency" by `WidgetSyncService`.

private let consistencyAppGroupId = "group.com.trackhit.app"
private let consistencyDataKey = "trackhit.widget.consistency"
let trackHitConsistencyKind = "TrackHitConsistency"

// MARK: - Snapshot

struct ConsistencyColors: Codable {
    var background: String
    var border: String
    var text: String
    var textMuted: String
    var textSubtle: String
    var empty: String
    var rest: String
    var work: String
    var future: String

    static let fallback = ConsistencyColors(
        background: "#111111",
        border: "#2A2A2A",
        text: "#F4F4F2",
        textMuted: "#9A9A96",
        textSubtle: "#6A6A66",
        empty: "#1C1C1C",
        rest: "#3A3A3A",
        work: "#9AAA78",
        future: "#070707"
    )

    static let fallbackLight = ConsistencyColors(
        background: "#FFFFFF",
        border: "#D0D0D2",
        text: "#111111",
        textMuted: "#4B4B4D",
        textSubtle: "#68686B",
        empty: "#DFDFE1",
        rest: "#8EA4B5",
        work: "#2F5C7A",
        future: "#EFEFF0"
    )
}

struct ConsistencySnapshot: Codable {
    var v: Int
    var startDate: String
    var endDate: String
    var days: String
    var hasData: Bool
    var totalWorkouts: Int
    var score: Int
    var activeDays: Int
    var streak: Int
    var colors: ConsistencyColors
}

enum ConsistencyDay {
    case empty, work, rest, future
}

enum ConsistencyStore {
    static func load() -> ConsistencySnapshot? {
        guard let defaults = UserDefaults(suiteName: consistencyAppGroupId),
              let json = defaults.string(forKey: consistencyDataKey),
              let snap = try? JSONDecoder().decode(ConsistencySnapshot.self, from: Data(json.utf8)) else {
            return nil
        }
        return snap
    }

    static var calendar: Calendar {
        var cal = Calendar.autoupdatingCurrent
        cal.firstWeekday = 2 // Monday-first
        return cal
    }

    static func parseDay(_ s: String, calendar: Calendar = ConsistencyStore.calendar) -> Date? {
        let parts = s.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

struct ConsistencyModel {
    let snapshot: ConsistencySnapshot?
    let today: Date
    let calendar: Calendar
    let colors: ConsistencyColors
    let workColor: Color
    let restColor: Color
    let emptyColor: Color
    let futureColor: Color
    let textColor: Color
    let textMutedColor: Color
    let textSubtleColor: Color
    let borderColor: Color
    let backgroundColor: Color

    private let start: Date?
    private let codes: [Character]

    init(
        snapshot: ConsistencySnapshot?,
        now: Date,
        isLightFallback: Bool = false,
        calendar: Calendar = ConsistencyStore.calendar
    ) {
        var mondayCal = calendar
        mondayCal.firstWeekday = 2
        self.calendar = mondayCal
        self.snapshot = snapshot
        self.today = mondayCal.startOfDay(for: now)
        self.start = snapshot.flatMap { ConsistencyStore.parseDay($0.startDate, calendar: mondayCal) }
        self.codes = Array(snapshot?.days ?? "")

        let resolvedColors = snapshot?.colors ?? (isLightFallback ? .fallbackLight : .fallback)
        self.colors = resolvedColors
        self.workColor = Color(trackHitWidgetHex: resolvedColors.work)
        self.restColor = Color(trackHitWidgetHex: resolvedColors.rest)
        self.emptyColor = Color(trackHitWidgetHex: resolvedColors.empty)
        self.futureColor = Color(trackHitWidgetHex: resolvedColors.future)
        self.textColor = Color(trackHitWidgetHex: resolvedColors.text)
        self.textMutedColor = Color(trackHitWidgetHex: resolvedColors.textMuted)
        self.textSubtleColor = Color(trackHitWidgetHex: resolvedColors.textSubtle)
        self.borderColor = Color(trackHitWidgetHex: resolvedColors.border)
        self.backgroundColor = Color(trackHitWidgetHex: resolvedColors.background)
    }

    var hasData: Bool { snapshot?.hasData ?? false }

    func day(_ date: Date) -> ConsistencyDay {
        let d = calendar.startOfDay(for: date)
        if d > today { return .future }
        guard let start,
              let idx = calendar.dateComponents([.day], from: start, to: d).day,
              idx >= 0,
              idx < codes.count else {
            return .empty
        }
        switch codes[idx] {
        case "1": return .work
        case "2": return .rest
        default: return .empty
        }
    }

    func weeks(_ count: Int, endingWeeksAgo: Int = 0) -> [[Date]] {
        let weekday = calendar.component(.weekday, from: today) // Sun=1 ... Sat=7
        let offset = (weekday + 5) % 7 // Mon=0 ... Sun=6
        guard let monday = calendar.date(byAdding: .day, value: -offset - 7 * endingWeeksAgo, to: today) else {
            return []
        }
        return (0..<count).map { w in
            let first = calendar.date(byAdding: .day, value: -7 * (count - 1 - w), to: monday) ?? monday
            return (0..<7).map { calendar.date(byAdding: .day, value: $0, to: first) ?? first }
        }
    }

    var stats: (score: Int, days: Int) {
        let comps = calendar.dateComponents([.year, .month], from: today)
        guard let thisMonth = calendar.date(from: comps),
              var d = calendar.date(byAdding: .month, value: -1, to: thisMonth) else {
            return (0, 0)
        }
        var active = 0
        var valid = 0
        while d <= today {
            let s = day(d)
            if s != .rest { valid += 1 }
            if s == .work { active += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        let score = min(Int((Double(active) / Double(max(valid, 1)) * 100).rounded()), 100)
        return (score, active)
    }

    var streak: Int {
        var d = today
        if day(d) != .work, let y = calendar.date(byAdding: .day, value: -1, to: d) {
            d = y
        }
        var n = 0
        for _ in 0..<400 {
            let s = day(d)
            if s == .work { n += 1 }
            else if s != .rest { break }
            guard let prev = calendar.date(byAdding: .day, value: -1, to: d) else { break }
            d = prev
        }
        return n
    }

    func color(_ s: ConsistencyDay) -> Color {
        switch s {
        case .work: return workColor
        case .rest: return restColor
        case .future: return futureColor
        case .empty: return emptyColor
        }
    }
}

extension Color {
    init(trackHitWidgetHex hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(
            .sRGB,
            red: Double((v >> 16) & 0xFF) / 255,
            green: Double((v >> 8) & 0xFF) / 255,
            blue: Double(v & 0xFF) / 255,
            opacity: 1
        )
    }
}
