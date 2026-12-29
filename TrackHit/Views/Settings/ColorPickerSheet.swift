import SwiftUI
import TrackHitCore

struct ColorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let title: String
    let initialHex: String
    let recentHexes: [String]
    let palette: ResolvedPalette
    let isDark: Bool
    let onApply: (String) -> Void
    var onCommit: ((String) -> Void)? = nil

    @State private var hue: Double = 200
    @State private var saturation: Double = 0.5
    @State private var brightness: Double = 0.65
    @State private var hexInput: String = "#4A7C9B"
    @State private var hasModified = false
    @State private var didCommit = false
    @State private var suppressHexOnChange = false

    private static let hueStops: [Color] = stride(from: 0.0, through: 360.0, by: 30.0).map {
        Color(hex: ThemeTokens.hsvToHex(h: $0, s: 1, v: 1))
    }

    private var previewHex: String {
        ThemeTokens.hsvToHex(h: hue, s: saturation, v: brightness).uppercased()
    }

    private var activeHex: String {
        ThemeTokens.normalizeHex(hexInput) ?? previewHex
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackdrop(palette: palette, isDark: isDark)

                ScrollView {
                    VStack(spacing: 18) {
                        // Live preview pill
                        HStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color(hex: activeHex))
                                .frame(width: 68, height: 68)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                                }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("LIVE PREVIEW")
                                    .font(TrackHitTypography.label())
                                    .kerning(0.9)
                                    .foregroundStyle(palette.textSubtleColor)
                                Text(activeHex)
                                    .font(TrackHitTypography.ui(size: 22, weight: .bold))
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
                                    .background(Color(hex: previewHex), in: .circle)
                                    .frame(width: 24, height: 24)
                                    .shadow(color: .black.opacity(0.4), radius: 3)
                                    .position(
                                        x: CGFloat(saturation) * w,
                                        y: CGFloat(1.0 - brightness) * h
                                    )
                            }
                            .contentShape(.rect(cornerRadius: 18, style: .continuous))
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        saturation = max(0, min(1, Double(value.location.x / w)))
                                        brightness = max(0, min(1, 1.0 - Double(value.location.y / h)))
                                        applyCurrentHSV()
                                    }
                            )
                        }
                        .frame(height: 210)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Saturation and brightness pad")
                        .accessibilityValue("Saturation \(Int((saturation * 100).rounded())) percent, brightness \(Int((brightness * 100).rounded())) percent")
                        .accessibilityAdjustableAction { direction in
                            let step = 0.05
                            switch direction {
                            case .increment:
                                brightness = min(1, brightness + step)
                            case .decrement:
                                brightness = max(0, brightness - step)
                            @unknown default:
                                break
                            }
                            applyCurrentHSV()
                        }

                        // Hue Rainbow Slider
                        GeometryReader { geo in
                            let w = max(1, geo.size.width)

                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(LinearGradient(colors: Self.hueStops, startPoint: .leading, endPoint: .trailing))
                                    .frame(height: 24)
                                Circle()
                                    .fill(Color(hex: ThemeTokens.hsvToHex(h: hue, s: 1, v: 1)))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        Circle().strokeBorder(Color.white, lineWidth: 2.5)
                                    }
                                    .shadow(color: .black.opacity(0.35), radius: 3)
                                    .offset(x: max(0, min(w - 28, CGFloat(hue / 360.0) * (w - 28))))
                            }
                            .frame(maxHeight: .infinity)
                            .contentShape(.rect)
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        hue = max(0, min(359.9, Double(value.location.x / w) * 360.0))
                                        applyCurrentHSV()
                                    }
                            )
                        }
                        .frame(height: 44)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Hue")
                        .accessibilityValue("\(Int(hue.rounded())) degrees")
                        .accessibilityAdjustableAction { direction in
                            let step = 15.0
                            switch direction {
                            case .increment:
                                hue = min(359.9, hue + step)
                            case .decrement:
                                hue = max(0, hue - step)
                            @unknown default:
                                break
                            }
                            applyCurrentHSV()
                        }

                        // Hex Input Field
                        HStack(spacing: 12) {
                            Text("HEX")
                                .font(TrackHitTypography.label())
                                .kerning(1.0)
                                .foregroundStyle(palette.textSubtleColor)
                            TextField("#4A7C9B", text: $hexInput)
                                .font(TrackHitTypography.ui(size: 16, weight: .bold))
                                .foregroundStyle(palette.textColor)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .submitLabel(.done)
                                .onSubmit {
                                    if let normalized = ThemeTokens.normalizeHex(hexInput) {
                                        selectHex(normalized, commitImmediately: true)
                                    }
                                }
                                .onChange(of: hexInput) { _, newValue in
                                    if suppressHexOnChange {
                                        suppressHexOnChange = false
                                        return
                                    }
                                    if let normalized = ThemeTokens.normalizeHex(newValue) {
                                        let hsv = ThemeTokens.hexToHsv(normalized)
                                        hue = hsv.h
                                        saturation = hsv.s
                                        brightness = hsv.v
                                        hasModified = true
                                        didCommit = false
                                        onApply(normalized)
                                    }
                                }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 14)

                        // Cached Recent Hex Tags (last 5 custom hex codes)
                        if !recentHexes.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("RECENT HEX")
                                        .font(TrackHitTypography.label())
                                        .kerning(1.0)
                                        .foregroundStyle(palette.textSubtleColor)
                                    Spacer()
                                    Text("Last \(recentHexes.count)")
                                        .font(TrackHitTypography.ui(size: 11, weight: .medium))
                                        .foregroundStyle(palette.textSubtleColor)
                                }

                                FlowWrapLayout(spacing: 8) {
                                    ForEach(recentHexes.prefix(ThemeSettings.maxRecentCustomHexes), id: \.self) { hex in
                                        let isSelected = activeHex.caseInsensitiveCompare(hex) == .orderedSame
                                        Button {
                                            HapticEngine.selection()
                                            selectHex(hex, commitImmediately: false)
                                        } label: {
                                            HStack(spacing: 7) {
                                                Circle()
                                                    .fill(Color(hex: hex))
                                                    .frame(width: 14, height: 14)
                                                    .overlay {
                                                        Circle()
                                                            .strokeBorder(
                                                                isDark ? Color.white.opacity(0.28) : Color.black.opacity(0.18),
                                                                lineWidth: 0.6
                                                            )
                                                    }
                                                    .accessibilityHidden(true)
                                                Text(hex)
                                                    .font(TrackHitTypography.ui(size: 12.5, weight: .semibold))
                                                    .monospacedDigit()
                                                    .foregroundStyle(isSelected ? palette.accentColor : palette.textColor)
                                            }
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 8)
                                            .background(
                                                isSelected ? palette.accentSoftFillColor : palette.surfaceColor,
                                                in: .capsule(style: .continuous)
                                            )
                                            .overlay {
                                                Capsule(style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? palette.accentColor : palette.borderColor.opacity(isDark ? 0.65 : 0.85),
                                                        lineWidth: isSelected ? 1.2 : 0.7
                                                    )
                                            }
                                            .frame(minHeight: 44)
                                            .contentShape(.rect)
                                        }
                                        .buttonStyle(PressScaleButtonStyle(scale: 0.96))
                                        .accessibilityLabel("Recent color \(hex)")
                                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        commitCurrentColor()
                        HapticEngine.success()
                        dismiss()
                    }
                    .bold()
                }
            }
        }
        .onAppear {
            let normalized = ThemeTokens.normalizeHex(initialHex) ?? "#4A7C9B"
            let hsv = ThemeTokens.hexToHsv(normalized)
            hue = hsv.h
            saturation = hsv.s
            brightness = hsv.v
            suppressHexOnChange = true
            hexInput = normalized
            hasModified = false
            didCommit = false
        }
        .onDisappear {
            if hasModified && !didCommit {
                commitCurrentColor()
            }
        }
    }

    private func applyCurrentHSV() {
        let next = previewHex
        suppressHexOnChange = true
        hexInput = next
        hasModified = true
        didCommit = false
        onApply(next)
    }

    private func selectHex(_ hex: String, commitImmediately: Bool) {
        guard let normalized = ThemeTokens.normalizeHex(hex) else { return }
        let hsv = ThemeTokens.hexToHsv(normalized)
        hue = hsv.h
        saturation = hsv.s
        brightness = hsv.v
        suppressHexOnChange = true
        hexInput = normalized
        hasModified = true
        onApply(normalized)
        if commitImmediately {
            didCommit = true
            onCommit?(normalized)
        } else {
            didCommit = false
        }
    }

    private func commitCurrentColor() {
        let finalHex = activeHex
        didCommit = true
        onApply(finalHex)
        onCommit?(finalHex)
    }
}
