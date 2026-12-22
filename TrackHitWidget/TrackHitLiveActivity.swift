import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct TrackHitWidgetBundle: WidgetBundle {
    var body: some Widget {
        TrackHitWorkoutLiveActivity()
        TrackHitConsistencyWidget()
    }
}

// MARK: - Phase

enum TrackHitPhase {
    case inSet
    case resting
    case restOver
    case idle
    case done

    var accent: Color {
        switch self {
        case .inSet: return Color(red: 1.0, green: 0.271, blue: 0.227)      // #FF453A coral-red
        case .resting: return Color(red: 0.220, green: 0.620, blue: 1.0)    // #389EFF electric blue
        case .restOver: return Color(red: 0.196, green: 0.843, blue: 0.294) // #32D74B emerald
        case .idle: return Color(red: 0.56, green: 0.58, blue: 0.62)        // slate
        case .done: return Color(red: 0.196, green: 0.843, blue: 0.294)     // #32D74B emerald
        }
    }

    var badgeText: String {
        switch self {
        case .inSet: return "LIVE"
        case .resting: return "REST"
        case .restOver: return "GO"
        case .idle: return "READY"
        case .done: return "DONE"
        }
    }

    var symbol: String {
        switch self {
        case .inSet: return "figure.strengthtraining.traditional"
        case .resting: return "timer"
        case .restOver: return "bolt.fill"
        case .idle: return "dumbbell.fill"
        case .done: return "checkmark.seal.fill"
        }
    }
}

extension TrackHitWorkoutAttributes.ContentState {
    var workoutStartDate: Date { Date(timeIntervalSince1970: workoutStart) }
    var setStartDate: Date? { setStart.map { Date(timeIntervalSince1970: $0) } }

    var restRange: ClosedRange<Date>? {
        guard let s = restStart, let e = restEnd else { return nil }
        let start = Date(timeIntervalSince1970: s)
        let end = Date(timeIntervalSince1970: max(e, s + 1))
        return start...end
    }

    /// `isStale` flips true when iOS reaches `staleDate` (= rest end), rendering
    /// the emerald "GO" state automatically even while the app is suspended.
    func phase(isStale: Bool) -> TrackHitPhase {
        if setStart != nil { return .inSet }
        if let range = restRange {
            if restOver || isStale || Date() >= range.upperBound { return .restOver }
            return .resting
        }
        return hasTarget ? .idle : .done
    }
}

// MARK: - Subviews

private struct LiveMainTimerText: View {
    let state: TrackHitWorkoutAttributes.ContentState
    let phase: TrackHitPhase
    var size: CGFloat = 28

    var body: some View {
        Group {
            if phase == .resting, let range = state.restRange {
                Text(timerInterval: range, countsDown: true)
            } else if phase == .inSet, let start = state.setStartDate {
                Text(start, style: .timer)
            } else if phase == .restOver {
                Text("0:00")
            } else {
                Text(state.workoutStartDate, style: .timer)
            }
        }
        .font(.system(size: size, weight: .bold, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.68)
    }
}

private struct LiveWorkoutClock: View {
    let state: TrackHitWorkoutAttributes.ContentState

    var body: some View {
        HStack(spacing: 5) {
            Text(state.workoutStartDate, style: .timer)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.88))
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 68, alignment: .trailing)
            Image(systemName: "clock.fill")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.5))
        }
    }
}

private struct LiveSetProgressDots: View {
    let state: TrackHitWorkoutAttributes.ContentState
    let phase: TrackHitPhase

    var body: some View {
        switch phase {
        case .resting:
            statusPill("Rest", fg: phase.accent, bg: phase.accent.opacity(0.18))
        case .restOver:
            statusPill("Go Now", fg: .black, bg: phase.accent)
        case .done:
            statusPill("All sets done", fg: .black, bg: phase.accent)
        case .inSet, .idle:
            let total = min(max(state.setCount, 0), 6)
            let activeIndex = max(state.setNumber - 1, 0)
            HStack(spacing: 4) {
                if total > 0 {
                    HStack(spacing: 3) {
                        ForEach(0..<total, id: \.self) { idx in
                            Capsule(style: .continuous)
                                .fill(
                                    idx < activeIndex
                                        ? Color.white
                                        : (idx == activeIndex ? phase.accent : Color.white.opacity(0.22))
                                )
                                .frame(width: idx == activeIndex ? 16 : 6, height: 6)
                        }
                    }
                    .padding(.trailing, 4)
                }
                statusPill(
                    state.setNumber > 0 ? "Set \(state.setNumber)/\(max(state.setCount, state.setNumber))" : "Ready",
                    fg: phase == .inSet ? .white : Color.white.opacity(0.92),
                    bg: phase == .inSet ? phase.accent : Color.white.opacity(0.16)
                )
            }
        }
    }

    private func statusPill(_ text: String, fg: Color, bg: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(fg)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule(style: .continuous).fill(bg))
    }
}

private struct LiveTelemetryPill: View {
    let state: TrackHitWorkoutAttributes.ContentState
    let phase: TrackHitPhase

    var body: some View {
        HStack(spacing: 10) {
            if phase == .resting, let range = state.restRange {
                ProgressView(
                    timerInterval: range,
                    countsDown: true,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .progressViewStyle(.circular)
                .tint(phase.accent)
                .scaleEffect(0.85)
                .frame(width: 24, height: 24)
            } else {
                Circle()
                    .fill(phase.accent)
                    .frame(width: 8, height: 8)
                    .shadow(color: phase.accent.opacity(0.8), radius: 4)
                    .padding(.horizontal, 4)
            }

            LiveMainTimerText(state: state, phase: phase, size: 26)
                .frame(minWidth: 66, alignment: .leading)

            Spacer(minLength: 4)

            LiveSetProgressDots(state: state, phase: phase)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(red: 0.135, green: 0.145, blue: 0.165))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.16), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.75
                        )
                )
        )
    }
}

private struct LiveExerciseRow: View {
    let state: TrackHitWorkoutAttributes.ContentState
    let phase: TrackHitPhase
    let workoutId: String

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(phase.accent)
                .frame(width: 3, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(state.exerciseName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(state.detail)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.78))
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            LiveActionButtons(state: state, phase: phase, workoutId: workoutId)
        }
    }
}

private struct LiveActionButtons: View {
    let state: TrackHitWorkoutAttributes.ContentState
    let phase: TrackHitPhase
    let workoutId: String

    var body: some View {
        if #available(iOS 17.0, *) {
            LiveActionButtons17(state: state, phase: phase, workoutId: workoutId)
        }
    }
}

@available(iOS 17.0, *)
private struct LiveActionButtons17: View {
    let state: TrackHitWorkoutAttributes.ContentState
    let phase: TrackHitPhase
    let workoutId: String

    private func intent(_ action: String) -> TrackHitSetActionIntent {
        TrackHitSetActionIntent(
            action: action,
            workoutId: workoutId,
            exerciseId: state.targetExerciseId,
            exerciseIndex: state.targetExerciseIndex,
            setIndex: state.targetSetIndex
        )
    }

    var body: some View {
        HStack(spacing: 8) {
            if phase == .resting || phase == .restOver {
                Button(intent: intent("skipRest")) {
                    HStack(spacing: 4) {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Skip")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color(red: 0.20, green: 0.21, blue: 0.24))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6))
                    )
                }
                .buttonStyle(.plain)
            } else if phase == .inSet {
                Button(intent: intent("cancelSet")) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(
                            Circle()
                                .fill(Color(red: 0.20, green: 0.21, blue: 0.24))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6))
                        )
                }
                .buttonStyle(.plain)
            }

            if state.hasTarget && (phase != .inSet || state.canComplete) {
                Button(intent: intent(phase == .inSet ? "complete" : "start")) {
                    Image(systemName: phase == .inSet ? "checkmark" : "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 58, height: 40)
                        .background(
                            Capsule(style: .continuous)
                                .fill(phase == .restOver ? phase.accent : Color.white)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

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
                    Text(context.attributes.workoutName)
                        .font(.system(size: 13, weight: .semibold))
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
        .background(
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
        )
        .overlay(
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
        )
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
                        Text(context.attributes.workoutName)
                            .font(.system(size: 13, weight: .semibold))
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
                .font(.system(.caption, design: .rounded).weight(.bold))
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
                } else {
                    Image(systemName: phase.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(phase.accent)
                }
            }
            .widgetURL(URL(string: "trackit://"))
            .keylineTint(phase.accent)
        }
    }
}
