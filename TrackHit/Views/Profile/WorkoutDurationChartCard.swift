import Charts
import SwiftUI
import TrackHitCore

struct WorkoutDurationChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var displayUnit: DurationUnit = .mins
    @State private var range: ChartRange = .m1
    @State private var selectedBucketKey: String?

    private enum DurationUnit: String, CaseIterable, Identifiable {
        case mins
        case hrs
        var id: String { rawValue }
        var label: String {
            self == .mins ? "Minutes" : "Hours"
        }
        var shortUnit: String {
            self == .mins ? "min" : "hr"
        }
    }

    private var series: [ChartBucket] {
        let points: [ChartPoint] = workoutStore.shownHistory.compactMap { wk in
            guard wk.duration > 0, let date = wk.resolvedDate else { return nil }
            let val = displayUnit == .mins ? Double(wk.duration) / 60.0 : Double(wk.duration) / 3600.0
            return ChartPoint(date: date, value: val)
        }
        return ChartRangeUtils.filledBarSeries(points: points, range: range, reduce: .sum)
    }

    private var averageInfo: (valueText: String, sessions: Int) {
        let avg = ChartRangeUtils.averageSessionDuration(workouts: workoutStore.shownHistory, range: range)
        guard avg.sessionCount > 0 else { return ("0", 0) }
        if displayUnit == .mins {
            return ("\(Int((avg.averageSeconds / 60.0).rounded())) min", avg.sessionCount)
        }
        return (String(format: "%.1f hr", avg.averageSeconds / 3600.0), avg.sessionCount)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let data = series
        let avg = averageInfo
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            SectionInfoHeader(
                title: "Workout Duration",
                infoText: "Total time spent training per day, week, or month. Rest days with zero duration never lower your session average.",
                palette: palette
            )

            VStack(alignment: .leading, spacing: 14) {
                Picker("Unit", selection: $displayUnit) {
                    ForEach(DurationUnit.allCases) { u in
                        Text(u.label).tag(u)
                    }
                }
                .pickerStyle(.segmented)

                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        AnimatedStatNumber(
                            text: avg.valueText,
                            font: TrackHitTypography.kpi(size: 22),
                            color: palette.textColor
                        )
                        Text("Avg per session · \(avg.sessions) \(avg.sessions == 1 ? "session" : "sessions")")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    }
                    Spacer()
                    if let sel = selectedBucket {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(sel.fullDate)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(palette.textMutedColor)
                            let vStr = displayUnit == .mins
                                ? "\(Int(sel.value.rounded())) min"
                                : String(format: "%.1f hr", sel.value)
                            Text(vStr)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.chartAccentColor)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .trackHitGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }

                RangePillsControl(selection: $range, palette: palette, isDark: isDark)

                if data.allSatisfy({ $0.value == 0 }) {
                    Text("No timed sessions in this range.")
                        .font(.subheadline)
                        .foregroundStyle(palette.textSubtleColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 160)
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
                    }
                    .chartXSelection(value: $selectedBucketKey)
                    .chartXAxis {
                        AxisMarks(values: thinnedBarKeys(data)) { value in
                            if let key = value.as(String.self),
                               let bucket = data.first(where: { $0.key == key }) {
                                AxisValueLabel {
                                    Text(bucket.dateLabel)
                                        .font(.system(size: 10, weight: .medium, design: .rounded))
                                        .foregroundStyle(palette.chartAxisColor)
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { _ in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(palette.chartGridColor.opacity(0.55))
                            AxisValueLabel()
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(palette.chartAxisColor)
                        }
                    }
                    .frame(height: 190)
                }
            }
            .padding(16)
            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }

    private func thinnedBarKeys(_ data: [ChartBucket], maxLabels: Int = 5) -> [String] {
        guard data.count > maxLabels else { return data.map(\.key) }
        let step = max(1, Int((Double(data.count - 1) / Double(maxLabels - 1)).rounded(.up)))
        var out: [String] = []
        var i = 0
        while i < data.count {
            out.append(data[i].key)
            i += step
        }
        if let last = data.last?.key, out.last != last {
            out.append(last)
        }
        return out
    }
}
