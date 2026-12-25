import SwiftUI
import TrackHitCore

struct WorkoutSummaryView: View {
    @Environment(ThemeStore.self) private var themeStore
    let workout: WorkoutSession
    let unit: WeightUnit
    let onClose: () -> Void

    @State private var shareItem: ShareItem?
    @State private var badgeAppeared = false

    private var stats: (isRest: Bool, totalSets: Int, totalVolume: Double, totalReps: Double, muscleGroups: [String]) {
        let exercises = workout.exercises
        if exercises.isEmpty {
            return (true, 0, 0, 0, [])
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
        return (false, setsCount, volume, reps, groups)
    }

    private static let summaryDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d, yyyy"
        return f
    }()

    private var formattedDate: String {
        guard let date = workout.resolvedDate else { return "" }
        return Self.summaryDateFormatter.string(from: date)
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            VStack(spacing: 0) {
                // Top bar
                HStack {
                    Button {
                        HapticEngine.light()
                        onClose()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.textColor)
                            .frame(width: 42, height: 42)
                            .contentShape(Circle())
                    }
                    .trackHitGlass(in: Circle(), interactive: true)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("summary.close")
                    .accessibilityLabel("Close summary")

                    Spacer()

                    Button {
                        shareSummary()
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

                GeometryReader { geo in
                    ScrollView(showsIndicators: false) {
                        VStack {
                            Spacer(minLength: 8)
                            summaryCard(palette: palette, isDark: isDark)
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
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(palette.accentColor)
                        )
                        .shadow(
                            color: palette.accentColor.opacity(isDark ? 0.34 : 0.22),
                            radius: 14,
                            x: 0,
                            y: 6
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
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
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                badgeAppeared = true
            }
        }
    }

    private func summaryCard(palette: ResolvedPalette, isDark: Bool) -> some View {
        let s = stats
        let volInt = Int(s.totalVolume.rounded())
        let formattedVol = NumberFormatter.localizedString(from: NSNumber(value: volInt), number: .decimal)
        let repsInt = Int(s.totalReps.rounded())
        let formattedReps = NumberFormatter.localizedString(from: NSNumber(value: repsInt), number: .decimal)
        let showRepsTile = volInt == 0 && repsInt > 0

        return VStack(spacing: 22) {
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
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [palette.accentColor.opacity(0.8), palette.accentColor.opacity(0.15)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.4
                            )
                    )

                Image(systemName: s.isRest ? "moon.zzz.fill" : "trophy.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(palette.accentColor)
                    .symbolEffect(.bounce, value: badgeAppeared)
            }
            .padding(.top, 2)

            VStack(spacing: 6) {
                Text(s.isRest ? "Rest Day Logged" : "Workout Complete")
                    .font(TrackHitTypography.display(size: 30))
                    .kerning(-0.5)
                    .foregroundStyle(palette.textColor)
                Text(workout.routineName ?? (s.isRest ? "Active Recovery" : "Workout"))
                    .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
                if workout.autoFinished == true {
                    Text("Auto-finished after 2h 30m")
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSubtleColor)
                }
            }

            if s.isRest {
                Text("Recovery builds strength. Your consistency map stays honest.")
                    .font(TrackHitTypography.ui(size: 15))
                    .foregroundStyle(palette.textMutedColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            } else {
                // 3 Frosted Telemetry Stat Cards
                HStack(spacing: 10) {
                    statTile(
                        title: "TIME",
                        value: Calculations.formatDuration(workout.duration),
                        icon: "clock.fill",
                        palette: palette,
                        isDark: isDark
                    )
                    statTile(
                        title: "SETS",
                        value: "\(s.totalSets)",
                        icon: "flame.fill",
                        palette: palette,
                        isDark: isDark
                    )
                    if showRepsTile {
                        statTile(
                            title: "REPS",
                            value: formattedReps,
                            subtitle: "bodyweight",
                            icon: "repeat",
                            palette: palette,
                            isDark: isDark
                        )
                    } else {
                        statTile(
                            title: "VOLUME",
                            value: formattedVol,
                            subtitle: unit.rawValue,
                            icon: "scalemass.fill",
                            palette: palette,
                            isDark: isDark
                        )
                    }
                }

                if !s.muscleGroups.isEmpty {
                    VStack(spacing: 10) {
                        Text("TARGETED MUSCLES")
                            .font(TrackHitTypography.label())
                            .kerning(1.0)
                            .foregroundStyle(palette.textSubtleColor)

                        FlowWrapLayout(spacing: 6, alignment: .center) {
                            ForEach(s.muscleGroups, id: \.self) { group in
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
                    Image(isDark ? "BrandIconDark" : "BrandIconLight")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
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

    private func statTile(
        title: String,
        value: String,
        subtitle: String? = nil,
        icon: String,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.accentColor)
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

    private func shareSummary() {
        HapticEngine.light()
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let exportView = summaryCard(palette: palette, isDark: isDark)
            .padding(20)
            .frame(width: 390)
            .background(palette.backgroundColor)
        if let url = ShareRenderer.renderPNG(view: exportView, scale: 3.0, fileName: "TrackHit-Workout.png") {
            shareItem = ShareItem(items: [url])
        }
    }
}
