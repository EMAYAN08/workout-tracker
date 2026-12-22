import SwiftUI
import WidgetKit

// Home Screen Consistency widget.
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
        border: "#D4D2CD",
        text: "#141414",
        textMuted: "#5C5C5C",
        textSubtle: "#8A8A8A",
        empty: "#E2E0DB",
        rest: "#C4C2BC",
        work: "#6E7C4E",
        future: "#ECEBE7"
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
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday-first
        return cal
    }

    static func parseDay(_ s: String) -> Date? {
        let parts = s.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

struct ConsistencyModel {
    let snapshot: ConsistencySnapshot?
    let today: Date
    private let start: Date?
    private let codes: [Character]
    private let isLightFallback: Bool
    private let cal = ConsistencyStore.calendar

    init(snapshot: ConsistencySnapshot?, now: Date, isLightFallback: Bool = false) {
        self.snapshot = snapshot
        self.today = ConsistencyStore.calendar.startOfDay(for: now)
        self.start = snapshot.flatMap { ConsistencyStore.parseDay($0.startDate) }
        self.codes = Array(snapshot?.days ?? "")
        self.isLightFallback = isLightFallback
    }

    var colors: ConsistencyColors {
        snapshot?.colors ?? (isLightFallback ? .fallbackLight : .fallback)
    }
    var hasData: Bool { snapshot?.hasData ?? false }

    func day(_ date: Date) -> ConsistencyDay {
        let d = cal.startOfDay(for: date)
        if d > today { return .future }
        guard let start = start,
              let idx = cal.dateComponents([.day], from: start, to: d).day,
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
        let weekday = cal.component(.weekday, from: today) // Sun=1 ... Sat=7
        let offset = (weekday + 5) % 7 // Mon=0 ... Sun=6
        guard let monday = cal.date(byAdding: .day, value: -offset - 7 * endingWeeksAgo, to: today) else {
            return []
        }
        return (0..<count).map { w in
            let first = cal.date(byAdding: .day, value: -7 * (count - 1 - w), to: monday) ?? monday
            return (0..<7).map { cal.date(byAdding: .day, value: $0, to: first) ?? first }
        }
    }

    var stats: (score: Int, days: Int) {
        let comps = cal.dateComponents([.year, .month], from: today)
        guard let thisMonth = cal.date(from: comps),
              var d = cal.date(byAdding: .month, value: -1, to: thisMonth) else {
            return (0, 0)
        }
        var active = 0
        var valid = 0
        while d <= today {
            let s = day(d)
            if s != .rest { valid += 1 }
            if s == .work { active += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        let score = min(Int((Double(active) / Double(max(valid, 1)) * 100).rounded()), 100)
        return (score, active)
    }

    var streak: Int {
        var d = today
        if day(d) != .work, let y = cal.date(byAdding: .day, value: -1, to: d) {
            d = y
        }
        var n = 0
        for _ in 0..<400 {
            let s = day(d)
            if s == .work { n += 1 }
            else if s != .rest { break }
            guard let prev = cal.date(byAdding: .day, value: -1, to: d) else { break }
            d = prev
        }
        return n
    }

    func color(_ s: ConsistencyDay) -> Color {
        switch s {
        case .work: return Color(trackHitWidgetHex: colors.work)
        case .rest: return Color(trackHitWidgetHex: colors.rest)
        case .future: return Color(trackHitWidgetHex: colors.future)
        case .empty: return Color(trackHitWidgetHex: colors.empty)
        }
    }
}

private extension Color {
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

// MARK: - Timeline

struct ConsistencyEntry: TimelineEntry {
    let date: Date
    let snapshot: ConsistencySnapshot?
}

struct ConsistencyProvider: TimelineProvider {
    func placeholder(in context: Context) -> ConsistencyEntry {
        ConsistencyEntry(date: Date(), snapshot: Self.sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (ConsistencyEntry) -> Void) {
        let snap = ConsistencyStore.load()
        let resolved = (context.isPreview && !(snap?.hasData ?? false)) ? Self.sample() : snap
        completion(ConsistencyEntry(date: Date(), snapshot: resolved))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ConsistencyEntry>) -> Void) {
        let now = Date()
        let cal = ConsistencyStore.calendar
        let snap = ConsistencyStore.load()
        let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        let entries = [
            ConsistencyEntry(date: now, snapshot: snap),
            ConsistencyEntry(date: midnight, snapshot: snap),
        ]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }

    private static let formatterLock = NSLock()
    private nonisolated(unsafe) static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = ConsistencyStore.calendar
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func sample() -> ConsistencySnapshot {
        let cal = ConsistencyStore.calendar
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -188, to: today) ?? today
        let pattern: [Character] = ["1", "0", "1", "1", "2", "1", "0"]
        let days = String((0...188).map { pattern[$0 % pattern.count] })
        formatterLock.lock()
        let startStr = dayFormatter.string(from: start)
        let todayStr = dayFormatter.string(from: today)
        formatterLock.unlock()
        return ConsistencySnapshot(
            v: 1,
            startDate: startStr,
            endDate: todayStr,
            days: days,
            hasData: true,
            totalWorkouts: 100,
            score: 0,
            activeDays: 0,
            streak: 0,
            colors: .fallback
        )
    }
}

// MARK: - Views

private struct ConsistencyGrid: View {
    let model: ConsistencyModel
    let weeks: Int
    var showWeekdays: Bool = false
    var showMonths: Bool = false
    var endingWeeksAgo: Int = 0

    private let weekdayLabels = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        GeometryReader { geo in
            let cols = model.weeks(weeks, endingWeeksAgo: endingWeeksAgo)
            let labelW: CGFloat = showWeekdays ? 12 : 0
            let monthH: CGFloat = showMonths ? 14 : 0
            let gap: CGFloat = weeks > 20 ? 3 : 4
            let byW = (geo.size.width - labelW - (showWeekdays ? 4 : 0) - gap * CGFloat(max(weeks - 1, 0))) / CGFloat(max(weeks, 1))
            let byH = (geo.size.height - monthH - gap * 6) / 7
            let cell = max(4, floor(min(byW, byH)))
            let radius = max(2, (cell * 0.28).rounded())
            let gridW = cell * CGFloat(weeks) + gap * CGFloat(max(weeks - 1, 0)) + labelW + (showWeekdays ? 4 : 0)

            VStack(alignment: .leading, spacing: 0) {
                if showMonths {
                    HStack(spacing: gap) {
                        if showWeekdays {
                            Color.clear.frame(width: max(0, labelW + 4 - gap), height: monthH)
                        }
                        ForEach(0..<cols.count, id: \.self) { i in
                            Text(monthLabel(cols, i))
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(trackHitWidgetHex: model.colors.textMuted))
                                .fixedSize()
                                .frame(width: cell, height: monthH, alignment: .leading)
                        }
                    }
                }
                HStack(alignment: .top, spacing: gap) {
                    if showWeekdays {
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { r in
                                Text(weekdayLabels[r])
                                    .font(.system(size: 8, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color(trackHitWidgetHex: model.colors.textSubtle))
                                    .frame(width: labelW, height: cell)
                            }
                        }
                        .padding(.trailing, max(0, 4 - gap))
                    }
                    ForEach(0..<cols.count, id: \.self) { c in
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { r in
                                let state = model.day(cols[c][r])
                                let isToday = ConsistencyStore.calendar.isDate(cols[c][r], inSameDayAs: model.today)
                                RoundedRectangle(cornerRadius: radius, style: .continuous)
                                    .fill(model.color(state))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                                            .strokeBorder(Color(trackHitWidgetHex: model.colors.text).opacity(isToday ? 0.65 : 0), lineWidth: 1)
                                    )
                                    .modifier(AccentableWhenWork(isWork: state == .work))
                                    .frame(width: cell, height: cell)
                            }
                        }
                    }
                }
            }
            .frame(width: gridW)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private static let monthFormatterLock = NSLock()
    private nonisolated(unsafe) static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM"
        return f
    }()

    private func monthLabel(_ cols: [[Date]], _ i: Int) -> String {
        let cal = ConsistencyStore.calendar
        let m = cal.component(.month, from: cols[i][0])
        if i > 0 && cal.component(.month, from: cols[i - 1][0]) == m { return "" }
        if i == 0 && cal.component(.day, from: cols[i][0]) > 7 { return "" }
        Self.monthFormatterLock.lock()
        defer { Self.monthFormatterLock.unlock() }
        return Self.monthFormatter.string(from: cols[i][0])
    }
}

private struct AccentableWhenWork: ViewModifier {
    let isWork: Bool
    func body(content: Content) -> some View {
        if isWork {
            content.widgetAccentable()
        } else {
            content
        }
    }
}

private struct ConsistencyStat: View {
    let value: String
    let label: String
    let colors: ConsistencyColors
    var big: Bool = false
    var accented: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.system(size: big ? 22 : 17, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color(trackHitWidgetHex: colors.text))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .modifier(AccentableWhenWork(isWork: accented))
            Text(label.uppercased())
                .font(.system(size: 8, weight: .semibold))
                .kerning(0.7)
                .foregroundStyle(Color(trackHitWidgetHex: colors.textSubtle))
        }
    }
}

private struct ConsistencyTitle: View {
    let colors: ConsistencyColors

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color(trackHitWidgetHex: colors.work))
                .widgetAccentable()
            Text("CONSISTENCY")
                .font(.system(size: 10, weight: .semibold))
                .kerning(0.9)
                .foregroundStyle(Color(trackHitWidgetHex: colors.textSubtle))
        }
    }
}

private struct ConsistencyEmptyView: View {
    let colors: ConsistencyColors
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ConsistencyTitle(colors: colors)
            Spacer(minLength: 0)
            Text("No workouts yet")
                .font(.system(size: compact ? 14 : 16, weight: .semibold))
                .foregroundStyle(Color(trackHitWidgetHex: colors.text))
            Text("Log a workout in TrackHit to start your map.")
                .font(.system(size: 11))
                .foregroundStyle(Color(trackHitWidgetHex: colors.textMuted))
                .lineLimit(3)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct ConsistencyLegend: View {
    let model: ConsistencyModel

    var body: some View {
        HStack(spacing: 12) {
            legendItem(.work, "Workout", accented: true)
            legendItem(.rest, "Rest", accented: false)
            legendItem(.empty, "Missed", accented: false)
            Spacer(minLength: 0)
        }
    }

    private func legendItem(_ d: ConsistencyDay, _ label: String, accented: Bool) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(model.color(d))
                .modifier(AccentableWhenWork(isWork: accented))
                .frame(width: 9, height: 9)
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Color(trackHitWidgetHex: model.colors.textMuted))
        }
    }
}

struct ConsistencyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme
    let entry: ConsistencyEntry

    var body: some View {
        let model = ConsistencyModel(
            snapshot: entry.snapshot,
            now: entry.date,
            isLightFallback: colorScheme == .light
        )
        let colors = model.colors
        content(model)
            .widgetURL(URL(string: "trackit://"))
            .containerBackground(for: .widget) {
                if renderingMode == .fullColor {
                    ZStack {
                        Color(trackHitWidgetHex: colors.background)
                        RadialGradient(
                            colors: [
                                Color(trackHitWidgetHex: colors.work).opacity(colorScheme == .light ? 0.12 : 0.16),
                                Color.clear,
                            ],
                            center: .topLeading,
                            startRadius: 8,
                            endRadius: 210
                        )
                    }
                } else {
                    Color.clear
                }
            }
    }

    @ViewBuilder
    private func content(_ model: ConsistencyModel) -> some View {
        let colors = model.colors
        if !model.hasData {
            ConsistencyEmptyView(colors: colors, compact: family == .systemSmall)
        } else {
            let s = model.stats
            switch family {
            case .systemMedium:
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        ConsistencyTitle(colors: colors)
                        ConsistencyStat(value: "\(s.score)%", label: "Score", colors: colors, big: true, accented: true)
                        ConsistencyStat(value: "\(s.days)", label: "Days", colors: colors)
                        Text("LAST 2 MO")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .kerning(0.7)
                            .foregroundStyle(Color(trackHitWidgetHex: colors.textSubtle))
                    }
                    .frame(width: 86, alignment: .leading)
                    ConsistencyGrid(model: model, weeks: 17, showMonths: true)
                }
            case .systemLarge:
                VStack(alignment: .leading, spacing: 10) {
                    ConsistencyTitle(colors: colors)
                    HStack(spacing: 18) {
                        ConsistencyStat(value: "\(s.score)%", label: "Score", colors: colors, big: true, accented: true)
                        Rectangle().fill(Color(trackHitWidgetHex: colors.border)).frame(width: 1, height: 28)
                        ConsistencyStat(value: "\(s.days)", label: "Days", colors: colors, big: true)
                        Rectangle().fill(Color(trackHitWidgetHex: colors.border)).frame(width: 1, height: 28)
                        ConsistencyStat(value: "\(model.streak)", label: "Day streak", colors: colors, big: true)
                    }
                    Rectangle().fill(Color(trackHitWidgetHex: colors.border)).frame(height: 1)
                    ConsistencyGrid(model: model, weeks: 13, showWeekdays: true, showMonths: true, endingWeeksAgo: 13)
                    ConsistencyGrid(model: model, weeks: 13, showWeekdays: true, showMonths: true)
                    ConsistencyLegend(model: model)
                }
            default:
                VStack(alignment: .leading, spacing: 8) {
                    ConsistencyTitle(colors: colors)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(s.score)%")
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color(trackHitWidgetHex: colors.text))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .widgetAccentable()
                        Text("\(s.days) days")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(trackHitWidgetHex: colors.textSubtle))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    ConsistencyGrid(model: model, weeks: 8)
                }
            }
        }
    }
}

struct TrackHitConsistencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: trackHitConsistencyKind, provider: ConsistencyProvider()) { entry in
            ConsistencyWidgetView(entry: entry)
        }
        .configurationDisplayName("Consistency")
        .description("Your TrackHit workout consistency map.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
