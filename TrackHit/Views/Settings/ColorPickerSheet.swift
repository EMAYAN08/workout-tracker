import SwiftUI
import TrackHitCore

struct ColorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialHex: String
    let palette: ResolvedPalette
    let isDark: Bool
    let onApply: (String) -> Void

    @State private var hue: Double = 200
    @State private var saturation: Double = 0.5
    @State private var brightness: Double = 0.65
    @State private var hexInput: String = "#4A7C9B"

    private var previewHex: String {
        ThemeTokens.hsvToHex(h: hue, s: saturation, v: brightness).uppercased()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdrop(palette: palette, isDark: isDark)

                VStack(spacing: 20) {
                    // Live preview pill
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(hex: previewHex))
                            .frame(width: 68, height: 68)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                            )
                        VStack(alignment: .leading, spacing: 4) {
                            Text("LIVE PREVIEW")
                                .font(TrackHitTypography.label())
                                .kerning(0.9)
                                .foregroundStyle(palette.textSubtleColor)
                            Text(previewHex)
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textColor)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)

                    // 2D Saturation / Brightness Pad
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        let h = max(1, geo.size.height)
                        let baseHueColor = Color(hex: ThemeTokens.hsvToHex(h: hue, s: 1, v: 1))

                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(baseHueColor)
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [.white, .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, .black],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )

                            Circle()
                                .strokeBorder(Color.white, lineWidth: 2.5)
                                .background(Circle().fill(Color(hex: previewHex)))
                                .frame(width: 24, height: 24)
                                .shadow(color: .black.opacity(0.4), radius: 3)
                                .position(
                                    x: CGFloat(saturation) * w,
                                    y: CGFloat(1.0 - brightness) * h
                                )
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    saturation = max(0, min(1, Double(value.location.x / w)))
                                    brightness = max(0, min(1, 1.0 - Double(value.location.y / h)))
                                    hexInput = previewHex
                                    onApply(previewHex)
                                }
                        )
                    }
                    .frame(height: 220)

                    // Hue Rainbow Slider
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        let stops: [Color] = stride(from: 0.0, through: 360.0, by: 30.0).map {
                            Color(hex: ThemeTokens.hsvToHex(h: $0, s: 1, v: 1))
                        }

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(LinearGradient(colors: stops, startPoint: .leading, endPoint: .trailing))
                                .frame(height: 24)
                            Circle()
                                .fill(Color(hex: ThemeTokens.hsvToHex(h: hue, s: 1, v: 1)))
                                .frame(width: 28, height: 28)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: 2.5))
                                .shadow(color: .black.opacity(0.35), radius: 3)
                                .offset(x: max(0, min(w - 28, CGFloat(hue / 360.0) * (w - 28))))
                        }
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    hue = max(0, min(359.9, Double(value.location.x / w) * 360.0))
                                    hexInput = previewHex
                                    onApply(previewHex)
                                }
                        )
                    }
                    .frame(height: 32)

                    // Hex Input Field
                    HStack(spacing: 12) {
                        Text("HEX")
                            .font(TrackHitTypography.label())
                            .kerning(1.0)
                            .foregroundStyle(palette.textSubtleColor)
                        TextField("#4A7C9B", text: $hexInput)
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.textColor)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .onChange(of: hexInput) { _, newValue in
                                if let normalized = ThemeTokens.normalizeHex(newValue) {
                                    let hsv = ThemeTokens.hexToHsv(normalized)
                                    hue = hsv.h
                                    saturation = hsv.s
                                    brightness = hsv.v
                                    onApply(normalized)
                                }
                            }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 14)

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onApply(previewHex)
                        HapticEngine.success()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .onAppear {
            let normalized = ThemeTokens.normalizeHex(initialHex) ?? "#4A7C9B"
            let hsv = ThemeTokens.hexToHsv(normalized)
            hue = hsv.h
            saturation = hsv.s
            brightness = hsv.v
            hexInput = normalized
        }
    }
}
