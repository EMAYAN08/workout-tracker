import Charts
import SwiftUI
import TrackHitCore

// MARK: - Progression Chart (Est. 1RM / Volume)

struct ProgressionChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var selectedExerciseId: String = ""
    @State private var metric: ProgressionMetric = .e1rm
    @State private var range: ChartRange = .m3
    @State private var selectedBucketKey: String?

    private enum ProgressionMetric: String, CaseIterable, Identifiable {
        case e1rm
        case volume
        var id: String { rawValue }
        var label: String {
            self == .e1rm ? "Est. 1RM" : "Volume"
        }
    }

    private var availableExercises: [(id: String, name: String)] {
        var seen: [String: String] = [:]
        for wk in workoutStore.shownHistory {
            for ex in wk.exercises where seen[ex.id] == nil {
                seen[ex.id] = ex.name
            }
        }
        return seen.map { ($0.key, $0.value) }.sorted { $0.name < $1.name }
    }

    private var activeExerciseId: String {
        if !selectedExerciseId.isEmpty && availableExercises.contains(where: { $0.id == selectedExerciseId }) {
            return selectedExerciseId
        }
        return availableExercises.first?.id ?? ""
    }

    private var series: [ChartBucket] {
        guard !activeExerciseId.isEmpty else { return [] }
        var points: [ChartPoint] = []
        for wk in workoutStore.shownHistory {
            guard let date = wk.resolvedDate,
                  let ex = wk.exercises.first(where: { $0.id == activeExerciseId }) else { continue }
            let val: Double
            if metric == .e1rm {
                let convertedSets = ex.sets.map { s in
                    WorkoutSet(
                        type: s.type,
                        reps: s.reps,
                        weight: Calculations.convertWeight(s.weight, from: wk.unitSaved, to: workoutStore.unit)
                    )
                }
                val = Calculations.getBest1RM(sets: convertedSets)
            } else {
                let vol = Calculations.calculateVolume(sets: ex.sets)
                val = Calculations.convertWeight(vol, from: wk.unitSaved, to: workoutStore.unit)
            }
            if val > 0 {
                points.append(ChartPoint(date: date, value: val))
            }
        }
        return ChartRangeUtils.filledOrSparseLine(points: points, range: range)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exercises = availableExercises
        let data = series
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            SectionInfoHeader(
                title: "Progression",
                infoText: "Tracks your best Brzycki estimated 1RM or total session volume for any logged exercise.",
                palette: palette
            )

            VStack(spacing: 14) {
                if !exercises.isEmpty {
                    HStack {
                        Picker("Exercise", selection: Binding(
                            get: { activeExerciseId },
                            set: { selectedExerciseId = $0; selectedBucketKey = nil }
                        )) {
                            ForEach(exercises, id: \.id) { ex in
                                Text(ex.name).tag(ex.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(palette.accentColor)
                        Spacer()
                    }
                }

                HStack(spacing: 8) {
                    Picker("Metric", selection: $metric) {
                        ForEach(ProgressionMetric.allCases) { m in
                            Text(m.label).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                RangePillsControl(selection: $range, palette: palette, isDark: isDark)

                if data.isEmpty {
                    emptyChartPlaceholder(
                        text: exercises.isEmpty ? "Log workouts to see progression." : "No data in this range.",
                        palette: palette
                    )
                } else {
                    ZStack(alignment: .topTrailing) {
                        Chart(data) { bucket in
                            AreaMark(
                                x: .value("Date", bucket.key),
                                y: .value(metric.label, bucket.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        palette.chartAccentColor.opacity(isDark ? 0.34 : 0.28),
                                        palette.chartAccentColor.opacity(0.02),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("Date", bucket.key),
                                y: .value(metric.label, bucket.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .foregroundStyle(palette.chartAccentColor)

                            if let sel = selectedBucket, sel.key == bucket.key {
                                RuleMark(x: .value("Selected", sel.key))
                                    .foregroundStyle(palette.borderStrongColor)
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                PointMark(
                                    x: .value("Date", sel.key),
                                    y: .value(metric.label, sel.value)
                                )
                                .foregroundStyle(palette.chartAccentColor)
                                .symbolSize(80)
                            }
                        }
                        .chartXSelection(value: $selectedBucketKey)
                        .chartXAxis {
                            AxisMarks(values: thinnedKeys(data)) { value in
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
                        .frame(height: 200)

                        if let sel = selectedBucket {
                            chartTooltip(
                                title: sel.fullDate,
                                value: "\(Calculations.formatWeight(sel.value, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)",
                                palette: palette
                            )
                        }
                    }
                }
            }
            .padding(16)
            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }
}

// MARK: - Max Weight Chart

struct MaxWeightChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var selectedExerciseId: String = ""
    @State private var range: ChartRange = .m3
    @State private var selectedBucketKey: String?

    private var availableExercises: [(id: String, name: String)] {
        var seen: [String: String] = [:]
        for wk in workoutStore.shownHistory {
            for ex in wk.exercises where seen[ex.id] == nil {
                seen[ex.id] = ex.name
            }
        }
        return seen.map { ($0.key, $0.value) }.sorted { $0.name < $1.name }
    }

    private var activeExerciseId: String {
        if !selectedExerciseId.isEmpty && availableExercises.contains(where: { $0.id == selectedExerciseId }) {
            return selectedExerciseId
        }
        return availableExercises.first?.id ?? ""
    }

    private var series: [ChartBucket] {
        guard !activeExerciseId.isEmpty else { return [] }
        var points: [ChartPoint] = []
        for wk in workoutStore.shownHistory {
            guard let date = wk.resolvedDate,
                  let ex = wk.exercises.first(where: { $0.id == activeExerciseId }) else { continue }
            let heaviest = ex.sets.map {
                Calculations.convertWeight($0.weight, from: wk.unitSaved, to: workoutStore.unit)
            }.max() ?? 0
            if heaviest > 0 {
                points.append(ChartPoint(date: date, value: heaviest))
            }
        }
        return ChartRangeUtils.filledOrSparseLine(points: points, range: range)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exercises = availableExercises
        let data = series
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            SectionInfoHeader(
                title: "Max Weight",
                infoText: "Heaviest single weight lifted per bucket for the selected exercise.",
                palette: palette
            )

            VStack(spacing: 14) {
                if !exercises.isEmpty {
                    HStack {
                        Picker("Exercise", selection: Binding(
                            get: { activeExerciseId },
                            set: { selectedExerciseId = $0; selectedBucketKey = nil }
                        )) {
                            ForEach(exercises, id: \.id) { ex in
                                Text(ex.name).tag(ex.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(palette.accentColor)
                        Spacer()
                    }
                }

                RangePillsControl(selection: $range, palette: palette, isDark: isDark)

                if data.isEmpty {
                    emptyChartPlaceholder(
                        text: exercises.isEmpty ? "Log workouts to see max weights." : "No data in this range.",
                        palette: palette
                    )
                } else {
                    ZStack(alignment: .topTrailing) {
                        Chart(data) { bucket in
                            AreaMark(
                                x: .value("Date", bucket.key),
                                y: .value("Weight", bucket.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        palette.accentColor.opacity(isDark ? 0.32 : 0.25),
                                        palette.accentColor.opacity(0.02),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("Date", bucket.key),
                                y: .value("Weight", bucket.value)
                            )
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .foregroundStyle(palette.accentColor)

                            if let sel = selectedBucket, sel.key == bucket.key {
                                RuleMark(x: .value("Selected", sel.key))
                                    .foregroundStyle(palette.borderStrongColor)
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                PointMark(
                                    x: .value("Date", sel.key),
                                    y: .value("Weight", sel.value)
                                )
                                .foregroundStyle(palette.accentColor)
                                .symbolSize(80)
                            }
                        }
                        .chartXSelection(value: $selectedBucketKey)
                        .chartXAxis {
                            AxisMarks(values: thinnedKeys(data)) { value in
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

                        if let sel = selectedBucket {
                            chartTooltip(
                                title: sel.fullDate,
                                value: "\(Calculations.formatWeight(sel.value, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)",
                                palette: palette
                            )
                        }
                    }
                }
            }
            .padding(16)
            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }
}

// MARK: - Helpers

private extension ChartRangeUtils {
    static func filledOrSparseLine(points: [ChartPoint], range: ChartRange) -> [ChartBucket] {
        seriesFromWorkouts(points: points, range: range, reduce: .max)
    }
}

private func thinnedKeys(_ data: [ChartBucket], maxLabels: Int = 5) -> [String] {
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

@ViewBuilder
private func emptyChartPlaceholder(text: String, palette: ResolvedPalette) -> some View {
    Text(text)
        .font(.subheadline)
        .foregroundStyle(palette.textSubtleColor)
        .frame(maxWidth: .infinity)
        .frame(height: 160)
}

private func chartTooltip(title: String, value: String, palette: ResolvedPalette) -> some View {
    VStack(alignment: .trailing, spacing: 2) {
        Text(title)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(palette.textMutedColor)
        Text(value)
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(palette.textColor)
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 6)
    .trackHitGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
}
