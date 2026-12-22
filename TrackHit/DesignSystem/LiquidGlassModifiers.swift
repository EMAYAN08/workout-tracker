import SwiftUI
import TrackHitCore

// MARK: - Editorial Typography (VioletSans Display + Crisp Tabular Utility)

enum TrackHitTypography {
    static func brand(size: CGFloat) -> Font {
        .custom(ThemeTokens.fontName, size: size, relativeTo: .title)
    }

    static func display(size: CGFloat = 32) -> Font {
        .custom(ThemeTokens.fontName, size: size, relativeTo: .largeTitle)
    }

    static func screenTitle() -> Font {
        .custom(ThemeTokens.fontName, size: 30, relativeTo: .largeTitle)
    }

    static func sectionTitle() -> Font {
        .custom(ThemeTokens.fontName, size: 21, relativeTo: .title3)
    }

    static func cardTitle(size: CGFloat = 19) -> Font {
        .custom(ThemeTokens.fontName, size: size, relativeTo: .headline)
    }

    static func kpi(size: CGFloat = 28) -> Font {
        .custom(ThemeTokens.fontName, size: size, relativeTo: .title2)
    }

    static func dialValue(size: CGFloat = 44) -> Font {
        .custom(ThemeTokens.fontName, size: size, relativeTo: .largeTitle)
    }

    /// Tabular SF Rounded for live 1Hz clocks & aligned multi-column numeric tables so ticking never jitters.
    static func timer(size: CGFloat = 20) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    /// Crisp uppercase eyebrow micro-label paired against VioletSans headings for architectural contrast.
    static func label() -> Font {
        .system(size: 11, weight: .semibold, design: .default)
    }
}

// MARK: - Liquid Glass View Modifiers

struct TrackHitGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool
    let tint: Color?

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(resolvedGlass, in: shape)
        } else {
            content
                .background(shape.fill(.ultraThinMaterial))
                .background {
                    if let tint = tint {
                        shape.fill(tint.opacity(0.18))
                    }
                }
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                )
        }
    }

    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var glass: Glass = .regular
        if let tint = tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}

struct TrackHitGlassButtonModifier: ViewModifier {
    let prominent: Bool
    let tint: Color?

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                if let tint = tint {
                    content.buttonStyle(.glassProminent).tint(tint)
                } else {
                    content.buttonStyle(.glassProminent)
                }
            } else {
                if let tint = tint {
                    content.buttonStyle(.glass).tint(tint)
                } else {
                    content.buttonStyle(.glass)
                }
            }
        } else {
            if prominent {
                if let tint = tint {
                    content.buttonStyle(.borderedProminent).tint(tint)
                } else {
                    content.buttonStyle(.borderedProminent)
                }
            } else {
                if let tint = tint {
                    content.buttonStyle(.bordered).tint(tint)
                } else {
                    content.buttonStyle(.bordered)
                }
            }
        }
    }
}

struct TrackHitGlassIDModifier<ID: Hashable & Sendable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffectID(id, in: namespace)
        } else {
            content
        }
    }
}

struct TrackHitGlassUnionModifier<ID: Hashable & Sendable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffectUnion(id: id, namespace: namespace)
        } else {
            content
        }
    }
}

struct TrackHitGlassGroup<Content: View>: View {
    let spacing: CGFloat?
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

// MARK: - Layered Depth Content Card (Specular Dark Rim + Dual-Layer Optical Shadows)

struct TrackHitCardModifier: ViewModifier {
    let surface: Color
    let border: Color
    let isDark: Bool
    var cornerRadius: CGFloat = 20

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    shape.fill(surface)
                    if isDark {
                        // Whisper-subtle vertical sheen so obsidian cards read as sculpted surfaces
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.035), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                }
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: isDark
                            ? [Color.white.opacity(0.18), border.opacity(0.45), Color.white.opacity(0.04)]
                            : [Color.white.opacity(0.9), Color.black.opacity(0.05), Color.black.opacity(0.09)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: isDark ? 0.75 : 0.6
                )
            )
            // Tight contact shadow
            .shadow(
                color: isDark ? Color.black.opacity(0.36) : Color.black.opacity(0.04),
                radius: 2,
                x: 0,
                y: 1
            )
            // Soft ambient elevation shadow
            .shadow(
                color: isDark ? Color.black.opacity(0.44) : Color.black.opacity(0.075),
                radius: isDark ? 16 : 18,
                x: 0,
                y: isDark ? 9 : 10
            )
    }
}

// MARK: - Progressive Scroll-Edge Fade

struct ScrollEdgeFadeOverlay: View {
    let edge: VerticalEdge
    let color: Color
    var height: CGFloat = 52

    var body: some View {
        LinearGradient(
            colors: edge == .top
                ? [color.opacity(0.92), color.opacity(0.45), Color.clear]
                : [Color.clear, color.opacity(0.48), color.opacity(0.94)],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: height)
        .allowsHitTesting(false)
    }
}

/// Covers the full system status bar safe area on root tabs with a hidden navigation bar
/// and tapers smoothly into the scroll canvas so scrolled cards/swatches never collide with the clock.
struct StatusBarScrimOverlay: View {
    let color: Color
    var fadeHeight: CGFloat = 14

    var body: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: 1)
                .background(
                    ZStack {
                        Rectangle()
                            .fill(.ultraThinMaterial)
                        color.opacity(0.94)
                    }
                    .ignoresSafeArea(edges: .top)
                )
            LinearGradient(
                colors: [color.opacity(0.94), color.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: fadeHeight)
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
    }
}

extension View {
    func trackHitGlass<S: InsettableShape>(
        in shape: S = Capsule(),
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        modifier(TrackHitGlassModifier(shape: shape, interactive: interactive, tint: tint))
    }

    func trackHitGlassButton(prominent: Bool = false, tint: Color? = nil) -> some View {
        modifier(TrackHitGlassButtonModifier(prominent: prominent, tint: tint))
    }

    func trackHitGlassID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        modifier(TrackHitGlassIDModifier(id: id, namespace: namespace))
    }

    func trackHitGlassUnion<ID: Hashable & Sendable>(id: ID, namespace: Namespace.ID) -> some View {
        modifier(TrackHitGlassUnionModifier(id: id, namespace: namespace))
    }

    func trackHitCard(
        palette: ResolvedPalette,
        isDark: Bool,
        cornerRadius: CGFloat = 20,
        elevated: Bool = false
    ) -> some View {
        modifier(
            TrackHitCardModifier(
                surface: elevated ? palette.surface2Color : palette.surfaceColor,
                border: palette.borderColor,
                isDark: isDark,
                cornerRadius: cornerRadius
            )
        )
    }
}

// MARK: - Static Editorial Ambient Backdrop (Zero Battery Loop, Subtle Refraction Depth)

struct AmbientBackdrop: View {
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        ZStack {
            palette.backgroundColor
                .ignoresSafeArea()

            // Static 3x3 MeshGradient gives Liquid Glass bars subtle organic refraction
            // with zero frame-loop battery impact during 90-minute gym sessions.
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    SIMD2<Float>(0.0, 0.0), SIMD2<Float>(0.5, 0.0), SIMD2<Float>(1.0, 0.0),
                    SIMD2<Float>(0.0, 0.5), SIMD2<Float>(0.5, 0.5), SIMD2<Float>(1.0, 0.5),
                    SIMD2<Float>(0.0, 1.0), SIMD2<Float>(0.5, 1.0), SIMD2<Float>(1.0, 1.0),
                ],
                colors: [
                    palette.backgroundColor,
                    palette.accentColor.opacity(isDark ? 0.14 : 0.055),
                    palette.backgroundColor,

                    palette.backgroundColor,
                    palette.backgroundColor,
                    palette.chartAccentColor.opacity(isDark ? 0.06 : 0.03),

                    palette.backgroundColor,
                    palette.backgroundColor,
                    palette.chartAccentColor.opacity(isDark ? 0.09 : 0.04),
                ]
            )
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Reusable Micro Components

struct MuscleTagPill: View {
    let group: String
    let isDark: Bool

    var body: some View {
        let style = MuscleTagPalette.colors(for: group, isDark: isDark)
        let label = MuscleTagPalette.titleCase(group.isEmpty ? "other" : group)
        Text(label.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .kerning(0.5)
            .foregroundStyle(Color(hex: style.foreground))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule(style: .continuous).fill(Color(hex: style.background)))
            .lineLimit(1)
    }
}

struct RangePillsControl: View {
    @Binding var selection: ChartRange
    var ranges: [ChartRange] = ChartRange.allCases
    let palette: ResolvedPalette
    let isDark: Bool
    @Namespace private var namespace

    var body: some View {
        TrackHitGlassGroup(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(ranges) { range in
                    let isSelected = selection == range
                    Button {
                        if selection != range {
                            HapticEngine.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                selection = range
                            }
                        }
                    } label: {
                        Text(range.label)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(isSelected ? palette.accentFgColor : palette.textMutedColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .background {
                                if isSelected {
                                    Capsule(style: .continuous)
                                        .fill(palette.accentColor)
                                        .matchedGeometryEffect(id: "activeRangePill", in: namespace)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                Capsule(style: .continuous)
                    .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.05))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(palette.borderColor.opacity(0.55), lineWidth: 0.6)
            )
        }
    }
}

struct AnimatedStatNumber: View {
    let text: String
    let font: Font
    let color: Color
    var monospaced: Bool = true

    var body: some View {
        Group {
            if monospaced {
                Text(text)
                    .font(font)
                    .monospacedDigit()
            } else {
                Text(text)
                    .font(font)
            }
        }
        .foregroundStyle(color)
        .contentTransition(.numericText())
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

struct SectionInfoHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let infoText: String?
    let palette: ResolvedPalette
    @State private var showInfo = false

    init(title: String, infoText: String? = nil, palette: ResolvedPalette) {
        self.title = title
        self.infoText = infoText
        self.palette = palette
    }

    private var buttonIdentifier: String {
        let slug = title.lowercased().replacingOccurrences(of: " ", with: "_")
        return "sectionInfo.button.\(slug)"
    }

    var body: some View {
        HStack(spacing: 2) {
            Text(title)
                .font(TrackHitTypography.sectionTitle())
                .kerning(-0.3)
                .foregroundStyle(palette.textColor)
            if let infoText = infoText {
                Button {
                    HapticEngine.selection()
                    showInfo.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textSubtleColor)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -10)
                .padding(.leading, -6)
                .accessibilityIdentifier(buttonIdentifier)
                .accessibilityLabel("About \(title)")
                .popover(isPresented: $showInfo) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(title)
                            .font(TrackHitTypography.cardTitle(size: 16))
                            .foregroundStyle(palette.textColor)
                        Text(infoText)
                            .font(.subheadline)
                            .foregroundStyle(palette.textMutedColor)
                            .lineLimit(nil)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(width: 280, alignment: .leading)
                    .fixedSize(horizontal: true, vertical: true)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("sectionInfo.popover")
                    .presentationBackground(colorScheme == .dark ? Color(hex: "#1C1C1E") : Color(hex: "#FFFFFF"))
                    .presentationCompactAdaptation(.popover)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.95

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct FlowWrapLayout: Layout {
    var spacing: CGFloat = 6
    var alignment: HorizontalAlignment = .leading

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = buildRows(maxWidth: maxWidth, subviews: subviews)
        let totalHeight = rows.reduce(CGFloat(0)) { $0 + $1.height } + max(0, CGFloat(rows.count - 1)) * spacing
        let widest = rows.map(\.width).max() ?? 0
        let resolvedWidth = maxWidth.isFinite
            ? (alignment == .leading ? min(widest, maxWidth) : maxWidth)
            : widest
        return CGSize(width: resolvedWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = buildRows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x: CGFloat
            switch alignment {
            case .center:
                x = bounds.minX + (bounds.width - row.width) / 2.0
            case .trailing:
                x = bounds.maxX - row.width
            default:
                x = bounds.minX
            }
            for item in row.items {
                item.subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct RowItem {
        let subview: LayoutSubview
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func buildRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let candidateWidth = current.items.isEmpty ? size.width : current.width + spacing + size.width
            if !current.items.isEmpty && candidateWidth > maxWidth {
                rows.append(current)
                current = Row(items: [RowItem(subview: subview, size: size)], width: size.width, height: size.height)
            } else {
                current.items.append(RowItem(subview: subview, size: size))
                current.width = candidateWidth
                current.height = max(current.height, size.height)
            }
        }
        if !current.items.isEmpty {
            rows.append(current)
        }
        return rows
    }
}
