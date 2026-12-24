import Charts
import SwiftUI
import TrackHitCore

// MARK: - Unified Exercise Progression Chart (Est. 1RM / Max Weight / Volume)

struct ProgressionChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var selectedExerciseId: String = ""
    @State private var metric: ProgressionMetric = .e1rm
    @State private var range: ChartRange = .m3
    @State private var selectedBucketKey: String?
    @State private var cachedExercises: [(id: String, name: String)] = []
    @State private var cachedSeries: [ChartBucket] = []
    @State private var cachedKeysToShow: [String] = []
    @State private var cachedPeakValue: Double? = nil
    @State private var lastCacheKey: String = ""
    @Namespace private var metricNamespace

    private enum ProgressionMetric: String, CaseIterable, Identifiable {
        case e1rm
        case maxWeight
        case volume
        var id: String { rawValue }
        var label: String {
            switch self {
            case .e1rm: return "Est. 1RM"
            case .maxWeight: return "Max Weight"
            case .volume: return "Volume"
            }
        }
    }

    private var seriesCacheKey: String {
        let hist = workoutStore.shownHistory
        let headId = hist.first?.id ?? ""
        let headTs = hist.first?.timestamp ?? ""
        return "\(hist.count)|\(headId)|\(headTs)|\(workoutStore.useMock)|\(workoutStore.unit.rawValue)|\(range.rawValue)|\(metric.rawValue)|\(selectedExerciseId)"
    }

    private func computeAvailableExercises() -> [(id: String, name: String)] {
        var seen: [String: String] = [:]
        for wk in workoutStore.shownHistory {
            for ex in wk.exercises where seen[ex.id] == nil {
                seen[ex.id] = ex.name
            }
        }
        return seen.map { ($0.key, $0.value) }.sorted { $0.name < $1.name }
    }

    private func resolveExerciseId(from exercises: [(id: String, name: String)]) -> String {
        if !selectedExerciseId.isEmpty && exercises.contains(where: { $0.id == selectedExerciseId }) {
            return selectedExerciseId
        }
        return exercises.first?.id ?? ""
    }

    private func computeSeries(exerciseId: String) -> [ChartBucket] {
        guard !exerciseId.isEmpty else { return [] }
        var points: [ChartPoint] = []
        for wk in workoutStore.shownHistory {
            guard let date = wk.resolvedDate,
                  let ex = wk.exercises.first(where: { $0.id == exerciseId }) else { continue }
            let val: Double
            switch metric {
            case .e1rm:
                let convertedSets = ex.sets.map { s in
                    WorkoutSet(
                        type: s.type,
                        reps: s.reps,
                        weight: Calculations.convertWeight(s.weight, from: wk.unitSaved, to: workoutStore.unit)
                    )
                }
                val = Calculations.getBest1RM(sets: convertedSets)
            case .maxWeight:
                val = ex.sets.map {
                    Calculations.convertWeight($0.weight, from: wk.unitSaved, to: workoutStore.unit)
                }.max() ?? 0
            case .volume:
                let vol = Calculations.calculateVolume(sets: ex.sets)
                val = Calculations.convertWeight(vol, from: wk.unitSaved, to: workoutStore.unit)
            }
            if val > 0 {
                points.append(ChartPoint(date: date, value: val))
            }
        }
        return ChartRangeUtils.seriesFromWorkouts(points: points, range: range, reduce: .max)
    }

    private func refreshCache(for key: String) {
        let exercises = computeAvailableExercises()
        let exId = resolveExerciseId(from: exercises)
        let data = computeSeries(exerciseId: exId)
        cachedExercises = exercises
        cachedSeries = data
        cachedKeysToShow = chartThinnedKeys(data)
        cachedPeakValue = data.map(\.value).max()
        lastCacheKey = key
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let cacheKey = seriesCacheKey
        let exercises = lastCacheKey == cacheKey ? cachedExercises : computeAvailableExercises()
        let activeExId = resolveExerciseId(from: exercises)
        let activeExName = exercises.first(where: { $0.id == activeExId })?.name ?? "Exercise"
        let data = lastCacheKey == cacheKey ? cachedSeries : computeSeries(exerciseId: activeExId)
        let keysToShow = lastCacheKey == cacheKey ? cachedKeysToShow : chartThinnedKeys(data)
        let peakValue = lastCacheKey == cacheKey ? cachedPeakValue : data.map(\.value).max()
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }
        let lineColor = metric == .maxWeight ? palette.accentColor : palette.chartAccentColor

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Progression",
                    infoText: "Tracks your Brzycki estimated 1RM, heaviest lifted weight, or total session volume for any exercise.",
                    palette: palette
                )

                if let peak = peakValue, peak > 0 {
                    HStack(spacing: 4) {
                        Text("PEAK")
                            .font(TrackHitTypography.ui(size: 9, weight: .bold))
                            .kerning(0.6)
                            .foregroundStyle(palette.textSubtleColor)
                        Text("\(Calculations.formatWeight(peak, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)")
                            .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(lineColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(palette.surface2Color))
                }
            }

            VStack(spacing: 12) {
                if !exercises.isEmpty {
                    HStack {
                        chartExerciseMenu(
                            exercises: exercises,
                            selectedId: activeExId,
                            selectedName: activeExName,
                            palette: palette
                        ) { nextId in
                            selectedExerciseId = nextId
                            selectedBucketKey = nil
                        }
                        Spacer()
                    }
                }

                // Unified 3-Way Capsule Metric Toggle (Est. 1RM | Max Weight | Volume)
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
                                .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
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
                        .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.08))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.85), lineWidth: isDark ? 0.6 : 0.8)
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
                                        lineColor.opacity(isDark ? 0.34 : 0.32),
                                        lineColor.opacity(0.03),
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
                            .foregroundStyle(lineColor)

                            if let sel = selectedBucket, sel.key == bucket.key {
                                RuleMark(x: .value("Selected", sel.key))
                                    .foregroundStyle(palette.borderStrongColor)
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                PointMark(
                                    x: .value("Date", sel.key),
                                    y: .value(metric.label, sel.value)
                                )
                                .foregroundStyle(lineColor)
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
        .onAppear {
            refreshCache(for: cacheKey)
        }
        .onChange(of: cacheKey) { _, newKey in
            refreshCache(for: newKey)
        }
    }
}

// MARK: - Shared Chart Helpers

func chartThinnedKeys(_ data: [ChartBucket], maxLabels: Int = 5) -> [String] {
    let n = data.count
    guard n > 0 else { return [] }
    let target = min(maxLabels, n)
    guard target > 1 else { return [data[0].key] }
    var seen = Set<Int>()
    var out: [String] = []
    for i in 0..<target {
        let idx = Int((Double(i) * Double(n - 1) / Double(target - 1)).rounded())
        if seen.insert(idx).inserted {
            out.append(data[idx].key)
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
                .font(TrackHitTypography.ui(size: 13, weight: .semibold))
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
        .frame(minHeight: 40)
        .contentShape(Rectangle())
    }
}

@ViewBuilder
private func emptyChartPlaceholder(text: String, palette: ResolvedPalette) -> some View {
    Text(text)
        .font(TrackHitTypography.ui(size: 15))
        .foregroundStyle(palette.textSubtleColor)
        .frame(maxWidth: .infinity)
        .frame(height: 160)
}

private func chartTooltip(title: String, value: String, palette: ResolvedPalette) -> some View {
    VStack(alignment: .trailing, spacing: 2) {
        Text(title)
            .font(TrackHitTypography.ui(size: 10, weight: .medium))
            .foregroundStyle(palette.textMutedColor)
        Text(value)
            .font(TrackHitTypography.ui(size: 14, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(palette.textColor)
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 6)
    .trackHitGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
}
