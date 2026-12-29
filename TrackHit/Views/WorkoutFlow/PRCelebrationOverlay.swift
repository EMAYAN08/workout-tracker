import SwiftUI
import TrackHitCore

struct PRCelebrationOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let event: PersonalRecordEvent
    let onDismiss: () -> Void

    @State private var haloScale: CGFloat = 0.6
    @State private var haloOpacity: Double = 0.9
    @State private var sheenProgress: CGFloat = -0.6
    @State private var cardScale: CGFloat = 0.86
    @State private var progress: CGFloat = 1.0

    private let gold = Color(hex: "#EAB308")
    private let deepGold = Color(hex: "#B45309")

    var body: some View {
        ZStack {
            Button(action: onDismiss) {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss personal record")

            ZStack {
                // Expanding halo ring
                if !reduceMotion {
                    Circle()
                        .strokeBorder(gold.opacity(haloOpacity), lineWidth: 2.5)
                        .frame(width: 240, height: 240)
                        .scaleEffect(haloScale)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                VStack(spacing: 18) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(gold)
                                .symbolEffect(.pulse, value: reduceMotion ? false : cardScale == 1.0)
                                .accessibilityHidden(true)
                            Text("NEW PERSONAL RECORD")
                                .font(TrackHitTypography.ui(size: 11, weight: .bold))
                                .kerning(1.2)
                                .foregroundStyle(gold)
                        }
                        Spacer()
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Color.white.opacity(0.85))
                                .frame(width: 32, height: 32)
                                .trackHitGlass(in: Circle(), interactive: true)
                                .frame(width: 44, height: 44)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .padding(-8)
                        .accessibilityLabel("Dismiss personal record")
                    }

                    // Trophy medallion
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [gold.opacity(0.35), deepGold.opacity(0.08)],
                                    center: .center,
                                    startRadius: 4,
                                    endRadius: 52
                                )
                            )
                            .frame(width: 96, height: 96)
                        Circle()
                            .strokeBorder(gold.opacity(0.75), lineWidth: 2)
                            .frame(width: 82, height: 82)
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 38, weight: .bold))
                            .symbolEffect(.bounce, value: reduceMotion ? false : cardScale == 1.0)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(hex: "#FDE047"), gold, deepGold],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .accessibilityHidden(true)

                    VStack(spacing: 4) {
                        Text(event.name)
                            .font(TrackHitTypography.cardTitle(size: 22))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        let badgeLabel: String = {
                            if event.isBodyweightRepPR { return "Bodyweight Rep PR" }
                            if event.weightPr && event.rmPr { return "Weight & Est. 1RM PR" }
                            if event.weightPr { return "Heaviest Weight PR" }
                            return "Estimated 1RM PR"
                        }()
                        Text(badgeLabel)
                            .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                            .foregroundStyle(gold.opacity(0.95))
                    }

                    // Hero readout
                    HStack(spacing: 14) {
                        if event.isBodyweightRepPR {
                            let rStr = Calculations.formatReps(event.reps)
                            VStack(spacing: 2) {
                                Text("\(rStr) reps")
                                    .font(TrackHitTypography.kpi(size: 26))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Text("Bodyweight")
                                    .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.7))
                            }
                            .frame(maxWidth: .infinity)

                            Rectangle()
                                .fill(gold.opacity(0.35))
                                .frame(width: 1, height: 42)

                            VStack(spacing: 2) {
                                if event.previousReps > 0 {
                                    let delta = max(0, event.reps - event.previousReps)
                                    Text("+\(Calculations.formatReps(delta)) reps")
                                        .font(TrackHitTypography.kpi(size: 26))
                                        .foregroundStyle(gold)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                    Text("Prev: \(Calculations.formatReps(event.previousReps)) reps")
                                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                        .foregroundStyle(Color.white.opacity(0.7))
                                } else {
                                    Text("First PR")
                                        .font(TrackHitTypography.kpi(size: 24))
                                        .foregroundStyle(gold)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                    Text("New Benchmark")
                                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                        .foregroundStyle(Color.white.opacity(0.7))
                                }
                            }
                            .frame(maxWidth: .infinity)
                        } else {
                            VStack(spacing: 2) {
                                Text("\(Calculations.formatWeight(event.weight, unit: event.unit)) \(event.unit.rawValue)")
                                    .font(TrackHitTypography.kpi(size: 26))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                let rStr = Calculations.formatReps(event.reps)
                                Text("× \(rStr) reps")
                                    .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.7))
                            }
                            .frame(maxWidth: .infinity)

                            Rectangle()
                                .fill(gold.opacity(0.35))
                                .frame(width: 1, height: 42)

                            VStack(spacing: 2) {
                                Text("\(Calculations.formatWeight(event.e1rm, unit: event.unit)) \(event.unit.rawValue)")
                                    .font(TrackHitTypography.kpi(size: 26))
                                    .foregroundStyle(gold)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Text("Est. 1RM")
                                    .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.7))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 10)
                    .background(Color.white.opacity(0.08), in: .rect(cornerRadius: 16))

                    // 5-second countdown progress bar
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                            Capsule()
                                .fill(gold)
                                .frame(width: geo.size.width * max(0, progress))
                        }
                    }
                    .frame(height: 4)
                    .accessibilityHidden(true)
                }
                .padding(22)
                .background {
                    let sheenOverlay = Group {
                        if !reduceMotion {
                            GeometryReader { geo in
                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: [.clear, gold.opacity(0.22), .clear],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(80, geo.size.width * 0.28), height: geo.size.height * 1.6)
                                    .rotationEffect(.degrees(24))
                                    .offset(x: geo.size.width * sheenProgress, y: -geo.size.height * 0.3)
                            }
                        }
                    }
                    let borderGradient = LinearGradient(
                        colors: [gold.opacity(0.9), deepGold.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if #available(iOS 26.0, *) {
                        let cardShape = ConcentricRectangle(corners: .concentric(minimum: 28), isUniform: true)
                        cardShape
                            .fill(Color(hex: "#14120C").opacity(0.92))
                            .overlay { sheenOverlay }
                            .clipShape(cardShape)
                            .overlay { cardShape.strokeBorder(borderGradient, lineWidth: 1.5) }
                    } else {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(Color(hex: "#14120C").opacity(0.92))
                            .overlay { sheenOverlay }
                            .clipShape(.rect(cornerRadius: 28))
                            .overlay {
                                RoundedRectangle(cornerRadius: 28, style: .continuous)
                                    .strokeBorder(borderGradient, lineWidth: 1.5)
                            }
                    }
                }
                .shadow(color: gold.opacity(0.32), radius: 28, x: 0, y: 12)
                .padding(.horizontal, 24)
                .scaleEffect(reduceMotion ? 1.0 : cardScale)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { onDismiss() }
            }
        }
        .task {
            if reduceMotion {
                cardScale = 1.0
                haloOpacity = 0.0
                sheenProgress = 1.35
                progress = 0.0
            } else {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                    cardScale = 1.0
                }
                withAnimation(.easeOut(duration: 1.1)) {
                    haloScale = 1.65
                    haloOpacity = 0.0
                }
                withAnimation(.easeInOut(duration: 1.1).delay(0.15)) {
                    sheenProgress = 1.35
                }
                withAnimation(.linear(duration: 5.0)) {
                    progress = 0.0
                }
            }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled {
                onDismiss()
            }
        }
    }
}
