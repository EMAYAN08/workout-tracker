import SwiftUI
import TrackHitCore

struct WorkoutDetailView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(\.calendar) private var envCalendar
    let dateKey: String
    let zoomNamespace: Namespace.ID

    @State private var shareItem: ShareItem?
    @State private var showShareError = false
    @State private var shareErrorMessage = ""

    private var mondayCalendar: Calendar {
        var cal = envCalendar
        cal.firstWeekday = 2
        return cal
    }

    private func computeDayWorkouts() -> [WorkoutSession] {
        let cal = mondayCalendar
        return workoutStore.shownHistory.filter { wk in
            guard let date = wk.resolvedDate else { return false }
            return WidgetSnapshotBuilder.dayKey(for: date, calendar: cal) == dateKey
        }
    }

    private var displayDate: String {
        guard let date = DateParsing.parseDate(dateKey) else { return dateKey }
        return date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())
    }

    private var compactDisplayDate: String {
        guard let date = DateParsing.parseDate(dateKey) else { return dateKey }
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    private func computeDayStats(from workouts: [WorkoutSession]) -> (minutes: Int, volume: Int, totalReps: Int, exercises: Int) {
        let totalSecs = workouts.reduce(0) { $0 + $1.duration }
        let totalVol = workouts.reduce(0.0) { acc, wk in
            let wkVol = wk.exercises.reduce(0.0) { $0 + Calculations.calculateVolume(sets: $1.sets) }
            return acc + Calculations.convertWeight(wkVol, from: wk.unitSaved, to: workoutStore.unit)
        }
        let totalReps = workouts.reduce(0.0) { acc, wk in
            acc + wk.exercises.reduce(0.0) { $0 + Calculations.calculateTotalReps(sets: $1.sets) }
        }
        let exCount = workouts.reduce(0) { $0 + $1.exercises.count }
        return (Int((Double(totalSecs) / 60.0).rounded()), Int(totalVol.rounded()), Int(totalReps.rounded()), exCount)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let workouts = computeDayWorkouts()

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollView {
                detailContent(workouts: workouts, palette: palette, isDark: isDark)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
            .trackHitSoftSystemEdge()
        }
        .background {
            NavigationBarHider(hidden: false)
        }
        .navigationTitle(compactDisplayDate)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .navigationTransition(.zoom(sourceID: dateKey, in: zoomNamespace))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Share Image (PNG)", systemImage: "photo") {
                        sharePNG(workouts: workouts)
                    }
                    Button("Export PDF", systemImage: "doc.richtext") {
                        sharePDF(workouts: workouts)
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textColor)
                }
                .accessibilityIdentifier("workoutDetail.share")
                .accessibilityLabel("Share workout day")
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
        }
        .alert("Couldn't Export Workout", isPresented: $showShareError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareErrorMessage.isEmpty ? "Please try again." : shareErrorMessage)
        }
    }

    private func detailContent(workouts: [WorkoutSession], palette: ResolvedPalette, isDark: Bool) -> some View {
        let stats = computeDayStats(from: workouts)
        let showRepsKPI = stats.volume == 0 && stats.totalReps > 0
        let middleValue = showRepsKPI ? stats.totalReps : stats.volume
        let formattedMiddle = middleValue.formatted(.number)

        return VStack(alignment: .leading, spacing: 16) {
            // Day KPI Strip
            HStack(spacing: 10) {
                kpiTile(value: "\(stats.minutes)m", label: "DURATION", palette: palette, isDark: isDark)
                kpiTile(
                    value: formattedMiddle,
                    label: showRepsKPI ? "REPS" : workoutStore.unit.rawValue.uppercased(),
                    palette: palette,
                    isDark: isDark
                )
                kpiTile(value: "\(stats.exercises)", label: "EXERCISES", palette: palette, isDark: isDark)
            }

            if workouts.isEmpty {
                ContentUnavailableView {
                    Label("No workouts logged", systemImage: "figure.strengthtraining.traditional")
                        .font(TrackHitTypography.cardTitle(size: 18))
                        .foregroundStyle(palette.textColor)
                } description: {
                    Text("No sessions were recorded on \(displayDate).")
                        .font(TrackHitTypography.ui(size: 14))
                        .foregroundStyle(palette.textMutedColor)
                }
                .padding(.vertical, 16)
                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
            } else {
                ForEach(Array(workouts.enumerated()), id: \.element.id) { idx, workout in
                    WorkoutDetailSessionCard(
                        workout: workout,
                        index: idx,
                        displayUnit: workoutStore.unit,
                        palette: palette,
                        isDark: isDark
                    )
                }
            }
        }
    }

    private func kpiTile(value: String, label: String, palette: ResolvedPalette, isDark: Bool) -> some View {
        VStack(spacing: 3) {
            AnimatedStatNumber(
                text: value,
                font: TrackHitTypography.kpi(size: 22),
                color: palette.textColor,
                monospaced: false
            )
            Text(label)
                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                .kerning(0.7)
                .foregroundStyle(palette.textSubtleColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16)
    }

    private func sharePNG(workouts: [WorkoutSession]) {
        HapticEngine.light()
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exportView = VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("TRACKHIT")
                    .font(TrackHitTypography.brand(size: 15))
                    .kerning(2.5)
                    .foregroundStyle(palette.textSubtleColor)
                Spacer()
                Text(displayDate)
                    .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textMutedColor)
            }
            detailContent(workouts: workouts, palette: palette, isDark: isDark)
        }
        .padding(20)
        .frame(width: 390)
        .background(palette.backgroundColor)

        if let url = ShareRenderer.renderPNG(view: exportView, scale: 3.0, fileName: "TrackHit-\(dateKey).png") {
            shareItem = ShareItem(items: [url])
        } else {
            shareErrorMessage = "Unable to generate the workout image. Please try again."
            showShareError = true
        }
    }

    private func sharePDF(workouts: [WorkoutSession]) {
        HapticEngine.light()
        if let url = ShareRenderer.renderWorkoutDayPDF(
            dateKey: dateKey,
            workouts: workouts,
            unit: workoutStore.unit,
            palette: themeStore.palette,
            isDark: themeStore.isDark
        ) {
            shareItem = ShareItem(items: [url])
        } else {
            shareErrorMessage = "Unable to generate the workout PDF. Please try again."
            showShareError = true
        }
    }
}

private struct DetailSetRow: Identifiable {
    let id: String
    let index: Int
    let set: WorkoutSet
}

private struct WorkoutDetailSessionCard: View {
    let workout: WorkoutSession
    let index: Int
    let displayUnit: WeightUnit
    let palette: ResolvedPalette
    let isDark: Bool

    private var timeRangeText: String {
        guard let start = DateParsing.parseDate(workout.startTime) ?? workout.resolvedDate else {
            return "Completed"
        }
        if workout.isRestDay || workout.duration <= 0 {
            return start.formatted(date: .omitted, time: .shortened)
        }
        let end = DateParsing.parseDate(workout.endTime) ?? start.addingTimeInterval(TimeInterval(workout.duration))
        guard end >= start else {
            return start.formatted(date: .omitted, time: .shortened)
        }
        return (start..<end).formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.isRestDay ? "Rest Day" : (workout.routineName ?? "Workout \(index + 1)"))
                        .font(TrackHitTypography.cardTitle(size: 20))
                        .kerning(-0.2)
                        .foregroundStyle(palette.textColor)
                    Text(timeRangeText)
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }
                Spacer()
                if !workout.isRestDay && !workout.exercises.isEmpty {
                    Text("^[\(workout.exercises.count) exercise](inflect: true)")
                        .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.accentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.accentSoftFillColor, in: .capsule)
                }
            }

            if workout.isRestDay {
                HStack(spacing: 12) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(palette.accentColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Active Recovery Logged")
                            .font(TrackHitTypography.cardTitle(size: 16))
                            .foregroundStyle(palette.textColor)
                        Text("Rest day logged so your consistency map stays honest.")
                            .font(TrackHitTypography.ui(size: 12))
                            .foregroundStyle(palette.textMutedColor)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.surface2Color, in: .rect(cornerRadius: 14, style: .continuous))
            } else {
                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { exIdx, exercise in
                    let peakSetIdx = peakSetIndex(for: exercise, workoutUnit: workout.unitSaved)
                    let rows = exercise.sets.enumerated().map { sIdx, set in
                        DetailSetRow(
                            id: "\(workout.id)-\(exIdx)-\(exercise.id)-\(sIdx)",
                            index: sIdx,
                            set: set
                        )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(exercise.name)
                                .font(TrackHitTypography.cardTitle(size: 16))
                                .foregroundStyle(palette.textColor)
                            Spacer()
                            MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                        }

                        VStack(spacing: 5) {
                            HStack(spacing: 10) {
                                Text("SET").frame(width: 34, alignment: .center)
                                Spacer(minLength: 8)
                                Text("WEIGHT").frame(width: 90, alignment: .trailing)
                                Text("REPS").frame(width: 48, alignment: .trailing)
                            }
                            .font(TrackHitTypography.ui(size: 9, weight: .bold))
                            .kerning(0.6)
                            .foregroundStyle(palette.textSubtleColor)

                            Divider().overlay(palette.borderColor)

                            ForEach(rows) { row in
                                let set = row.set
                                let sIdx = row.index
                                let w = Calculations.convertWeight(set.weight, from: workout.unitSaved, to: displayUnit)
                                let rStr = Calculations.formatReps(set.reps)
                                let badge = detailSetBadge(set: set, index: sIdx, palette: palette)
                                let isTopSet = (peakSetIdx == sIdx) && set.reps > 0

                                HStack(spacing: 10) {
                                    Text(badge.label)
                                        .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(badge.foreground)
                                        .frame(width: 26, height: 24)
                                        .background(badge.background, in: .rect(cornerRadius: 7, style: .continuous))
                                        .frame(width: 34, alignment: .center)

                                    if isTopSet {
                                        HStack(spacing: 3) {
                                            Image(systemName: "trophy.fill")
                                                .font(.system(size: 8.5, weight: .bold))
                                                .accessibilityHidden(true)
                                            Text("TOP")
                                                .font(TrackHitTypography.ui(size: 8.5, weight: .bold))
                                                .kerning(0.4)
                                        }
                                        .foregroundStyle(Color(hex: "#EAB308"))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Color(hex: "#EAB308").opacity(0.15), in: .capsule)
                                    }

                                    Spacer(minLength: 8)

                                    Text(w > 0 ? "\(Calculations.formatWeight(w, unit: displayUnit)) \(displayUnit.rawValue)" : "BW")
                                        .font(TrackHitTypography.ui(size: 13.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(w > 0 ? palette.chartAccentColor : palette.textMutedColor)
                                        .frame(width: 90, alignment: .trailing)

                                    Text(rStr)
                                        .font(TrackHitTypography.ui(size: 13.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.textColor)
                                        .frame(width: 48, alignment: .trailing)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .padding(10)
                        .background(palette.surface2Color, in: .rect(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private func peakSetIndex(for exercise: WorkoutExercise, workoutUnit: WeightUnit) -> Int? {
        let hasWeightedWorkingSet = exercise.sets.contains {
            $0.type != SetType.warmup.rawValue && $0.weight > 0 && $0.reps > 0
        }
        var bestIdx: Int?
        var bestWeight: Double = 0
        var bestReps: Double = 0
        for (idx, set) in exercise.sets.enumerated() where set.type != SetType.warmup.rawValue {
            guard set.reps > 0 else { continue }
            let w = Calculations.convertWeight(set.weight, from: workoutUnit, to: displayUnit)
            if hasWeightedWorkingSet {
                guard w > 0 else { continue }
                if w > bestWeight || (w == bestWeight && set.reps > bestReps) {
                    bestWeight = w
                    bestReps = set.reps
                    bestIdx = idx
                }
            } else {
                // Bodyweight-only exercise: award TOP badge to highest-rep working set
                if set.reps > bestReps {
                    bestReps = set.reps
                    bestIdx = idx
                }
            }
        }
        return bestIdx
    }

    private func detailSetBadge(set: WorkoutSet, index: Int, palette: ResolvedPalette) -> (label: String, foreground: Color, background: Color) {
        switch set.type {
        case SetType.warmup.rawValue:
            return ("W", Color(hex: "#E5A032"), Color(hex: "#E5A032").opacity(0.16))
        case SetType.drop.rawValue:
            return ("D", Color(hex: "#A87CE0"), Color(hex: "#A87CE0").opacity(0.16))
        case SetType.failure.rawValue:
            return ("F", palette.dangerColor, palette.dangerColor.opacity(0.16))
        default:
            return ("\(index + 1)", palette.textMutedColor, palette.surface3Color)
        }
    }
}
