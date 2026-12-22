import SwiftUI
import TrackHitCore

struct WelcomeSplashView: View {
    let palette: ResolvedPalette
    let isDark: Bool
    let onFinish: () -> Void

    @State private var phrase: String = WelcomePhrases.random()
    @State private var typedCount: Int = 0
    @State private var logoScale: CGFloat = 0.78
    @State private var logoOpacity: Double = 0
    @State private var wordmarkOpacity: Double = 0
    @State private var exiting = false

    private var visiblePhrase: String {
        String(phrase.prefix(typedCount))
    }

    var body: some View {
        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            VStack(spacing: 26) {
                Spacer()

                // Glass-framed Brand Icon
                ZStack {
                    Circle()
                        .fill(palette.accentColor.opacity(isDark ? 0.22 : 0.14))
                        .frame(width: 148, height: 148)
                        .blur(radius: 26)

                    Image(isDark ? "BrandIconDark" : "BrandIconLight")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .padding(10)
                        .trackHitGlass(in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                        .shadow(color: Color.black.opacity(isDark ? 0.5 : 0.12), radius: 22, x: 0, y: 12)
                }
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

                VStack(spacing: 12) {
                    Text("TRACKHIT")
                        .font(TrackHitTypography.brand(size: 36))
                        .kerning(5)
                        .foregroundStyle(palette.textColor)
                        .opacity(wordmarkOpacity)

                    Text(visiblePhrase + (typedCount < phrase.count ? "_" : ""))
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(palette.textMutedColor)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 24)
                        .padding(.horizontal, 36)
                        .opacity(wordmarkOpacity)
                }

                Spacer()
                Spacer()
            }
            .opacity(exiting ? 0 : 1)
            .scaleEffect(exiting ? 1.03 : 1.0)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            finishNow()
        }
        .task {
            withAnimation(.spring(response: 0.62, dampingFraction: 0.72)) {
                logoScale = 1.0
                logoOpacity = 1.0
            }
            try? await Task.sleep(for: .milliseconds(220))
            withAnimation(.easeOut(duration: 0.35)) {
                wordmarkOpacity = 1.0
            }
            try? await Task.sleep(for: .milliseconds(160))

            for idx in 1...phrase.count {
                if exiting { return }
                typedCount = idx
                let ch = phrase[phrase.index(phrase.startIndex, offsetBy: idx - 1)]
                if ch != " " {
                    HapticEngine.selection()
                }
                try? await Task.sleep(for: .milliseconds(34))
            }

            try? await Task.sleep(for: .milliseconds(720))
            finishNow()
        }
    }

    private func finishNow() {
        guard !exiting else { return }
        exiting = true
        onFinish()
    }
}
