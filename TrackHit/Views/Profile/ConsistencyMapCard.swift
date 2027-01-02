import SFGiant
import SwiftUI
import TrackHitCore

struct ConsistencyMapCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(\.calendar) private var envCalendar
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var monthOffset = 0
    @State private var shareItem: ShareItem?
    @State private var shareError = false
    @State private var cachedSnapshot = MapSnapshot.empty

    private let weekdayLabels = ["M", "T", "W", "T", "F", "S", "S"]
    private let maxMonthsBack = 23

    private struct MapCacheKey: Equatable {
        let historyRevision: Int
        let monthOffset: Int
        let calendarIdentifier: Calendar.Identifier
        let timeZoneIdentifier: String
    }

    private struct MapSnapshot {
        let buckets: [String: DayBucket]
        let start: Date
        let end: Date
        let today: Date
        let yearLabel: String
        let monthColumns: [[Date]]
        let score: Int
        let activeDays: Int

        static let empty = MapSnapshot(
            buckets: [:],
            start: .now,
            end: .now,
            today: .now,
            yearLabel: "",
            monthColumns: [],
            score: 0,
            activeDays: 0
        )
    }

    private var mondayCalendar: Calendar {
        var cal = envCalendar
        cal.firstWeekday = 2 // Monday-first
        return cal
    }

    private var cacheKey: MapCacheKey {
        MapCacheKey(
            historyRevision: workoutStore.historyRevision,
            monthOffset: monthOffset,
            calendarIdentifier: envCalendar.identifier,
            timeZoneIdentifier: envCalendar.timeZone.identifier
        )
    }

    private func buildSnapshot(monthOffset offset: Int, calendar cal: Calendar) -> MapSnapshot {
        let map = WidgetSnapshotBuilder.bucketDays(from: workoutStore.shownHistory, calendar: cal)
        let today = cal.startOfDay(for: .now)
        let comps = cal.dateComponents([.year, .month], from: today)
        let currentMonthStart = cal.date(from: comps) ?? today
        let endMonthStart = cal.date(byAdding: .month, value: -offset, to: currentMonthStart) ?? currentMonthStart
        // 4-month sleek micro-grid window (~17-18 Monday-first weeks)
        let startMonthStart = cal.date(byAdding: .month, value: -3, to: endMonthStart) ?? endMonthStart

        let endMonthRange = cal.range(of: .day, in: .month, for: endMonthStart) ?? 1..<31
        let endMonthLast = cal.date(byAdding: .day, value: endMonthRange.count - 1, to: endMonthStart) ?? endMonthStart

        let startYear = cal.component(.year, from: startMonthStart)
        let endYear = cal.component(.year, from: endMonthStart)
        let rangeText: String
        if startYear == endYear {
            let startLabel = startMonthStart.formatted(.dateTime.month(.abbreviated))
            let endLabel = endMonthStart.formatted(.dateTime.month(.abbreviated).year())
            rangeText = "\(startLabel) – \(endLabel)"
        } else {
            let startLabel = startMonthStart.formatted(.dateTime.month(.abbreviated).year())
            let endLabel = endMonthStart.formatted(.dateTime.month(.abbreviated).year())
            rangeText = "\(startLabel) – \(endLabel)"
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

        let end = min(endMonthLast, today)
        var active = 0
        var valid = 0
        var d = startMonthStart
        while d <= end {
            let entry = map[WidgetSnapshotBuilder.dayKey(for: d, calendar: cal)]
            let isRest = (entry?.rest == true && entry?.work != true)
            let isWork = (entry?.work == true)
            if !isRest { valid += 1 }
            if isWork { active += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        let score = min(Int((Double(active) / Double(max(valid, 1)) * 100.0).rounded()), 100)

        return MapSnapshot(
            buckets: map,
            start: startMonthStart,
            end: end,
            today: today,
            yearLabel: rangeText,
            monthColumns: cols,
            score: score,
            activeDays: active
        )
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let snapshot = cachedSnapshot.monthColumns.isEmpty ? buildSnapshot(monthOffset: monthOffset, calendar: mondayCalendar) : cachedSnapshot

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Consistency",
                    infoText: "Each column is a Monday–Sunday week across the visible 4-month window. Rest days preserve your streak without penalizing your consistency score.",
                    palette: palette
                )

                TrackHitGlassGroup(spacing: 6) {
                    HStack(spacing: 4) {
                        Button {
                            shareMap()
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.textColor)
                                .frame(width: 34, height: 34)
                                .trackHitGlass(in: Circle(), interactive: true)
                                .frame(width: 44, height: 44)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dashboard.shareConsistency")
                        .accessibilityLabel("Share consistency map")

                        NavigationLink(value: ProfileDestination.calendar) {
                            HStack(spacing: 4) {
                                SFGiant(.calendar.weekly)
                                    .font(.caption.weight(.semibold))
                                    .accessibilityHidden(true)
                                Text("History")
                                    .font(TrackHitTypography.ui(size: 12, weight: .bold))
                            }
                            .foregroundStyle(palette.accentFgColor)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background(palette.accentColor, in: .capsule)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dashboard.historyButton")
                    }
                }
            }

            heatmapCardBody(snapshot: snapshot, palette: palette, isDark: isDark)
        }
        .task(id: cacheKey) {
            cachedSnapshot = buildSnapshot(monthOffset: monthOffset, calendar: mondayCalendar)
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
        }
        .alert("Couldn't Create Image", isPresented: $shareError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try sharing your consistency map again.")
        }
    }

    private func heatmapCardBody(
        snapshot: MapSnapshot,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let cal = mondayCalendar
        let weekCount = max(snapshot.monthColumns.count, 1)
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
                            AnimatedStatNumber(text: "\(snapshot.score)%", font: TrackHitTypography.kpi(size: 24), color: palette.textColor, monospaced: false)
                            Text("SCORE")
                                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                .kerning(0.7)
                                .foregroundStyle(palette.textSubtleColor)
                        }
                        HStack(alignment: .lastTextBaseline, spacing: 4) {
                            AnimatedStatNumber(text: "\(snapshot.activeDays)", font: TrackHitTypography.kpi(size: 24), color: palette.textColor, monospaced: false)
                            Text("DAYS")
                                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                .kerning(0.7)
                                .foregroundStyle(palette.textSubtleColor)
                        }
                    }
                    Text(snapshot.yearLabel)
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
                            .background(palette.surface2Color, in: .circle)
                            .frame(width: 44, height: 44)
                            .contentShape(.circle)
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
                            .background(palette.surface2Color, in: .circle)
                            .frame(width: 44, height: 44)
                            .contentShape(.circle)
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
                        ForEach(0..<snapshot.monthColumns.count, id: \.self) { ci in
                            Text(monthLabel(for: snapshot.monthColumns, index: ci, windowStart: snapshot.start, windowEnd: snapshot.end, calendar: cal))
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

                        ForEach(0..<snapshot.monthColumns.count, id: \.self) { ci in
                            let week = snapshot.monthColumns[ci]
                            VStack(spacing: gap) {
                                ForEach(week, id: \.self) { day in
                                    let key = WidgetSnapshotBuilder.dayKey(for: day, calendar: cal)
                                    let isFuture = day > snapshot.today
                                    let inWindow = day >= snapshot.start && day <= snapshot.end
                                    let bucket = snapshot.buckets[key]
                                    let isWork = !isFuture && bucket?.work == true
                                    let isRest = !isFuture && !isWork && bucket?.rest == true
                                    let cellColor: Color = {
                                        if isFuture { return palette.heatmapFutureColor }
                                        if isWork { return palette.heatmapWorkColor }
                                        if isRest { return palette.heatmapRestColor }
                                        return palette.heatmapEmptyColor
                                    }()
                                    let isToday = cal.isDate(day, inSameDayAs: snapshot.today)

                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .fill(cellColor.opacity(inWindow ? 1.0 : 0.32))
                                        .overlay {
                                            if differentiateWithoutColor && inWindow && !isFuture {
                                                if isWork {
                                                    Circle()
                                                        .fill(palette.accentFgColor.opacity(0.85))
                                                        .frame(width: max(3, cellSize * 0.3), height: max(3, cellSize * 0.3))
                                                } else if isRest {
                                                    Capsule()
                                                        .fill(palette.textColor.opacity(0.7))
                                                        .frame(width: max(4, cellSize * 0.5), height: 1.5)
                                                }
                                            }
                                        }
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                                .strokeBorder(
                                                    isToday
                                                        ? palette.textColor
                                                        : ((isFuture && isDark) ? palette.borderColor.opacity(0.45) : Color.clear),
                                                    lineWidth: isToday ? 1.25 : 0.5
                                                )
                                        }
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
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Consistency grid, \(snapshot.yearLabel), \(snapshot.activeDays) active days, \(snapshot.score) percent score")

            // Compact Legend
            HStack(spacing: 14) {
                legendDot(palette.heatmapWorkColor, label: "Workout", marker: .dot, palette: palette)
                legendDot(palette.heatmapRestColor, label: "Rest", marker: .bar, palette: palette)
                legendDot(palette.heatmapEmptyColor, label: "Missed", marker: .none, palette: palette)
                Spacer()
            }
        }
        .padding(14)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private enum LegendMarker {
        case dot, bar, none
    }

    /// Draw a month label only on the column containing the 1st of a month
    /// within the displayed 4-month window (suppresses leading partial and trailing future months).
    private func monthLabel(
        for cols: [[Date]],
        index: Int,
        windowStart: Date,
        windowEnd: Date,
        calendar cal: Calendar
    ) -> String {
        guard index < cols.count else { return "" }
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
        return firstOfMonth.formatted(.dateTime.month(.abbreviated))
    }

    private func legendDot(_ color: Color, label: String, marker: LegendMarker, palette: ResolvedPalette) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(color)
                .frame(width: 9, height: 9)
                .overlay {
                    if differentiateWithoutColor {
                        switch marker {
                        case .dot:
                            Circle()
                                .fill(palette.accentFgColor.opacity(0.85))
                                .frame(width: 3, height: 3)
                        case .bar:
                            Capsule()
                                .fill(palette.textColor.opacity(0.7))
                                .frame(width: 5, height: 1.5)
                        case .none:
                            EmptyView()
                        }
                    }
                }
                .accessibilityHidden(true)
            Text(label)
                .font(TrackHitTypography.ui(size: 11, weight: .medium))
                .foregroundStyle(palette.textMutedColor)
        }
    }

    private func shareMap() {
        HapticEngine.light()
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let snapshot = cachedSnapshot.monthColumns.isEmpty ? buildSnapshot(monthOffset: monthOffset, calendar: mondayCalendar) : cachedSnapshot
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
            heatmapCardBody(snapshot: snapshot, palette: palette, isDark: isDark)
        }
        .padding(20)
        .frame(width: 390)
        .background(palette.backgroundColor)

        if let url = ShareRenderer.renderPNG(view: exportView, scale: 3.0, fileName: "TrackHit-Consistency.png") {
            shareItem = ShareItem(items: [url])
        } else {
            shareError = true
        }
    }
}
