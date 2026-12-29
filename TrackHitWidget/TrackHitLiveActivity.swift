import ActivityKit
import SwiftUI
import WidgetKit

// MARK: - Lock Screen

struct TrackHitLockScreenView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let context: ActivityViewContext<TrackHitWorkoutAttributes>

    var body: some View {
        let state = context.state
        let phase = state.phase(isStale: context.isStale)

        VStack(spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: phase.symbol)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(phase.accent.opacity(isLuminanceReduced ? 0.7 : 1.0))
                        .accessibilityHidden(true)
                    Text(context.attributes.workoutName)
                        .font(WidgetFonts.display(size: 13))
                        .foregroundStyle(Color.white.opacity(isLuminanceReduced ? 0.65 : 0.88))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                LiveWorkoutClock(state: state)
            }

            LiveTelemetryPill(state: state, phase: phase)
            LiveExerciseRow(state: state, phase: phase, workoutId: context.attributes.workoutId)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background {
            ZStack {
                (isLuminanceReduced
                    ? Color(red: 0.05, green: 0.05, blue: 0.06)
                    : Color(red: 0.08, green: 0.085, blue: 0.10))
                LinearGradient(
                    colors: [
                        phase.accent.opacity(isLuminanceReduced ? 0.04 : 0.12),
                        Color.clear,
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .overlay {
            ContainerRelativeShape()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isLuminanceReduced ? 0.10 : 0.20),
                            phase.accent.opacity(isLuminanceReduced ? 0.16 : 0.36),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.6
                )
        }
        .widgetURL(URL(string: "trackit://"))
    }
}

// MARK: - Live Activity Widget

struct TrackHitWorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrackHitWorkoutAttributes.self) { context in
            let phase = context.state.phase(isStale: context.isStale)
            TrackHitLockScreenView(context: context)
                .activityBackgroundTint(Color(red: 0.08, green: 0.085, blue: 0.10))
                .activitySystemActionForegroundColor(phase.accent)
        } dynamicIsland: { context in
            let state = context.state
            let phase = state.phase(isStale: context.isStale)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Image(systemName: phase.symbol)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(phase.accent)
                            .accessibilityHidden(true)
                        Text(context.attributes.workoutName)
                            .font(WidgetFonts.display(size: 13))
                            .foregroundStyle(Color.white.opacity(0.85))
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LiveWorkoutClock(state: state)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        LiveTelemetryPill(state: state, phase: phase)
                        LiveExerciseRow(state: state, phase: phase, workoutId: context.attributes.workoutId)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 2)
                }
            } compactLeading: {
                Image(systemName: phase.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(phase.accent)
                    .accessibilityLabel(phase.accessibilityName)
            } compactTrailing: {
                Group {
                    if phase == .resting, let range = state.restRange {
                        Text(timerInterval: range, countsDown: true)
                    } else if phase == .inSet, let start = state.setStartDate {
                        Text(start, style: .timer)
                    } else if phase == .restOver {
                        Text("GO")
                    } else {
                        Text(state.workoutStartDate, style: .timer)
                    }
                }
                .font(WidgetFonts.ui(size: 12, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(phase == .idle || phase == .done ? .white : phase.accent)
                .frame(maxWidth: 56)
            } minimal: {
                if phase == .resting, let range = state.restRange {
                    ProgressView(
                        timerInterval: range,
                        countsDown: true,
                        label: { EmptyView() },
                        currentValueLabel: { EmptyView() }
                    )
                    .progressViewStyle(.circular)
                    .tint(phase.accent)
                    .frame(width: 22, height: 22)
                    .accessibilityLabel("Rest timer")
                } else {
                    Image(systemName: phase.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(phase.accent)
                        .accessibilityLabel(phase.accessibilityName)
                }
            }
            .widgetURL(URL(string: "trackit://"))
            .keylineTint(phase.accent)
        }
    }
}
