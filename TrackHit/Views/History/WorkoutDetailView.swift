import SwiftUI
import TrackHitCore

struct WorkoutDetailView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let dateKey: String

    @State private var shareItem: ShareItem?

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = 2
        return cal
    }

    private var dayWorkouts: [WorkoutSession] {
        let cal = calendar
        return workoutStore.shownHistory.filter { wk in
            guard let date = wk.resolvedDate else { return false }
            return WidgetSnapshotBuilder.dayKey(for: date, calendar: cal) == dateKey
        }
    }

    private static let fullDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d, yyyy"
        return f
    }()

    private static let compactDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy"
        return f
    }()

    private static let fullTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    private static let shortTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm"
        return f
    }()

    private var displayDate: String {
        guard let date = DateParsing.parseDate(dateKey) else { return dateKey }
        return Self.fullDateFormatter.string(from: date)
    }

    private var compactDisplayDate: String {
        guard let date = DateParsing.parseDate(dateKey) else { return dateKey }
        return Self.compactDateFormatter.string(from: date)
    }

    private var dayStats: (minutes: Int, volume: Int, totalReps: Int, exercises: Int) {
        let totalSecs = dayWorkouts.reduce(0) { $0 + $1.duration }
        let totalVol = dayWorkouts.reduce(0.0) { acc, wk in
            let wkVol = wk.exercises.reduce(0.0) { $0 + Calculations.calculateVolume(sets: $1.sets) }
            return acc + Calculations.convertWeight(wkVol, from: wk.unitSaved, to: workoutStore.unit)
        }
        let totalReps = dayWorkouts.reduce(0.0) { acc, wk in
            acc + wk.exercises.reduce(0.0) { $0 + Calculations.calculateTotalReps(sets: $1.sets) }
        }
        let exCount = dayWorkouts.reduce(0) { $0 + $1.exercises.count }
        return (Int((Double(totalSecs) / 60.0).rounded()), Int(totalVol.rounded()), Int(totalReps.rounded()), exCount)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollView(showsIndicators: false) {
                detailContent(palette: palette, isDark: isDark)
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
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        sharePNG()
                    } label: {
                        Label("Share Image (PNG)", systemImage: "photo")
                    }
                    Button {
                        sharePDF()
                    } label: {
                        Label("Export PDF", systemImage: "doc.richtext")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                }
                .accessibilityIdentifier("workoutDetail.share")
                .accessibilityLabel("Share workout day")
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
        }
    }

    private func detailContent(palette: ResolvedPalette, isDark: Bool) -> some View {
        let stats = dayStats
        let showRepsKPI = stats.volume == 0 && stats.totalReps > 0
        let middleValue = showRepsKPI ? stats.totalReps : stats.volume
        let formattedMiddle = NumberFormatter.localizedString(from: NSNumber(value: middleValue), number: .decimal)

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

            if dayWorkouts.isEmpty {
                Text("No workouts logged for this day.")
                    .font(TrackHitTypography.ui(size: 15))
                    .foregroundStyle(palette.textMutedColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
            } else {
                ForEach(Array(dayWorkouts.enumerated()), id: \.element.id) { idx, workout in
                    sessionCard(workout: workout, index: idx, palette: palette, isDark: isDark)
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

    private func sessionCard(workout: WorkoutSession, index: Int, palette: ResolvedPalette, isDark: Bool) -> some View {
        let timeStr: String = {
            guard let start = DateParsing.parseDate(workout.startTime) ?? workout.resolvedDate else { return "Completed" }
            if workout.isRestDay || workout.duration <= 0 {
                return Self.fullTimeFormatter.string(from: start)
            }
            let end = DateParsing.parseDate(workout.endTime) ?? start.addingTimeInterval(TimeInterval(workout.duration))
            let startCal = Calendar.current
            let sameHalf = startCal.component(.hour, from: start) / 12 == startCal.component(.hour, from: end) / 12
            if sameHalf {
                return "\(Self.shortTimeFormatter.string(from: start)) – \(Self.fullTimeFormatter.string(from: end))"
            }
            return "\(Self.fullTimeFormatter.string(from: start)) – \(Self.fullTimeFormatter.string(from: end))"
        }()

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.isRestDay ? "Rest Day" : (workout.routineName ?? "Workout \(index + 1)"))
                        .font(TrackHitTypography.cardTitle(size: 20))
                        .kerning(-0.2)
                        .foregroundStyle(palette.textColor)
                    Text(timeStr)
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }
                Spacer()
                if !workout.isRestDay && workout.exercises.count > 0 {
                    Text("\(workout.exercises.count) \(workout.exercises.count == 1 ? "exercise" : "exercises")")
                        .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.accentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.accentSoftFillColor))
                }
            }

            if workout.isRestDay {
                HStack(spacing: 12) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(palette.accentColor)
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
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface2Color))
            } else {
                ForEach(workout.exercises) { exercise in
                    let peakSetIdx = peakSetIndex(for: exercise, workoutUnit: workout.unitSaved)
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

                            ForEach(Array(exercise.sets.enumerated()), id: \.offset) { sIdx, set in
                                let w = Calculations.convertWeight(set.weight, from: workout.unitSaved, to: workoutStore.unit)
                                let rStr = Calculations.formatReps(set.reps)
                                let badge = detailSetBadge(set: set, index: sIdx, palette: palette)
                                let isTopSet = (peakSetIdx == sIdx) && set.reps > 0

                                HStack(spacing: 10) {
                                    Text(badge.label)
                                        .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(badge.foreground)
                                        .frame(width: 26, height: 24)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(badge.background)
                                        )
                                        .frame(width: 34, alignment: .center)

                                    if isTopSet {
                                        HStack(spacing: 3) {
                                            Image(systemName: "trophy.fill")
                                                .font(.system(size: 8.5, weight: .bold))
                                            Text("TOP")
                                                .font(TrackHitTypography.ui(size: 8.5, weight: .bold))
                                                .kerning(0.4)
                                        }
                                        .foregroundStyle(Color(hex: "#EAB308"))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(Color(hex: "#EAB308").opacity(0.15)))
                                    }

                                    Spacer(minLength: 8)

                                    Text(w > 0 ? "\(Calculations.formatWeight(w, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)" : "BW")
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
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.surface2Color))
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
            let w = Calculations.convertWeight(set.weight, from: workoutUnit, to: workoutStore.unit)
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

    private func sharePNG() {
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
            detailContent(palette: palette, isDark: isDark)
        }
        .padding(20)
        .frame(width: 390)
        .background(palette.backgroundColor)

        if let url = ShareRenderer.renderPNG(view: exportView, scale: 3.0, fileName: "TrackHit-\(dateKey).png") {
            shareItem = ShareItem(items: [url])
        }
    }

    private func sharePDF() {
        HapticEngine.light()
        if let url = ShareRenderer.renderWorkoutDayPDF(
            dateKey: dateKey,
            workouts: dayWorkouts,
            unit: workoutStore.unit,
            palette: themeStore.palette,
            isDark: themeStore.isDark
        ) {
            shareItem = ShareItem(items: [url])
        }
    }
}
