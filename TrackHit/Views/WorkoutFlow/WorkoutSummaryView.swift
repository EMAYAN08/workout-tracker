import SwiftUI
import TrackHitCore

struct WorkoutSummaryView: View {
    @Environment(ThemeStore.self) private var themeStore
    let workout: WorkoutSession
    let unit: WeightUnit
    let onClose: () -> Void

    @State private var shareItem: ShareItem?

    private var stats: (isRest: Bool, totalSets: Int, totalVolume: Double, muscleGroups: [String]) {
        let exercises = workout.exercises
        if exercises.isEmpty {
            return (true, 0, 0, [])
        }
        var setsCount = 0
        var volume = 0.0
        for ex in exercises {
            for s in ex.sets {
                if let completed = s.completedAt, completed != 0, s.type != SetType.warmup.rawValue {
                    setsCount += 1
                    volume += Calculations.convertWeight(s.weight, from: workout.unitSaved, to: unit) * s.reps
                }
            }
        }
        // Forgot-to-check fallback matching legacy WorkoutSummary.jsx
        if setsCount == 0 && exercises.contains(where: { !$0.sets.isEmpty }) {
            for ex in exercises {
                for s in ex.sets where s.type != SetType.warmup.rawValue {
                    setsCount += 1
                    volume += Calculations.convertWeight(s.weight, from: workout.unitSaved, to: unit) * s.reps
                }
            }
        }
        let groups = Array(Set(exercises.map { $0.muscleGroup.lowercased() })).sorted()
        return (false, setsCount, volume, groups)
    }

    private var formattedDate: String {
        guard let date = workout.resolvedDate else { return "" }
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d, yyyy"
        return f.string(from: date)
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
                            .frame(width: 44, height: 44)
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
                            .font(.system(size: 14, weight: .semibold))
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
                    ScrollView {
                        VStack {
                            Spacer(minLength: 8)
                            summaryCard(palette: palette, isDark: isDark)
                                .padding(.horizontal, 16)
                            Spacer(minLength: 16)
                        }
                        .frame(minHeight: geo.size.height)
                    }
                }

                // Bottom Done CTA
                Button {
                    HapticEngine.success()
                    onClose()
                } label: {
                    Text("Done")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                .buttonBorderShape(.roundedRectangle(radius: 18))
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .accessibilityIdentifier("summary.done")
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
        }
    }

    private func summaryCard(palette: ResolvedPalette, isDark: Bool) -> some View {
        let s = stats
        let volInt = Int(s.totalVolume.rounded())
        let formattedVol = NumberFormatter.localizedString(from: NSNumber(value: volInt), number: .decimal)

        return VStack(spacing: 22) {
            // Hero icon
            ZStack {
                Circle()
                    .fill(palette.accentColor.opacity(0.18))
                    .frame(width: 84, height: 84)
                Image(systemName: s.isRest ? "moon.zzz.fill" : "checkmark.seal.fill")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(palette.accentColor)
            }
            .padding(.top, 6)

            VStack(spacing: 6) {
                Text(s.isRest ? "Rest Day Logged" : "Workout Complete")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(palette.textColor)
                Text(workout.routineName ?? (s.isRest ? "Active Recovery" : "Workout"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
                if workout.autoFinished == true {
                    Text("Auto-finished after 2h 30m")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSubtleColor)
                }
            }

            if s.isRest {
                Text("Recovery builds strength. Your consistency map stays honest.")
                    .font(.subheadline)
                    .foregroundStyle(palette.textMutedColor)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            } else {
                // 3 Telemetry Stat Cards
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
                    statTile(
                        title: "VOLUME",
                        value: formattedVol,
                        subtitle: unit.rawValue,
                        icon: "scalemass.fill",
                        palette: palette,
                        isDark: isDark
                    )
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
                Text("TRACKHIT")
                    .font(TrackHitTypography.brand(size: 14))
                    .kerning(2.5)
                    .foregroundStyle(palette.textSubtleColor)
                Spacer()
                Text(formattedDate)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSubtleColor)
            }
        }
        .padding(24)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 26)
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
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.accentColor)
            AnimatedStatNumber(text: value, font: TrackHitTypography.kpi(size: 20), color: palette.textColor)
            Text(subtitle.map { "\(title) (\($0.uppercased()))" } ?? title)
                .font(.system(size: 9, weight: .bold, design: .rounded))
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
