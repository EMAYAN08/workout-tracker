import Charts
import SwiftUI
import TrackHitCore

struct WorkoutDurationChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(\.calendar) private var envCalendar

    @State private var displayUnit: DurationUnit = .mins
    @State private var range: ChartRange = .m1
    @State private var selectedBucketKey: String?
    @State private var cachedSeries: [ChartBucket] = []
    @State private var cachedKeysToShow: [String] = []
    @State private var cachedAvgText: String = "0"
    @State private var cachedAvgSessions: Int = 0

    private enum DurationUnit: String, CaseIterable, Identifiable {
        case mins
        case hrs
        var id: String { rawValue }
        var label: String {
            self == .mins ? "Minutes" : "Hours"
        }
    }

    private struct DurationCacheKey: Equatable {
        let historyRevision: Int
        let range: ChartRange
        let displayUnit: DurationUnit
        let calendarIdentifier: Calendar.Identifier
        let timeZoneIdentifier: String
    }

    private var mondayCalendar: Calendar {
        var cal = envCalendar
        cal.firstWeekday = 2
        return cal
    }

    private var durationCacheKey: DurationCacheKey {
        DurationCacheKey(
            historyRevision: workoutStore.historyRevision,
            range: range,
            displayUnit: displayUnit,
            calendarIdentifier: envCalendar.identifier,
            timeZoneIdentifier: envCalendar.timeZone.identifier
        )
    }

    private func formatDurationValue(_ value: Double) -> String {
        if displayUnit == .mins {
            return "\(Int(value.rounded())) min"
        }
        return "\(value.formatted(.number.precision(.fractionLength(1)))) hr"
    }

    private func refreshCache() {
        let cal = mondayCalendar
        let points: [ChartPoint] = workoutStore.shownHistory.compactMap { wk in
            guard wk.duration > 0, let date = wk.resolvedDate else { return nil }
            let val = displayUnit == .mins ? Double(wk.duration) / 60.0 : Double(wk.duration) / 3600.0
            return ChartPoint(date: date, value: val)
        }
        let data = ChartRangeUtils.filledBarSeries(points: points, range: range, reduce: .sum, calendar: cal)
        let avg = ChartRangeUtils.averageSessionDuration(workouts: workoutStore.shownHistory, range: range, calendar: cal)

        cachedSeries = data
        cachedKeysToShow = chartThinnedKeys(data)
        if avg.sessionCount > 0 {
            cachedAvgText = displayUnit == .mins
                ? "\(Int((avg.averageSeconds / 60.0).rounded())) min"
                : "\((avg.averageSeconds / 3600.0).formatted(.number.precision(.fractionLength(1)))) hr"
        } else {
            cachedAvgText = "0"
        }
        cachedAvgSessions = avg.sessionCount
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let data = cachedSeries
        let keysToShow = cachedKeysToShow
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            let unitMenu = Menu {
                ForEach(DurationUnit.allCases) { u in
                    Button {
                        guard displayUnit != u else { return }
                        HapticEngine.selection()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            displayUnit = u
                            selectedBucketKey = nil
                        }
                    } label: {
                        if displayUnit == u {
                            Label(u.label, systemImage: "checkmark")
                        } else {
                            Text(u.label)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(displayUnit.label)
                        .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.textMutedColor)
                        .accessibilityHidden(true)
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .trackHitGlass(in: Capsule(), interactive: true)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityLabel("Duration unit")
            .accessibilityValue(displayUnit.label)
            .accessibilityIdentifier("duration.unitMenu")

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) {
                    SectionInfoHeader(
                        title: "Workout Duration",
                        infoText: "Total training time per day, week, or month. Rest days with zero duration never lower your session average.",
                        palette: palette
                    )
                    unitMenu
                }
                VStack(alignment: .leading, spacing: 6) {
                    SectionInfoHeader(
                        title: "Workout Duration",
                        infoText: "Total training time per day, week, or month. Rest days with zero duration never lower your session average.",
                        palette: palette
                    )
                    unitMenu
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        AnimatedStatNumber(
                            text: cachedAvgText,
                            font: TrackHitTypography.kpi(size: 24),
                            color: palette.textColor,
                            monospaced: false
                        )
                        Text("Avg per session · ^[\(cachedAvgSessions) session](inflect: true)")
                            .font(TrackHitTypography.ui(size: 11, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    }
                    Spacer()
                    if let sel = selectedBucket {
                        ChartTooltip(
                            title: sel.fullDate,
                            value: formatDurationValue(sel.value),
                            palette: palette,
                            valueColor: palette.chartAccentColor
                        )
                    }
                }

                RangePillsControl(selection: $range, palette: palette, isDark: isDark)

                if data.allSatisfy({ $0.value == 0 }) {
                    EmptyChartPlaceholder(
                        text: "No timed sessions in this range.",
                        palette: palette
                    )
                } else {
                    Chart(data) { bucket in
                        BarMark(
                            x: .value("Period", bucket.key),
                            y: .value(displayUnit.label, bucket.value)
                        )
                        .foregroundStyle(
                            selectedBucketKey == nil || selectedBucketKey == bucket.key
                                ? palette.chartAccentColor
                                : palette.chartAccentColor.opacity(0.35)
                        )
                        .cornerRadius(4)
                        .accessibilityLabel(bucket.fullDate)
                        .accessibilityValue(formatDurationValue(bucket.value))
                    }
                    .chartXSelection(value: $selectedBucketKey)
                    .chartPlotStyle { plot in
                        plot.padding(.horizontal, 14)
                    }
                    .chartXAxis {
                        AxisMarks(values: keysToShow) { value in
                            if let key = value.as(String.self),
                               let bucket = data.first(where: { $0.key == key }) {
                                let anchor: UnitPoint = key == keysToShow.first
                                    ? .topLeading
                                    : (key == keysToShow.last ? .topTrailing : .top)
                                AxisValueLabel(anchor: anchor) {
                                    Text(bucket.dateLabel)
                                        .font(TrackHitTypography.ui(size: 10, weight: .medium))
                                        .foregroundStyle(palette.chartAxisColor)
                                        .fixedSize()
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { _ in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(palette.chartGridColor.opacity(0.55))
                            AxisValueLabel()
                                .font(TrackHitTypography.ui(size: 10, weight: .medium))
                                .foregroundStyle(palette.chartAxisColor)
                        }
                    }
                    .frame(height: 194)
                }
            }
            .padding(16)
            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
        .task(id: durationCacheKey) {
            refreshCache()
        }
    }
}
