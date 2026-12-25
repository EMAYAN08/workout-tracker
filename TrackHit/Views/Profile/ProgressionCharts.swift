import Charts
import SwiftUI
import TrackHitCore

// MARK: - Unified Exercise Progression Chart (Weighted + Bodyweight Reps)

struct ProgressionChartCard: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var selectedExerciseId: String = ""
    @State private var metric: ProgressionMetric = .e1rm
    @State private var autoSwitchedToReps: Bool = false
    @State private var range: ChartRange = .m3
    @State private var selectedBucketKey: String?
    @State private var cachedExercises: [(id: String, name: String)] = []
    @State private var cachedHasWeighted: Bool = true
    @State private var cachedSeries: [ChartBucket] = []
    @State private var cachedKeysToShow: [String] = []
    @State private var cachedPeakValue: Double? = nil
    @State private var lastCacheKey: String = ""

    private enum ProgressionMetric: String, CaseIterable, Identifiable {
        case e1rm
        case maxWeight
        case volume
        case bestReps
        case totalReps

        var id: String { rawValue }
        var isRepBased: Bool {
            self == .bestReps || self == .totalReps
        }
        var label: String {
            switch self {
            case .e1rm: return "Est. 1RM"
            case .maxWeight: return "Max Weight"
            case .volume: return "Volume"
            case .bestReps: return "Best Reps"
            case .totalReps: return "Total Reps"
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

    private func exerciseHasWeightedHistory(_ exerciseId: String) -> Bool {
        guard !exerciseId.isEmpty else { return true }
        for wk in workoutStore.shownHistory {
            guard let ex = wk.exercises.first(where: { $0.id == exerciseId }) else { continue }
            if ex.sets.contains(where: { $0.weight.isFinite && $0.weight > 0 }) {
                return true
            }
        }
        return false
    }

    private func resolvedMetric(hasWeighted: Bool) -> ProgressionMetric {
        if !hasWeighted && !metric.isRepBased {
            return .bestReps
        }
        return metric
    }

    private func availableMetrics(hasWeighted: Bool) -> [ProgressionMetric] {
        if hasWeighted {
            return ProgressionMetric.allCases
        }
        return [.bestReps, .totalReps]
    }

    private func formatMetricValue(_ value: Double, metric activeMetric: ProgressionMetric) -> String {
        if activeMetric.isRepBased {
            return "\(Calculations.formatReps(value)) reps"
        }
        return "\(Calculations.formatWeight(value, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)"
    }

    private func computeSeries(exerciseId: String, activeMetric: ProgressionMetric) -> [ChartBucket] {
        guard !exerciseId.isEmpty else { return [] }
        var points: [ChartPoint] = []
        for wk in workoutStore.shownHistory {
            guard let date = wk.resolvedDate,
                  let ex = wk.exercises.first(where: { $0.id == exerciseId }) else { continue }
            let val: Double
            switch activeMetric {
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
            case .bestReps:
                val = ex.sets.map { ($0.reps.isFinite && $0.reps > 0) ? $0.reps : 0 }.max() ?? 0
            case .totalReps:
                val = Calculations.calculateTotalReps(sets: ex.sets)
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
        let hasWeighted = exerciseHasWeightedHistory(exId)
        let activeMetric = resolvedMetric(hasWeighted: hasWeighted)
        let data = computeSeries(exerciseId: exId, activeMetric: activeMetric)
        cachedExercises = exercises
        cachedHasWeighted = hasWeighted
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
        let hasWeighted = lastCacheKey == cacheKey ? cachedHasWeighted : exerciseHasWeightedHistory(activeExId)
        let activeMetric = resolvedMetric(hasWeighted: hasWeighted)
        let menuMetrics = availableMetrics(hasWeighted: hasWeighted)
        let data = lastCacheKey == cacheKey ? cachedSeries : computeSeries(exerciseId: activeExId, activeMetric: activeMetric)
        let keysToShow = lastCacheKey == cacheKey ? cachedKeysToShow : chartThinnedKeys(data)
        let peakValue = lastCacheKey == cacheKey ? cachedPeakValue : data.map(\.value).max()
        let selectedBucket = selectedBucketKey.flatMap { key in data.first(where: { $0.key == key }) }
        let lineColor = (activeMetric == .maxWeight || activeMetric == .bestReps) ? palette.accentColor : palette.chartAccentColor

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                SectionInfoHeader(
                    title: "Progression",
                    infoText: "Tracks Est. 1RM, Max Weight, and Volume for weighted lifts—and automatically tracks Best Reps & Total Reps for bodyweight movements until you add weight.",
                    palette: palette
                )

                Menu {
                    ForEach(menuMetrics) { m in
                        Button {
                            guard activeMetric != m else { return }
                            HapticEngine.selection()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                metric = m
                                autoSwitchedToReps = false
                                selectedBucketKey = nil
                            }
                        } label: {
                            if activeMetric == m {
                                Label(m.label, systemImage: "checkmark")
                            } else {
                                Text(m.label)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(activeMetric.label)
                            .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textColor)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.textMutedColor)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Capsule(style: .continuous).fill(palette.surfaceColor))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(palette.borderColor.opacity(0.65), lineWidth: 0.6)
                    )
                    .contentShape(Capsule())
                }
                .accessibilityIdentifier("progression.metricMenu")
            }

            VStack(spacing: 12) {
                if !exercises.isEmpty || (peakValue ?? 0) > 0 {
                    HStack(spacing: 8) {
                        if !exercises.isEmpty {
                            chartExerciseMenu(
                                exercises: exercises,
                                selectedId: activeExId,
                                selectedName: activeExName,
                                palette: palette
                            ) { nextId in
                                selectedExerciseId = nextId
                                selectedBucketKey = nil
                                let nextWeighted = exerciseHasWeightedHistory(nextId)
                                if !nextWeighted && !metric.isRepBased {
                                    metric = .bestReps
                                    autoSwitchedToReps = true
                                } else if nextWeighted && autoSwitchedToReps {
                                    metric = .e1rm
                                    autoSwitchedToReps = false
                                }
                            }
                        }
                        Spacer(minLength: 4)
                        if let peak = peakValue, peak > 0 {
                            HStack(spacing: 4) {
                                Text("PEAK")
                                    .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                    .kerning(0.6)
                                    .foregroundStyle(palette.textSubtleColor)
                                Text(formatMetricValue(peak, metric: activeMetric))
                                    .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(lineColor)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule(style: .continuous).fill(palette.surface2Color))
                        }
                    }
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
                                y: .value(activeMetric.label, bucket.value)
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
                                y: .value(activeMetric.label, bucket.value)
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
                                    y: .value(activeMetric.label, sel.value)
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
                                value: formatMetricValue(sel.value, metric: activeMetric),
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
