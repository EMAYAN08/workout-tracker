import SFGiant
import SwiftUI
import TrackHitCore

struct WorkoutSummaryView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let workout: WorkoutSession
    let unit: WeightUnit
    let onClose: () -> Void

    @State private var shareItem: ShareItem?
    @State private var badgeAppeared = false
    @State private var showExportError = false

    private var stats: WorkoutSummaryStats {
        let exercises = workout.exercises
        if exercises.isEmpty {
            return WorkoutSummaryStats(isRest: true, totalSets: 0, totalVolume: 0, totalReps: 0, muscleGroups: [])
        }
        var setsCount = 0
        var volume = 0.0
        var reps = 0.0
        for ex in exercises {
            for s in ex.sets {
                if let completed = s.completedAt, completed != 0, s.type != SetType.warmup.rawValue {
                    setsCount += 1
                    volume += Calculations.convertWeight(s.weight, from: workout.unitSaved, to: unit) * s.reps
                    reps += (s.reps.isFinite && s.reps > 0) ? s.reps : 0
                }
            }
        }
        // Forgot-to-check fallback matching legacy WorkoutSummary.jsx
        if setsCount == 0 && exercises.contains(where: { !$0.sets.isEmpty }) {
            for ex in exercises {
                for s in ex.sets where s.type != SetType.warmup.rawValue {
                    setsCount += 1
                    volume += Calculations.convertWeight(s.weight, from: workout.unitSaved, to: unit) * s.reps
                    reps += (s.reps.isFinite && s.reps > 0) ? s.reps : 0
                }
            }
        }
        let groups = Array(Set(exercises.map { $0.muscleGroup.lowercased() })).sorted()
        return WorkoutSummaryStats(isRest: false, totalSets: setsCount, totalVolume: volume, totalReps: reps, muscleGroups: groups)
    }

    private var formattedDate: String {
        guard let date = workout.resolvedDate else { return "" }
        return date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let computedStats = stats

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            VStack(spacing: 0) {
                // Top bar
                TrackHitGlassGroup(spacing: 10) {
                    HStack {
                        Button {
                            HapticEngine.light()
                            onClose()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(palette.textColor)
                                .frame(width: 44, height: 44)
                                .contentShape(.circle)
                        }
                        .trackHitGlass(in: Circle(), interactive: true)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("summary.close")
                        .accessibilityLabel("Close summary")

                        Spacer()

                        Button {
                            shareSummary(stats: computedStats)
                        } label: {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .font(TrackHitTypography.ui(size: 14, weight: .semibold))
                                .foregroundStyle(palette.textColor)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 34)
                        }
                        .trackHitGlassButton(prominent: false)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("summary.share")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }

                GeometryReader { geo in
                    ScrollView {
                        VStack {
                            Spacer(minLength: 8)
                            WorkoutSummaryCardView(
                                workout: workout,
                                stats: computedStats,
                                unit: unit,
                                formattedDate: formattedDate,
                                badgeAppeared: badgeAppeared,
                                palette: palette,
                                isDark: isDark,
                                reduceMotion: reduceMotion
                            )
                            .padding(.horizontal, 16)
                            Spacer(minLength: 16)
                        }
                        .frame(minHeight: geo.size.height)
                    }
                    .scrollIndicators(.hidden)
                    .trackHitHideHardTopEdge()
                }

                // Bottom Done CTA
                Button {
                    HapticEngine.success()
                    onClose()
                } label: {
                    Text("Done")
                        .font(TrackHitTypography.ui(size: 17, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .trackHitConcentricFill(palette.accentColor, fallbackRadius: 18)
                        .shadow(
                            color: Color.black.opacity(isDark ? 0.36 : 0.18),
                            radius: 14,
                            x: 0,
                            y: 6
                        )
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.97))
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .accessibilityIdentifier("summary.done")
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
        }
        .alert("Unable to Share", isPresented: $showExportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Could not generate the workout summary image. Please try again.")
        }
        .onAppear {
            guard !reduceMotion else {
                badgeAppeared = true
                return
            }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                badgeAppeared = true
            }
        }
    }

    private func shareSummary(stats: WorkoutSummaryStats) {
        HapticEngine.light()
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exportView = WorkoutSummaryCardView(
            workout: workout,
            stats: stats,
            unit: unit,
            formattedDate: formattedDate,
            badgeAppeared: true,
            palette: palette,
            isDark: isDark,
            reduceMotion: true
        )
        .padding(20)
        .frame(width: 390)
        .background(palette.backgroundColor)
        if let url = ShareRenderer.renderPNG(view: exportView, scale: 3.0, fileName: "TrackHit-Workout.png") {
            shareItem = ShareItem(items: [url])
        } else {
            showExportError = true
        }
    }
}

private struct WorkoutSummaryStats {
    let isRest: Bool
    let totalSets: Int
    let totalVolume: Double
    let totalReps: Double
    let muscleGroups: [String]
}

private struct WorkoutSummaryCardView: View {
    let workout: WorkoutSession
    let stats: WorkoutSummaryStats
    let unit: WeightUnit
    let formattedDate: String
    let badgeAppeared: Bool
    let palette: ResolvedPalette
    let isDark: Bool
    let reduceMotion: Bool

    var body: some View {
        let volInt = Int(stats.totalVolume.rounded())
        let formattedVol = volInt.formatted(.number)
        let repsInt = Int(stats.totalReps.rounded())
        let formattedReps = repsInt.formatted(.number)
        let showRepsTile = volInt == 0 && repsInt > 0

        VStack(spacing: 22) {
            // Hero Trophy Medallion with Ambient Radial Glow
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                palette.accentColor.opacity(isDark ? 0.36 : 0.22),
                                palette.accentColor.opacity(0.0),
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: 68
                        )
                    )
                    .frame(width: 136, height: 136)

                Circle()
                    .fill(palette.accentColor.opacity(isDark ? 0.18 : 0.14))
                    .frame(width: 86, height: 86)
                    .overlay {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [palette.accentColor.opacity(0.8), palette.accentColor.opacity(0.15)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.4
                            )
                    }

                SFGiant(stats.isRest ? SFName(.moon.zzz.fill) : SFName(.podium.star.fill))
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(palette.accentColor)
                    .symbolEffect(.bounce, value: reduceMotion ? false : badgeAppeared)
            }
            .padding(.top, 2)
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(stats.isRest ? "Rest Day Logged" : "Workout Complete")
                    .font(TrackHitTypography.display(size: 30))
                    .kerning(-0.5)
                    .foregroundStyle(palette.textColor)
                    .accessibilityAddTraits(.isHeader)
                Text(workout.routineName ?? (stats.isRest ? "Active Recovery" : "Workout"))
                    .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
                if workout.autoFinished == true {
                    Text("Auto-finished after 2h 30m")
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSubtleColor)
                }
            }

            if stats.isRest {
                Text("Recovery builds strength. Your consistency map stays honest.")
                    .font(TrackHitTypography.ui(size: 15))
                    .foregroundStyle(palette.textMutedColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            } else {
                // 3 Frosted Telemetry Stat Cards
                HStack(spacing: 10) {
                    SummaryStatTile(
                        title: "TIME",
                        value: Calculations.formatDuration(workout.duration),
                        icon: SFName(.stopwatch.fill),
                        palette: palette,
                        isDark: isDark
                    )
                    SummaryStatTile(
                        title: "SETS",
                        value: "\(stats.totalSets)",
                        icon: SFName(.flame.fill),
                        palette: palette,
                        isDark: isDark
                    )
                    if showRepsTile {
                        SummaryStatTile(
                            title: "REPS",
                            value: formattedReps,
                            subtitle: "bodyweight",
                            icon: SFName(.arrow.trianglehead._2.clockwise),
                            palette: palette,
                            isDark: isDark
                        )
                    } else {
                        SummaryStatTile(
                            title: "VOLUME",
                            value: formattedVol,
                            subtitle: unit.rawValue,
                            icon: unit == .lbs ? SFName(.scalemass.pounds.fill) : SFName(.scalemass.kilograms.fill),
                            palette: palette,
                            isDark: isDark
                        )
                    }
                }

                if !stats.muscleGroups.isEmpty {
                    VStack(spacing: 10) {
                        Text("TARGETED MUSCLES")
                            .font(TrackHitTypography.label())
                            .kerning(1.0)
                            .foregroundStyle(palette.textSubtleColor)

                        FlowWrapLayout(spacing: 6, alignment: .center) {
                            ForEach(stats.muscleGroups, id: \.self) { group in
                                MuscleTagPill(group: group, isDark: isDark)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            Divider().overlay(palette.borderColor)

            // Footer
            HStack {
                HStack(spacing: 7) {
                    Image(decorative: "BrandIconLight")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 18, height: 18)
                        .clipShape(.rect(cornerRadius: 4.5))
                    Text("TRACKHIT")
                        .font(TrackHitTypography.brand(size: 14))
                        .kerning(2.5)
                        .foregroundStyle(palette.textSubtleColor)
                }
                Spacer()
                Text(formattedDate)
                    .font(TrackHitTypography.ui(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSubtleColor)
            }
        }
        .padding(24)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 28)
    }
}

private struct SummaryStatTile: View {
    let title: String
    let value: String
    var subtitle: String? = nil
    let icon: SFName
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        VStack(spacing: 6) {
            SFGiant(icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.accentColor)
                .accessibilityHidden(true)
            AnimatedStatNumber(
                text: value,
                font: TrackHitTypography.kpi(size: 22),
                color: palette.textColor,
                monospaced: false
            )
            Text(subtitle.map { "\(title) (\($0.uppercased()))" } ?? title)
                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                .kerning(0.6)
                .foregroundStyle(palette.textSubtleColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16, elevated: true)
    }
}
