import SwiftUI
import TrackHitCore

struct WelcomeSplashView: View {
    let palette: ResolvedPalette
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var phrase: String = WelcomePhrases.random()
    @State private var logoContainerOpacity: Double = 1

    // 120Hz AnimatedDumbbellLogoView choreography state
    @State private var handleProgress: CGFloat = 0
    @State private var plateProgress: [CGFloat] = [0, 0, 0]
    @State private var vernierOffset: CGFloat = 1
    @State private var vernierOpacity: Double = 0
    @State private var settleOffsetY: CGFloat = 0
    @State private var glintProgress: CGFloat = -0.4

    // Editorial wordmark & phrase reveal state
    @State private var wordmarkOpacity: Double = 0
    @State private var wordmarkOffsetY: CGFloat = 10
    @State private var phraseOpacity: Double = 0
    @State private var phraseOffsetY: CGFloat = 5
    @State private var exiting = false

    init(
        palette: ResolvedPalette,
        onFinish: @escaping () -> Void
    ) {
        self.palette = palette
        self.onFinish = onFinish
    }

    var body: some View {
        Button(action: finishNow) {
            ZStack {
                AmbientBackdrop(palette: palette, isDark: false)

                VStack(spacing: 24) {
                    Spacer()

                    AnimatedDumbbellLogoView(
                        isDark: false,
                        accentColor: palette.accentColor,
                        handleProgress: handleProgress,
                        plateProgress: plateProgress,
                        vernierOffset: vernierOffset,
                        vernierOpacity: vernierOpacity,
                        settleOffsetY: settleOffsetY,
                        glintProgress: glintProgress
                    )
                    .frame(maxWidth: 320)
                    .aspectRatio(344.0 / 190.0, contentMode: .fit)
                    .opacity(logoContainerOpacity)

                    VStack(spacing: 10) {
                        Text("TRACKHIT")
                            .font(TrackHitTypography.brand(size: 34))
                            .kerning(5.5)
                            .foregroundStyle(TrackHitTypography.heroMetallicGradient(isDark: false))
                            .opacity(wordmarkOpacity)
                            .offset(y: wordmarkOffsetY)

                        Text(phrase)
                            .font(TrackHitTypography.ui(size: 15, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .frame(minHeight: 22)
                            .padding(.horizontal, 40)
                            .opacity(phraseOpacity)
                            .offset(y: phraseOffsetY)
                    }

                    Spacer()
                    Spacer()
                }
                .opacity(exiting ? 0 : 1)
                .scaleEffect(exiting && !reduceMotion ? 1.035 : 1.0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("TrackHit. \(phrase)")
        .accessibilityHint("Tap anywhere to continue")
        .accessibilityAddTraits(.isModal)
        .task {
            await runChoreography()
        }
    }

    // MARK: - Plate Load & Vernier Lock Choreography (~1.95s)

    @MainActor
    private func runChoreography() async {
        if PlateAudioEngine.shared.isEnabled {
            PlateAudioEngine.shared.warmUpIfNeeded()
        }

        if reduceMotion {
            await runReducedMotionIntro()
            return
        }

        // 0.00s -> 0.22s: Knurled chrome handle & inner collars reveal cleanly
        withAnimation(.easeOut(duration: 0.22)) {
            handleProgress = 1.0
        }

        // 0.24s: Inner plates slide & seat
        try? await Task.sleep(for: .milliseconds(240))
        if exiting || Task.isCancelled { return }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.68)) {
            plateProgress = [1.0, 0.0, 0.0]
        }
        PlateAudioEngine.shared.playLaunchPlateSeat(step: 0)
        HapticEngine.launchPlateSeat(step: 0)

        // 0.40s: Mid plates slide & seat
        try? await Task.sleep(for: .milliseconds(160))
        if exiting || Task.isCancelled { return }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.68)) {
            plateProgress = [1.0, 1.0, 0.0]
        }
        PlateAudioEngine.shared.playLaunchPlateSeat(step: 1)
        HapticEngine.launchPlateSeat(step: 1)

        // 0.56s: Outer plates + end-caps slide & seat
        try? await Task.sleep(for: .milliseconds(160))
        if exiting || Task.isCancelled { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.66)) {
            plateProgress = [1.0, 1.0, 1.0]
        }
        withAnimation(.easeOut(duration: 0.16)) {
            vernierOpacity = 0.45
        }
        PlateAudioEngine.shared.playLaunchPlateSeat(step: 2)
        HapticEngine.launchPlateSeat(step: 2)

        // 0.76s: Vernier scale ticks sweep & snap-lock + weighted settle + diagonal specular glint
        try? await Task.sleep(for: .milliseconds(200))
        if exiting || Task.isCancelled { return }
        withAnimation(.spring(response: 0.24, dampingFraction: 0.76)) {
            vernierOffset = 0.0
            vernierOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.075)) {
            settleOffsetY = 2.2
        }
        withAnimation(.easeInOut(duration: 0.62)) {
            glintProgress = 1.4
        }
        PlateAudioEngine.shared.playLaunchVernierLock()
        HapticEngine.launchVernierLock()

        // 0.835s: Spring rebound from weight settle
        try? await Task.sleep(for: .milliseconds(75))
        if exiting || Task.isCancelled { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) {
            settleOffsetY = 0.0
        }

        // 0.95s: Editorial TRACKHIT glide-up + single clean fade-in of motivational phrase
        try? await Task.sleep(for: .milliseconds(115))
        if exiting || Task.isCancelled { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
            wordmarkOpacity = 1.0
            wordmarkOffsetY = 0.0
        }
        withAnimation(.easeOut(duration: 0.44).delay(0.06)) {
            phraseOpacity = 1.0
            phraseOffsetY = 0.0
        }

        // 1.95s: Clean scale + opacity dissolve
        try? await Task.sleep(for: .milliseconds(1000))
        if exiting || Task.isCancelled { return }
        finishNow()
    }

    @MainActor
    private func runReducedMotionIntro() async {
        handleProgress = 1.0
        plateProgress = [1.0, 1.0, 1.0]
        vernierOffset = 0.0
        vernierOpacity = 1.0
        settleOffsetY = 0.0
        glintProgress = -0.4
        wordmarkOffsetY = 0.0
        phraseOffsetY = 0.0
        logoContainerOpacity = 0.0

        withAnimation(.easeOut(duration: 0.42)) {
            logoContainerOpacity = 1.0
            wordmarkOpacity = 1.0
            phraseOpacity = 1.0
        }

        try? await Task.sleep(for: .milliseconds(260))
        if exiting || Task.isCancelled { return }
        PlateAudioEngine.shared.playLaunchVernierLock()
        HapticEngine.launchVernierLock()

        try? await Task.sleep(for: .milliseconds(1390))
        if exiting || Task.isCancelled { return }
        finishNow()
    }

    private func finishNow() {
        guard !exiting else { return }
        withAnimation(.easeOut(duration: 0.28)) {
            exiting = true
        }
        onFinish()
    }
}
