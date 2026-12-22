import SwiftUI
import TrackHitCore

struct PRCelebrationOverlay: View {
    let event: PersonalRecordEvent
    let palette: ResolvedPalette
    let isDark: Bool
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
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }

            ZStack {
                // Expanding halo ring
                Circle()
                    .strokeBorder(gold.opacity(haloOpacity), lineWidth: 2.5)
                    .frame(width: 240, height: 240)
                    .scaleEffect(haloScale)
                    .allowsHitTesting(false)

                VStack(spacing: 18) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(gold)
                            Text("NEW PERSONAL RECORD")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .kerning(1.2)
                                .foregroundStyle(gold)
                        }
                        Spacer()
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color.white.opacity(0.85))
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.white.opacity(0.14)))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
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
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(hex: "#FDE047"), gold, deepGold],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }

                    VStack(spacing: 4) {
                        Text(event.name)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        let badgeLabel: String = {
                            if event.weightPr && event.rmPr { return "Weight & Est. 1RM PR" }
                            if event.weightPr { return "Heaviest Weight PR" }
                            return "Estimated 1RM PR"
                        }()
                        Text(badgeLabel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(gold.opacity(0.95))
                    }

                    // Hero readout
                    HStack(spacing: 14) {
                        VStack(spacing: 2) {
                            Text("\(Calculations.formatWeight(event.weight, unit: event.unit)) \(event.unit.rawValue)")
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            let rStr = event.reps.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(event.reps))" : "\(event.reps)"
                            Text("× \(rStr) reps")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.7))
                        }
                        .frame(maxWidth: .infinity)

                        Rectangle()
                            .fill(gold.opacity(0.35))
                            .frame(width: 1, height: 42)

                        VStack(spacing: 2) {
                            Text("\(Calculations.formatWeight(event.e1rm, unit: event.unit)) \(event.unit.rawValue)")
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(gold)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text("Est. 1RM")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.7))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )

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
                }
                .padding(22)
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color(hex: "#14120C").opacity(0.92))
                        .overlay(
                            // Geometry-driven diagonal gold sheen sweep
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
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [gold.opacity(0.9), deepGold.opacity(0.35)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                )
                .shadow(color: gold.opacity(0.32), radius: 28, x: 0, y: 12)
                .padding(.horizontal, 24)
                .scaleEffect(cardScale)
                .onTapGesture {
                    onDismiss()
                }
            }
        }
        .task {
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
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled {
                onDismiss()
            }
        }
    }
}
