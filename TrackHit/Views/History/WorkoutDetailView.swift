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

    private var displayDate: String {
        guard let date = DateParsing.parseDate(dateKey) else { return dateKey }
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d, yyyy"
        return f.string(from: date)
    }

    private var dayStats: (minutes: Int, volume: Int, exercises: Int) {
        let totalSecs = dayWorkouts.reduce(0) { $0 + $1.duration }
        let totalVol = dayWorkouts.reduce(0.0) { acc, wk in
            let wkVol = wk.exercises.reduce(0.0) { $0 + Calculations.calculateVolume(sets: $1.sets) }
            return acc + Calculations.convertWeight(wkVol, from: wk.unitSaved, to: workoutStore.unit)
        }
        let exCount = dayWorkouts.reduce(0) { $0 + $1.exercises.count }
        return (Int((Double(totalSecs) / 60.0).rounded()), Int(totalVol.rounded()), exCount)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollView {
                detailContent(palette: palette, isDark: isDark)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 100)
            }
        }
        .navigationTitle(displayDate)
        .navigationBarTitleDisplayMode(.inline)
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
        let formattedVol = NumberFormatter.localizedString(from: NSNumber(value: stats.volume), number: .decimal)

        return VStack(alignment: .leading, spacing: 16) {
            // Day KPI Strip
            HStack(spacing: 10) {
                kpiTile(value: "\(stats.minutes)m", label: "DURATION", palette: palette, isDark: isDark)
                kpiTile(value: formattedVol, label: workoutStore.unit.rawValue.uppercased(), palette: palette, isDark: isDark)
                kpiTile(value: "\(stats.exercises)", label: "EXERCISES", palette: palette, isDark: isDark)
            }

            if dayWorkouts.isEmpty {
                Text("No workouts logged for this day.")
                    .font(.subheadline)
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
            AnimatedStatNumber(text: value, font: TrackHitTypography.kpi(size: 20), color: palette.textColor)
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .kerning(0.7)
                .foregroundStyle(palette.textSubtleColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16)
    }

    private func sessionCard(workout: WorkoutSession, index: Int, palette: ResolvedPalette, isDark: Bool) -> some View {
        let timeStr: String = {
            guard let date = DateParsing.parseDate(workout.startTime) ?? workout.resolvedDate else { return "Completed" }
            let f = DateFormatter()
            f.dateFormat = "h:mm a"
            return f.string(from: date)
        }()

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.isRestDay ? "Rest Day" : (workout.routineName ?? "Workout \(index + 1)"))
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(palette.textColor)
                    Text(timeStr)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textMutedColor)
                }
                Spacer()
                if !workout.isRestDay {
                    Text(Calculations.formatDuration(workout.duration))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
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
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textColor)
                        Text("Rest day logged so your consistency map stays honest.")
                            .font(.caption)
                            .foregroundStyle(palette.textMutedColor)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface2Color))
            } else {
                ForEach(workout.exercises) { exercise in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(exercise.name)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(palette.textColor)
                            Spacer()
                            MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                        }

                        VStack(spacing: 4) {
                            HStack {
                                Text("SET").frame(width: 34, alignment: .leading)
                                Text("TYPE").frame(width: 68, alignment: .leading)
                                Text("WEIGHT").frame(maxWidth: .infinity, alignment: .leading)
                                Text("REPS").frame(width: 48, alignment: .trailing)
                            }
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .kerning(0.6)
                            .foregroundStyle(palette.textSubtleColor)

                            Divider().overlay(palette.borderColor)

                            ForEach(Array(exercise.sets.enumerated()), id: \.offset) { sIdx, set in
                                let w = Calculations.convertWeight(set.weight, from: workout.unitSaved, to: workoutStore.unit)
                                let rStr = set.reps.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(set.reps))" : "\(set.reps)"
                                HStack {
                                    Text("\(sIdx + 1)")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.textMutedColor)
                                        .frame(width: 34, alignment: .leading)
                                    Text(set.type)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(palette.textSubtleColor)
                                        .frame(width: 68, alignment: .leading)
                                    Text("\(Calculations.formatWeight(w, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.chartAccentColor)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(rStr)
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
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
                    .font(.caption.weight(.semibold))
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
