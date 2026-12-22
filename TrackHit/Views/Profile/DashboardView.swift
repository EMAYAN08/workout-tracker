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

                        HStack(alignment: .center) {
                            Text("Profile")
                                .font(TrackHitTypography.display(size: 32))
                                .kerning(-0.6)
                                .foregroundStyle(palette.textColor)
                            Spacer()
                        }
                        .padding(.top, 2)

                        if workoutStore.useMock {
                            Button {
                                onOpenSettings?()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(palette.accentColor)
                                    Text("Demo data — toggle off in Settings.")
                                        .font(.system(size: 12, weight: .medium))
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

                        // Clean 2x2 Editorial KPI Grid (no redundant (i) icons)
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                            spacing: 12
                        ) {
                            kpiCard(
                                title: "WORKOUTS",
                                value: "\(stats.workouts)",
                                icon: "flame.fill",
                                palette: palette,
                                isDark: isDark
                            )
                            kpiCard(
                                title: "TOTAL VOLUME",
                                value: formatCompactVolume(stats.volume),
                                subtitle: workoutStore.unit.rawValue,
                                icon: "scalemass.fill",
                                palette: palette,
                                isDark: isDark
                            )
                            kpiCard(
                                title: "CURRENT STREAK",
                                value: "\(stats.streaks.current)d",
                                icon: "bolt.fill",
                                palette: palette,
                                isDark: isDark
                            )
                            kpiCard(
                                title: "BEST STREAK",
                                value: "\(stats.streaks.best)d",
                                icon: "trophy.fill",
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
                    .padding(.top, 6)
                    .padding(.bottom, 128)
                }
                .scrollIndicators(.hidden)
                .overlay(alignment: .top) {
                    ScrollEdgeFadeOverlay(edge: .top, color: palette.backgroundColor, height: 14)
                        .ignoresSafeArea(edges: .top)
                }
                .overlay(alignment: .bottom) {
                    ScrollEdgeFadeOverlay(edge: .bottom, color: palette.backgroundColor, height: 48)
                        .ignoresSafeArea(edges: .bottom)
                }
                .accessibilityIdentifier("dashboard.scroll")
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("dashboard.top", anchor: .top)
                    }
                }
            }
        }
        .navigationTitle("Profile")
        .toolbar(.hidden, for: .navigationBar)
    }

    private func kpiCard(
        title: String,
        value: String,
        subtitle: String? = nil,
        icon: String,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.accentColor)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(palette.accentSoftFillColor))

                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .default))
                    .kerning(0.7)
                    .foregroundStyle(palette.textSubtleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack(alignment: .lastTextBaseline, spacing: 4) {
                AnimatedStatNumber(
                    text: value,
                    font: TrackHitTypography.kpi(size: 28),
                    color: palette.textColor,
                    monospaced: false
                )
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.textMutedColor)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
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
