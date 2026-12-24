import SwiftUI
import TrackHitCore

struct WelcomeSplashView: View {
    let palette: ResolvedPalette
    let isDark: Bool
    let isReplay: Bool
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var phrase: String = WelcomePhrases.random()
    @State private var haloOpacity: Double = 0
    @State private var haloScale: CGFloat = 0.82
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
        isDark: Bool,
        isReplay: Bool = false,
        onFinish: @escaping () -> Void
    ) {
        self.palette = palette
        self.isDark = isDark
        self.isReplay = isReplay
        self.onFinish = onFinish
    }

    var body: some View {
        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            VStack(spacing: 24) {
                Spacer()

                ZStack {
                    studioAmbientHalo

                    AnimatedDumbbellLogoView(
                        isDark: isDark,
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
                }

                VStack(spacing: 10) {
                    Text("TRACKHIT")
                        .font(TrackHitTypography.brand(size: 34))
                        .kerning(6.5)
                        .foregroundStyle(palette.textColor)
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
            .scaleEffect(exiting ? 1.035 : 1.0)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            finishNow()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("TrackHit. \(phrase)")
        .accessibilityHint("Tap anywhere to continue")
        .task {
            await runChoreography()
        }
    }

    // MARK: - Studio Ambient Halo

    private var studioAmbientHalo: some View {
        let haloCore = isDark
            ? Color(red: 0.72, green: 0.78, blue: 0.86).opacity(0.14)
            : palette.accentColor.opacity(0.08)
        let haloEdge = isDark
            ? palette.accentColor.opacity(0.10)
            : palette.accentColor.opacity(0.03)

        return Ellipse()
            .fill(
                RadialGradient(
                    stops: [
                        .init(color: haloCore, location: 0.0),
                        .init(color: haloEdge, location: 0.46),
                        .init(color: Color.clear, location: 1.0),
                    ],
                    center: .center,
                    startRadius: 8,
                    endRadius: 150
                )
            )
            .frame(width: 300, height: 170)
            .blur(radius: isDark ? 24 : 20)
            .scaleEffect(haloScale)
            .opacity(haloOpacity)
            .allowsHitTesting(false)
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

        // 0.00s -> 0.22s: Ambient studio halo breathes in + knurled chrome handle reveals
        withAnimation(.easeOut(duration: 0.34)) {
            haloOpacity = 1.0
            haloScale = 1.0
        }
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
        haloScale = 1.0
        logoContainerOpacity = 0.0

        withAnimation(.easeOut(duration: 0.42)) {
            haloOpacity = 1.0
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
