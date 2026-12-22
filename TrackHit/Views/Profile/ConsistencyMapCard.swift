import SwiftUI
import TrackHitCore

struct ConsistencyMapCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var monthOffset = 0
    @State private var shareItem: ShareItem?

    private let weekdayLabels = ["M", "T", "W", "T", "F", "S", "S"]
    private let maxMonthsBack = 23

    private static let shortMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM"
        return f
    }()

    private static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM yyyy"
        return f
    }()

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 2 // Monday-first
        return cal
    }

    private var buckets: [String: DayBucket] {
        WidgetSnapshotBuilder.bucketDays(from: workoutStore.shownHistory, calendar: calendar)
    }

    private var windowDates: (start: Date, end: Date, yearLabel: String, monthColumns: [[Date]]) {
        let cal = calendar
        let today = cal.startOfDay(for: Date())
        let comps = cal.dateComponents([.year, .month], from: today)
        let currentMonthStart = cal.date(from: comps) ?? today
        let endMonthStart = cal.date(byAdding: .month, value: -monthOffset, to: currentMonthStart) ?? currentMonthStart
        // 4-month sleek micro-grid window (~17-18 Monday-first weeks)
        let startMonthStart = cal.date(byAdding: .month, value: -3, to: endMonthStart) ?? endMonthStart

        let endMonthRange = cal.range(of: .day, in: .month, for: endMonthStart) ?? 1..<31
        let endMonthLast = cal.date(byAdding: .day, value: endMonthRange.count - 1, to: endMonthStart) ?? endMonthStart

        let startYear = cal.component(.year, from: startMonthStart)
        let endYear = cal.component(.year, from: endMonthStart)
        let rangeText: String
        if startYear == endYear {
            rangeText = "\(Self.shortMonthFormatter.string(from: startMonthStart)) – \(Self.monthYearFormatter.string(from: endMonthStart))"
        } else {
            rangeText = "\(Self.monthYearFormatter.string(from: startMonthStart)) – \(Self.monthYearFormatter.string(from: endMonthStart))"
        }

        // Build Monday-first weekly columns covering startMonthStart through endMonthLast
        let firstMonday = WidgetSnapshotBuilder.mondayOf(startMonthStart, calendar: cal)
        var cols: [[Date]] = []
        var cursor = firstMonday
        while cursor <= endMonthLast {
            let week: [Date] = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: cursor) }
            cols.append(week)
            guard let next = cal.date(byAdding: .day, value: 7, to: cursor) else { break }
            cursor = next
        }
        return (startMonthStart, min(endMonthLast, today), rangeText, cols)
    }

    private func computeStats(
        buckets map: [String: DayBucket],
        window w: (start: Date, end: Date, yearLabel: String, monthColumns: [[Date]])
    ) -> (score: Int, activeDays: Int) {
        let cal = calendar
        var active = 0
        var valid = 0
        var d = w.start
        while d <= w.end {
            let entry = map[WidgetSnapshotBuilder.dayKey(for: d, calendar: cal)]
            let isRest = (entry?.rest == true && entry?.work != true)
            let isWork = (entry?.work == true)
            if !isRest { valid += 1 }
            if isWork { active += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        let score = min(Int((Double(active) / Double(max(valid, 1)) * 100.0).rounded()), 100)
        return (score, active)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let map = buckets
        let w = windowDates
        let s = computeStats(buckets: map, window: w)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Consistency",
                    infoText: "Each column is a Monday–Sunday week across the visible 4-month window. Rest days preserve your streak without penalizing your consistency score.",
                    palette: palette
                )

                Button {
                    shareMap()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(palette.surface2Color))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dashboard.shareConsistency")
                .accessibilityLabel("Share consistency map")

                NavigationLink(value: ProfileDestination.calendar) {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 12, weight: .semibold))
                        Text("History")
                            .font(TrackHitTypography.ui(size: 12, weight: .bold))
                    }
                    .foregroundStyle(palette.accentFgColor)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(Capsule().fill(palette.accentColor))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("dashboard.historyButton")
            }

            heatmapCardBody(map: map, w: w, s: s, palette: palette, isDark: isDark)
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
        }
    }

    private func heatmapCardBody(
        map: [String: DayBucket],
        w: (start: Date, end: Date, yearLabel: String, monthColumns: [[Date]]),
        s: (score: Int, activeDays: Int),
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let cal = calendar
        let today = cal.startOfDay(for: Date())
        let weekCount = max(w.monthColumns.count, 1)
        let gap: CGFloat = 3.5
        let labelW: CGFloat = 11
        let labelGap: CGFloat = 5
        let monthHeaderH: CGFloat = 12
        let monthSpacing: CGFloat = 4

        return VStack(alignment: .leading, spacing: 12) {
            // Controls & KPI strip
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 14) {
                        HStack(alignment: .lastTextBaseline, spacing: 4) {
                            AnimatedStatNumber(text: "\(s.score)%", font: TrackHitTypography.kpi(size: 24), color: palette.textColor, monospaced: false)
                            Text("SCORE")
                                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                .kerning(0.7)
                                .foregroundStyle(palette.textSubtleColor)
                        }
                        HStack(alignment: .lastTextBaseline, spacing: 4) {
                            AnimatedStatNumber(text: "\(s.activeDays)", font: TrackHitTypography.kpi(size: 24), color: palette.textColor, monospaced: false)
                            Text("DAYS")
                                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                .kerning(0.7)
                                .foregroundStyle(palette.textSubtleColor)
                        }
                    }
                    Text(w.yearLabel)
                        .font(TrackHitTypography.ui(size: 11.5, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }
                Spacer()

                HStack(spacing: 2) {
                    Button {
                        HapticEngine.selection()
                        monthOffset = min(maxMonthsBack, monthOffset + 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(monthOffset < maxMonthsBack ? palette.textColor : palette.textSubtleColor.opacity(0.4))
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(palette.surface2Color))
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(monthOffset >= maxMonthsBack)
                    .accessibilityLabel("Previous months")

                    Button {
                        HapticEngine.selection()
                        monthOffset = max(0, monthOffset - 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(monthOffset > 0 ? palette.textColor : palette.textSubtleColor.opacity(0.4))
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(palette.surface2Color))
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(monthOffset == 0)
                    .accessibilityLabel("Next months")
                }
            }

            // Compact 4-Month Micro-Grid (true square cells capped at 13.5pt, 3.5pt gap, 3.5pt radius)
            GeometryReader { geo in
                let availableW = max(120, geo.size.width - labelW - labelGap)
                let rawCell = (availableW - gap * CGFloat(max(weekCount - 1, 0))) / CGFloat(weekCount)
                let cellSize = min(13.5, max(9.5, floor(rawCell * 2.0) / 2.0))
                let gridW = labelW + labelGap + cellSize * CGFloat(weekCount) + gap * CGFloat(max(weekCount - 1, 0))

                VStack(alignment: .leading, spacing: monthSpacing) {
                    // Month header row
                    HStack(spacing: gap) {
                        Color.clear.frame(width: max(0, labelW + labelGap - gap), height: monthHeaderH)
                        ForEach(0..<w.monthColumns.count, id: \.self) { ci in
                            Text(monthLabel(for: w.monthColumns, index: ci, windowStart: w.start, windowEnd: w.end))
                                .font(TrackHitTypography.ui(size: 8.5, weight: .semibold))
                                .foregroundStyle(palette.textMutedColor)
                                .fixedSize()
                                .frame(width: cellSize, height: monthHeaderH, alignment: .leading)
                        }
                    }

                    // 7-Row Weekday + Micro-Square Grid
                    HStack(alignment: .top, spacing: gap) {
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { row in
                                Text(weekdayLabels[row])
                                    .font(TrackHitTypography.ui(size: 8, weight: .semibold))
                                    .foregroundStyle(palette.textSubtleColor)
                                    .frame(width: labelW, height: cellSize)
                            }
                        }
                        .padding(.trailing, max(0, labelGap - gap))

                        ForEach(0..<w.monthColumns.count, id: \.self) { ci in
                            let week = w.monthColumns[ci]
                            VStack(spacing: gap) {
                                ForEach(week, id: \.self) { day in
                                    let key = WidgetSnapshotBuilder.dayKey(for: day, calendar: cal)
                                    let isFuture = day > today
                                    let inWindow = day >= w.start && day <= w.end
                                    let bucket = map[key]
                                    let cellColor: Color = {
                                        if isFuture { return palette.heatmapFutureColor }
                                        if bucket?.work == true { return palette.heatmapWorkColor }
                                        if bucket?.rest == true { return palette.heatmapRestColor }
                                        return palette.heatmapEmptyColor
                                    }()
                                    let isToday = cal.isDate(day, inSameDayAs: today)

                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .fill(cellColor.opacity(inWindow ? 1.0 : 0.32))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                                .strokeBorder(
                                                    isToday
                                                        ? palette.textColor
                                                        : ((isFuture && isDark) ? palette.borderColor.opacity(0.45) : Color.clear),
                                                    lineWidth: isToday ? 1.25 : 0.5
                                                )
                                        )
                                        .frame(width: cellSize, height: cellSize)
                                }
                            }
                        }
                    }
                }
                .frame(width: gridW, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .frame(height: monthHeaderH + monthSpacing + 13.5 * 7 + gap * 6)

            // Compact Legend
            HStack(spacing: 14) {
                legendDot(palette.heatmapWorkColor, label: "Workout", palette: palette)
                legendDot(palette.heatmapRestColor, label: "Rest", palette: palette)
                legendDot(palette.heatmapEmptyColor, label: "Missed", palette: palette)
                Spacer()
            }
        }
        .padding(14)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    /// Draw a month label only on the column containing the 1st of a month
    /// within the displayed 4-month window (suppresses leading partial and trailing future months).
    private func monthLabel(for cols: [[Date]], index: Int, windowStart: Date, windowEnd: Date) -> String {
        guard index < cols.count else { return "" }
        let cal = calendar
        guard let firstOfMonth = cols[index].first(where: { cal.component(.day, from: $0) == 1 }) else {
            return ""
        }
        if firstOfMonth < windowStart { return "" }
        let fYM = cal.dateComponents([.year, .month], from: firstOfMonth)
        let eYM = cal.dateComponents([.year, .month], from: windowEnd)
        if let fy = fYM.year, let fm = fYM.month, let ey = eYM.year, let em = eYM.month {
            if fy > ey || (fy == ey && fm > em) {
                return ""
            }
        }
        return Self.shortMonthFormatter.string(from: firstOfMonth)
    }

    private func legendDot(_ color: Color, label: String, palette: ResolvedPalette) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(color)
                .frame(width: 9, height: 9)
            Text(label)
                .font(TrackHitTypography.ui(size: 11, weight: .medium))
                .foregroundStyle(palette.textMutedColor)
        }
    }

    private func shareMap() {
        HapticEngine.light()
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let map = buckets
        let w = windowDates
        let s = computeStats(buckets: map, window: w)
        let exportView = VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("TRACKHIT")
                    .font(TrackHitTypography.brand(size: 16))
                    .kerning(3)
                    .foregroundStyle(palette.textSubtleColor)
                Spacer()
                Text("CONSISTENCY")
                    .font(TrackHitTypography.ui(size: 10, weight: .bold))
                    .kerning(1)
                    .foregroundStyle(palette.textMutedColor)
            }
            heatmapCardBody(map: map, w: w, s: s, palette: palette, isDark: isDark)
        }
        .padding(20)
        .frame(width: 390)
        .background(palette.backgroundColor)

        if let url = ShareRenderer.renderPNG(view: exportView, scale: 3.0, fileName: "TrackHit-Consistency.png") {
            shareItem = ShareItem(items: [url])
        }
    }
}
