import SwiftUI
import TrackHitCore

struct DashboardView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int
    var onOpenSettings: (() -> Void)? = nil

    @State private var expandedStat: String?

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
                ScrollView {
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

                        // 2x2 KPI Grid
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                            spacing: 12
                        ) {
                            kpiCard(
                                id: "workouts",
                                title: "TOTAL WORKOUTS",
                                value: "\(stats.workouts)",
                                icon: "flame.fill",
                                note: "All logged lifting sessions excluding rest days.",
                                palette: palette,
                                isDark: isDark
                            )
                            kpiCard(
                                id: "volume",
                                title: "TOTAL VOLUME",
                                value: formatCompactVolume(stats.volume),
                                subtitle: workoutStore.unit.rawValue,
                                icon: "scalemass.fill",
                                note: "Cumulative weight × reps across all logged sets.",
                                palette: palette,
                                isDark: isDark
                            )
                            kpiCard(
                                id: "current",
                                title: "CURRENT STREAK",
                                value: "\(stats.streaks.current)d",
                                icon: "bolt.fill",
                                note: "Consecutive days logged ending today or yesterday.",
                                palette: palette,
                                isDark: isDark
                            )
                            kpiCard(
                                id: "best",
                                title: "BEST STREAK",
                                value: "\(stats.streaks.best)d",
                                icon: "trophy.fill",
                                note: "Your longest uninterrupted run of logged days.",
                                palette: palette,
                                isDark: isDark
                            )
                        }

                        // Consistency Map
                        ConsistencyMapCard()

                        // Strength Radar Heatmap
                        StrengthRadarCard()
                            .accessibilityIdentifier("dashboard.strengthChart")

                        // Exercise Progression (Est. 1RM / Volume)
                        ProgressionChartCard()
                            .accessibilityIdentifier("dashboard.progressionChart")

                        // Max Weight Progression
                        MaxWeightChartCard()
                            .accessibilityIdentifier("dashboard.maxWeightChart")

                        // Workout Duration Bars
                        WorkoutDurationChartCard()
                            .accessibilityIdentifier("dashboard.durationChart")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 108)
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
    }

    private func kpiCard(
        id: String,
        title: String,
        value: String,
        subtitle: String? = nil,
        icon: String,
        note: String,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let isExpanded = expandedStat == id
        return Button {
            HapticEngine.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                expandedStat = isExpanded ? nil : id
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.accentColor)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "info.circle")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textSubtleColor)
                }

                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    AnimatedStatNumber(text: value, font: TrackHitTypography.kpi(size: 26), color: palette.textColor)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.textMutedColor)
                    }
                }

                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .kerning(0.7)
                    .foregroundStyle(palette.textSubtleColor)

                if isExpanded {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(palette.textMutedColor)
                        .multilineTextAlignment(.leading)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 18)
        }
        .buttonStyle(.plain)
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
