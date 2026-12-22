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
    @Namespace private var metricNamespace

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

    private var activeExerciseName: String {
        availableExercises.first(where: { $0.id == activeExerciseId })?.name ?? "Exercise"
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
        return ChartRangeUtils.seriesFromWorkouts(points: points, range: range, reduce: .max)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exercises = availableExercises
        let data = series
        let keysToShow = chartThinnedKeys(data)
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Progression",
                    infoText: "Tracks your best Brzycki estimated 1RM or total session volume for any logged exercise.",
                    palette: palette
                )
                Text("\(metric.label.uppercased()) · \(workoutStore.unit.rawValue.uppercased())")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .kerning(0.6)
                    .foregroundStyle(palette.textSubtleColor)
            }

            VStack(spacing: 12) {
                if !exercises.isEmpty {
                    HStack {
                        chartExerciseMenu(
                            exercises: exercises,
                            selectedId: activeExerciseId,
                            selectedName: activeExerciseName,
                            palette: palette
                        ) { nextId in
                            selectedExerciseId = nextId
                            selectedBucketKey = nil
                        }
                        Spacer()
                    }
                }

                // Unified Capsule Metric Toggle
                HStack(spacing: 4) {
                    ForEach(ProgressionMetric.allCases) { m in
                        let selected = metric == m
                        Button {
                            guard metric != m else { return }
                            HapticEngine.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                metric = m
                                selectedBucketKey = nil
                            }
                        } label: {
                            Text(m.label)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .background {
                                    if selected {
                                        Capsule(style: .continuous)
                                            .fill(palette.accentColor)
                                            .matchedGeometryEffect(id: "progMetricPill", in: metricNamespace)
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
                        .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.05))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(palette.borderColor.opacity(0.55), lineWidth: 0.6)
                )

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
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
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
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(palette.chartAxisColor)
                            }
                        }
                        .frame(height: 204)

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

    private var activeExerciseName: String {
        availableExercises.first(where: { $0.id == activeExerciseId })?.name ?? "Exercise"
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
        return ChartRangeUtils.seriesFromWorkouts(points: points, range: range, reduce: .max)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exercises = availableExercises
        let data = series
        let keysToShow = chartThinnedKeys(data)
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Max Weight",
                    infoText: "Heaviest single weight lifted per bucket for the selected exercise.",
                    palette: palette
                )
                Text("MAX WEIGHT · \(workoutStore.unit.rawValue.uppercased())")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .kerning(0.6)
                    .foregroundStyle(palette.textSubtleColor)
            }

            VStack(spacing: 12) {
                if !exercises.isEmpty {
                    HStack {
                        chartExerciseMenu(
                            exercises: exercises,
                            selectedId: activeExerciseId,
                            selectedName: activeExerciseName,
                            palette: palette
                        ) { nextId in
                            selectedExerciseId = nextId
                            selectedBucketKey = nil
                        }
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
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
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
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(palette.chartAxisColor)
                            }
                        }
                        .frame(height: 194)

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

// MARK: - Shared Chart Helpers

func chartThinnedKeys(_ data: [ChartBucket], maxLabels: Int = 5) -> [String] {
    guard data.count > maxLabels else { return data.map(\.key) }
    let step = max(1, Int((Double(data.count - 1) / Double(maxLabels - 1)).rounded(.up)))
    var out: [String] = []
    var i = 0
    while i < data.count {
        out.append(data[i].key)
        i += step
    }
    if let last = data.last?.key, out.last != last {
        if out.count >= maxLabels {
            out[out.count - 1] = last
        } else {
            out.append(last)
        }
    }
    return out
}

@ViewBuilder
private func chartExerciseMenu(
    exercises: [(id: String, name: String)],
    selectedId: String,
    selectedName: String,
    palette: ResolvedPalette,
    onSelect: @escaping (String) -> Void
) -> some View {
    Menu {
        ForEach(exercises, id: \.id) { ex in
            Button {
                HapticEngine.selection()
                onSelect(ex.id)
            } label: {
                if ex.id == selectedId {
                    Label(ex.name, systemImage: "checkmark")
                } else {
                    Text(ex.name)
                }
            }
        }
    } label: {
        HStack(spacing: 6) {
            Text(selectedName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textColor)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(palette.textMutedColor)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 34)
        .background(Capsule(style: .continuous).fill(palette.surface2Color))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(palette.borderColor.opacity(0.6), lineWidth: 0.5)
        )
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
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
