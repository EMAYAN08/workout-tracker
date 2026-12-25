import SwiftUI
import TrackHitCore

struct DashboardView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int
    var onOpenSettings: (() -> Void)? = nil

    private var summary: (workouts: Int, volume: Double, streaks: StreakStats) {
        let history = workoutStore.shownHistory
        let nonRest = history.filter { !$0.isRestDay }
        let totalVol = nonRest.reduce(0.0) { acc, wk in
            let wkVol = wk.exercises.reduce(0.0) { $0 + Calculations.calculateVolume(sets: $1.sets) }
            return acc + Calculations.convertWeight(wkVol, from: wk.unitSaved, to: workoutStore.unit)
        }
        return (nonRest.count, totalVol, workoutStore.getStreaks())
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let stats = summary

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        Color.clear.frame(height: 1).id("dashboard.top")

                        if workoutStore.useMock {
                            Button {
                                onOpenSettings?()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(palette.accentColor)
                                    Text("Demo data — toggle off in Settings.")
                                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                        .foregroundStyle(palette.textMutedColor)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(palette.textSubtleColor)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .frame(minHeight: 36)
                                .background(Capsule().fill(palette.surfaceColor))
                                .overlay(Capsule().strokeBorder(palette.borderColor, lineWidth: 0.6))
                            }
                            .buttonStyle(.plain)
                        }

                        // Interactive 2x2 Editorial KPI Grid (tap any card to flip for metric details)
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                            spacing: 12
                        ) {
                            FlippableKPICard(
                                title: "WORKOUTS",
                                value: "\(stats.workouts)",
                                subtitle: nil,
                                icon: "flame.fill",
                                description: "Total completed training sessions logged. Rest days are excluded.",
                                palette: palette,
                                isDark: isDark
                            )
                            FlippableKPICard(
                                title: "TOTAL VOLUME",
                                value: formatCompactVolume(stats.volume),
                                subtitle: workoutStore.unit.rawValue,
                                icon: "scalemass.fill",
                                description: "Cumulative weight × reps lifted across all completed sets in \(workoutStore.unit.rawValue).",
                                palette: palette,
                                isDark: isDark
                            )
                            FlippableKPICard(
                                title: "CURRENT STREAK",
                                value: "\(stats.streaks.current)d",
                                subtitle: nil,
                                icon: "bolt.fill",
                                description: "Consecutive active days up to today. Logged rest days protect your streak.",
                                palette: palette,
                                isDark: isDark
                            )
                            FlippableKPICard(
                                title: "BEST STREAK",
                                value: "\(stats.streaks.best)d",
                                subtitle: nil,
                                icon: "trophy.fill",
                                description: "Your longest unbroken chain of training and recovery days on record.",
                                palette: palette,
                                isDark: isDark
                            )
                        }

                        // Consistency Map
                        ConsistencyMapCard()

                        // Strength Radar Heatmap
                        StrengthRadarCard()
                            .accessibilityIdentifier("dashboard.strengthChart")

                        // Unified Exercise Progression (Est. 1RM / Max Weight / Volume)
                        ProgressionChartCard()
                            .accessibilityIdentifier("dashboard.progressionChart")

                        // Workout Duration Bars
                        WorkoutDurationChartCard()
                            .accessibilityIdentifier("dashboard.durationChart")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 64)
                    .padding(.bottom, 128)
                }
                .scrollIndicators(.hidden)
                .trackHitHideHardTopEdge()
                .trackHitSoftBottomEdge()
                .trackHitReportScrollOffset()
                .accessibilityIdentifier("dashboard.scroll")
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("dashboard.top", anchor: .top)
                    }
                }
            }

            SoftBottomBlur(tint: palette.backgroundColor)
        }
        .navigationTitle("Profile")
        .trackHitPinnedHeading("Profile", palette: palette)
    }

    private func formatCompactVolume(_ value: Double) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", value / 1_000_000.0)
        }
        if value >= 10_000 {
            return String(format: "%.1fK", value / 1000.0)
        }
        let rounded = Int(value.rounded())
        return NumberFormatter.localizedString(from: NSNumber(value: rounded), number: .decimal)
    }
}

// MARK: - Interactive 3D Flippable KPI Card

private struct CardFlipFaceModifier: ViewModifier, Animatable {
    var angle: Double
    let isBack: Bool

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let isVisible = isBack ? (angle >= 90) : (angle < 90)
        let displayAngle = isBack ? (angle - 180) : angle
        content
            .opacity(isVisible ? 1 : 0)
            .rotation3DEffect(
                .degrees(displayAngle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.45
            )
    }
}

private struct FlippableKPICard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: String
    let value: String
    let subtitle: String?
    let icon: String
    let description: String
    let palette: ResolvedPalette
    let isDark: Bool

    @State private var isFlipped = false

    private let cardHeight: CGFloat = 104

    var body: some View {
        Button {
            if isFlipped {
                HapticEngine.light()
            } else {
                HapticEngine.medium()
            }
            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isFlipped.toggle()
                }
            } else {
                withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                    isFlipped.toggle()
                }
            }
        } label: {
            ZStack {
                if reduceMotion {
                    frontFace
                        .opacity(isFlipped ? 0 : 1)
                        .accessibilityHidden(isFlipped)

                    backFace
                        .opacity(isFlipped ? 1 : 0)
                        .accessibilityHidden(!isFlipped)
                } else {
                    frontFace
                        .modifier(CardFlipFaceModifier(angle: isFlipped ? 180 : 0, isBack: false))
                        .accessibilityHidden(isFlipped)

                    backFace
                        .modifier(CardFlipFaceModifier(angle: isFlipped ? 180 : 0, isBack: true))
                        .accessibilityHidden(!isFlipped)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.96))
        .accessibilityLabel(isFlipped ? "\(title). \(description)" : "\(title), \(value) \(subtitle ?? "")")
        .accessibilityHint(isFlipped ? "Double tap to show value" : "Double tap to flip for description")
    }

    private var frontFace: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(palette.accentSoftFillColor))

                Text(title)
                    .font(TrackHitTypography.ui(size: 10, weight: .bold))
                    .kerning(0.7)
                    .foregroundStyle(palette.textSubtleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)

            HStack(alignment: .lastTextBaseline, spacing: 4) {
                AnimatedStatNumber(
                    text: value,
                    font: TrackHitTypography.kpi(size: 28),
                    color: palette.textColor,
                    monospaced: false
                )
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight, alignment: .leading)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private var backFace: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(palette.accentSoftFillColor))

                Text(title)
                    .font(TrackHitTypography.ui(size: 9.5, weight: .bold))
                    .kerning(0.7)
                    .foregroundStyle(palette.accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 2)

                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.textSubtleColor)
            }

            Text(description)
                .font(TrackHitTypography.ui(size: 11.5, weight: .medium))
                .foregroundStyle(palette.textMutedColor)
                .lineSpacing(1.5)
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(palette.accentColor.opacity(isDark ? 0.08 : 0.05))
        )
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }
}
