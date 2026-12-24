import Charts
import SwiftUI
import TrackHitCore

struct WorkoutDurationChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var displayUnit: DurationUnit = .mins
    @State private var range: ChartRange = .m1
    @State private var selectedBucketKey: String?
    @State private var cachedSeries: [ChartBucket] = []
    @State private var cachedKeysToShow: [String] = []
    @State private var cachedAvgText: String = "0"
    @State private var cachedAvgSessions: Int = 0
    @State private var lastCacheKey: String = ""
    @Namespace private var unitNamespace

    private enum DurationUnit: String, CaseIterable, Identifiable {
        case mins
        case hrs
        var id: String { rawValue }
        var label: String {
            self == .mins ? "Minutes" : "Hours"
        }
    }

    private var durationCacheKey: String {
        let hist = workoutStore.shownHistory
        let headId = hist.first?.id ?? ""
        let headTs = hist.first?.timestamp ?? ""
        return "\(hist.count)|\(headId)|\(headTs)|\(workoutStore.useMock)|\(range.rawValue)|\(displayUnit.rawValue)"
    }

    private func computeSeries() -> [ChartBucket] {
        let points: [ChartPoint] = workoutStore.shownHistory.compactMap { wk in
            guard wk.duration > 0, let date = wk.resolvedDate else { return nil }
            let val = displayUnit == .mins ? Double(wk.duration) / 60.0 : Double(wk.duration) / 3600.0
            return ChartPoint(date: date, value: val)
        }
        return ChartRangeUtils.filledBarSeries(points: points, range: range, reduce: .sum)
    }

    private func computeAverageInfo() -> (valueText: String, sessions: Int) {
        let avg = ChartRangeUtils.averageSessionDuration(workouts: workoutStore.shownHistory, range: range)
        guard avg.sessionCount > 0 else { return ("0", 0) }
        if displayUnit == .mins {
            return ("\(Int((avg.averageSeconds / 60.0).rounded())) min", avg.sessionCount)
        }
        return (String(format: "%.1f hr", avg.averageSeconds / 3600.0), avg.sessionCount)
    }

    private func refreshCache(for key: String) {
        let data = computeSeries()
        let avg = computeAverageInfo()
        cachedSeries = data
        cachedKeysToShow = chartThinnedKeys(data)
        cachedAvgText = avg.valueText
        cachedAvgSessions = avg.sessions
        lastCacheKey = key
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let cacheKey = durationCacheKey
        let data = lastCacheKey == cacheKey ? cachedSeries : computeSeries()
        let keysToShow = lastCacheKey == cacheKey ? cachedKeysToShow : chartThinnedKeys(data)
        let avg: (valueText: String, sessions: Int) = lastCacheKey == cacheKey
            ? (cachedAvgText, cachedAvgSessions)
            : computeAverageInfo()
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            SectionInfoHeader(
                title: "Workout Duration",
                infoText: "Total training time per day, week, or month. Rest days with zero duration never lower your session average.",
                palette: palette
            )

            VStack(alignment: .leading, spacing: 12) {
                // Unified Capsule Toggle Pill
                HStack(spacing: 4) {
                    ForEach(DurationUnit.allCases) { u in
                        let selected = displayUnit == u
                        Button {
                            guard displayUnit != u else { return }
                            HapticEngine.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                displayUnit = u
                                selectedBucketKey = nil
                            }
                        } label: {
                            Text(u.label)
                                .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .background {
                                    if selected {
                                        Capsule(style: .continuous)
                                            .fill(palette.accentColor)
                                            .matchedGeometryEffect(id: "durUnitPill", in: unitNamespace)
                                    }
                                }
                                .frame(minHeight: 38)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    Capsule(style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.08))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.85), lineWidth: isDark ? 0.6 : 0.8)
                )

                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        AnimatedStatNumber(
                            text: avg.valueText,
                            font: TrackHitTypography.kpi(size: 24),
                            color: palette.textColor,
                            monospaced: false
                        )
                        Text("Avg per session · \(avg.sessions) \(avg.sessions == 1 ? "session" : "sessions")")
                            .font(TrackHitTypography.ui(size: 11, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    }
                    Spacer()
                    if let sel = selectedBucket {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(sel.fullDate)
                                .font(TrackHitTypography.ui(size: 10, weight: .medium))
                                .foregroundStyle(palette.textMutedColor)
                            let vStr = displayUnit == .mins
                                ? "\(Int(sel.value.rounded())) min"
                                : String(format: "%.1f hr", sel.value)
                            Text(vStr)
                                .font(TrackHitTypography.ui(size: 14, weight: .bold))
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
                        .font(TrackHitTypography.ui(size: 15))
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
        .onAppear {
            refreshCache(for: cacheKey)
        }
        .onChange(of: cacheKey) { _, newKey in
            refreshCache(for: newKey)
        }
    }
}
