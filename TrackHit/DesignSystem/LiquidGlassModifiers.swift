import SwiftUI
import TrackHitCore
import UIKit

// MARK: - Native iOS Typography (SF Pro + SF Pro Expanded)

enum TrackHitTypography {
    /// Expanded bold wordmark (`TRACKHIT`)
    static func brand(size: CGFloat) -> Font {
        .system(size: size, weight: .bold).width(.expanded)
    }

    /// Expanded bold hero & screen display titles
    static func display(size: CGFloat = 34) -> Font {
        .system(size: size, weight: .bold).width(.expanded)
    }

    /// Expanded bold screen heading
    static func screenTitle() -> Font {
        .system(size: 32, weight: .bold).width(.expanded)
    }

    /// Expanded bold section heading (Consistency, Strength, Progression, etc.)
    static func sectionTitle() -> Font {
        .system(size: 20, weight: .bold).width(.expanded)
    }

    /// Standard-width semibold card/exercise titles to avoid horizontal truncation in compact rows
    static func cardTitle(size: CGFloat = 19) -> Font {
        .system(size: size, weight: .semibold)
    }

    /// Expanded bold KPI & metric hero figures
    static func kpi(size: CGFloat = 28) -> Font {
        .system(size: size, weight: .bold).width(.expanded)
    }

    /// Expanded bold tactile plate-dial readout
    static func dialValue(size: CGFloat = 44) -> Font {
        .system(size: size, weight: .bold).width(.expanded)
    }

    /// Standard-width SF Pro for body copy, buttons, rows, and controls
    static func ui(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// Standard-width semibold SF Pro for live clocks and timers
    static func timer(size: CGFloat = 20) -> Font {
        .system(size: size, weight: .semibold)
    }

    /// Uppercase overline label (SF Pro Semibold)
    static func label() -> Font {
        .system(size: 11.5, weight: .semibold)
    }

    /// Adaptive metallic vertical gradient for SF Pro Expanded hero titles
    static func heroMetallicGradient(isDark: Bool) -> LinearGradient {
        if isDark {
            return LinearGradient(
                colors: [
                    Color(red: 0.90, green: 0.90, blue: 0.92), // #E5E5EA
                    Color(red: 0.35, green: 0.35, blue: 0.36), // #58585C
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(red: 0.24, green: 0.24, blue: 0.26), // #3D3D42
                    Color(red: 0.05, green: 0.05, blue: 0.06), // #0D0D0F
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

extension View {
    /// Overline label (e.g., "WORKOUTS", "THIS MONTH")
    func overlineStyle() -> some View {
        self
            .font(.system(size: 13, weight: .semibold))
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(Color(red: 0.43, green: 0.43, blue: 0.45))
    }

    /// Hero expanded title with metallic gradient
    func heroExpandedStyle(size: CGFloat = 46, isDark: Bool = true, highContrast: Bool = false) -> some View {
        self
            .font(.system(size: size, weight: .bold))
            .fontWidth(.expanded)
            .tracking(-0.5)
            .foregroundStyle(
                highContrast
                    ? AnyShapeStyle(isDark ? Color.white : Color.black)
                    : AnyShapeStyle(TrackHitTypography.heroMetallicGradient(isDark: isDark))
            )
    }

    /// Muted centered body copy
    func mutedBodyStyle() -> some View {
        self
            .font(.system(size: 17, weight: .regular))
            .lineSpacing(4)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(red: 0.49, green: 0.49, blue: 0.51))
    }

    /// Helper text beneath CTA
    func helperCaptionStyle() -> some View {
        self
            .font(.system(size: 15, weight: .regular))
            .foregroundStyle(Color(red: 0.39, green: 0.39, blue: 0.40))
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
                .background(.ultraThinMaterial, in: shape)
                .background {
                    if let tint {
                        shape.fill(tint.opacity(0.18))
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                }
        }
    }

    @available(iOS 26.0, *)
    private var resolvedGlass: Glass {
        var glass: Glass = .regular
        if let tint {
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
                if let tint {
                    content.buttonStyle(.glassProminent).tint(tint)
                } else {
                    content.buttonStyle(.glassProminent)
                }
            } else {
                content.buttonStyle(.glass)
            }
        } else {
            if prominent {
                if let tint {
                    content.buttonStyle(.borderedProminent).tint(tint)
                } else {
                    content.buttonStyle(.borderedProminent)
                }
            } else {
                content.buttonStyle(.bordered)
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
    let content: Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - High Contrast & Scroll Collapse Environment Flags

@MainActor
@Observable
final class TrackHitScrollCollapseState {
    var progress: CGFloat = 0
}

extension EnvironmentValues {
    @Entry var trackHitHighContrast: Bool = false
    @Entry var trackHitScrollCollapseState: TrackHitScrollCollapseState? = nil
}

// MARK: - Layered Depth Content Card (Specular Dark Rim + Dual-Layer Optical Shadows)

struct TrackHitCardModifier: ViewModifier {
    @Environment(\.trackHitHighContrast) private var highContrast
    let surface: Color
    let border: Color
    let isDark: Bool
    var cornerRadius: CGFloat = 20

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(surface)
                    if isDark {
                        // Whisper-subtle vertical sheen so obsidian cards read as sculpted surfaces
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(highContrast ? 0.05 : 0.035), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: {
                            if highContrast {
                                return isDark
                                    ? [Color.white.opacity(0.32), border.opacity(0.92), border.opacity(0.65)]
                                    : [border.opacity(0.92), border.opacity(0.95), Color.black.opacity(0.30)]
                            }
                            return isDark
                                ? [Color.white.opacity(0.18), border.opacity(0.45), Color.white.opacity(0.04)]
                                : [Color.black.opacity(0.08), Color.black.opacity(0.11), Color.black.opacity(0.16)]
                        }(),
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: highContrast ? (isDark ? 1.15 : 1.25) : (isDark ? 0.75 : 0.85)
                )
            }
            // Tight contact shadow
            .shadow(
                color: isDark
                    ? Color.black.opacity(highContrast ? 0.48 : 0.36)
                    : Color.black.opacity(highContrast ? 0.11 : 0.07),
                radius: isDark ? 2 : 2.5,
                x: 0,
                y: 1
            )
            // Soft ambient elevation shadow
            .shadow(
                color: isDark
                    ? Color.black.opacity(highContrast ? 0.56 : 0.44)
                    : Color.black.opacity(highContrast ? 0.14 : 0.10),
                radius: 16,
                x: 0,
                y: isDark ? 9 : 8
            )
    }
}

// MARK: - Progressive Scroll-Edge Fade

struct ScrollEdgeFadeOverlay: View {
    let edge: VerticalEdge
    let color: Color
    var height: CGFloat = 56

    var body: some View {
        VStack(spacing: 0) {
            if edge == .bottom {
                Spacer(minLength: 0)
            }
            LinearGradient(
                stops: edge == .top
                    ? [
                        .init(color: color.opacity(0.96), location: 0.00),
                        .init(color: color.opacity(0.62), location: 0.42),
                        .init(color: color.opacity(0.18), location: 0.76),
                        .init(color: color.opacity(0.00), location: 1.00),
                    ]
                    : [
                        .init(color: color.opacity(0.00), location: 0.00),
                        .init(color: color.opacity(0.18), location: 0.28),
                        .init(color: color.opacity(0.68), location: 0.66),
                        .init(color: color.opacity(0.98), location: 1.00),
                    ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height)
            if edge == .top {
                Spacer(minLength: 0)
            }
        }
        .ignoresSafeArea(edges: edge == .bottom ? .bottom : .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Soft top veil. Scrolled content dissolves seamlessly into the canvas under
/// a pinned heading and status bar with zero hard line or grey material haze.
struct SoftTopBlur: View {
    let tint: Color

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: tint.opacity(0.98), location: 0.00),
                .init(color: tint.opacity(0.92), location: 0.34),
                .init(color: tint.opacity(0.70), location: 0.54),
                .init(color: tint.opacity(0.34), location: 0.72),
                .init(color: tint.opacity(0.10), location: 0.87),
                .init(color: tint.opacity(0.00), location: 1.00),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Seamless bottom scrim anchored flush to the physical bottom edge of the display.
/// Paired with iOS 26's native `.scrollEdgeEffectStyle(.soft, for: .bottom)`, cards
/// stay 100% crisp above the floating Liquid Glass tab bar, softly breathe through
/// the glass capsule, and dissolve completely before the home-indicator strip.
struct SoftBottomBlur: View {
    let tint: Color
    var height: CGFloat = 144

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            LinearGradient(
                stops: [
                    .init(color: tint.opacity(0.00), location: 0.00),
                    .init(color: tint.opacity(0.05), location: 0.20),
                    .init(color: tint.opacity(0.24), location: 0.42),
                    .init(color: tint.opacity(0.64), location: 0.65),
                    .init(color: tint.opacity(0.92), location: 0.85),
                    .init(color: tint.opacity(1.00), location: 1.00),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height)
        }
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct TrackHitScrollOffsetReporter: ViewModifier {
    @Environment(\.trackHitScrollCollapseState) private var scrollState

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                let offset = max(0, geo.contentOffset.y + geo.contentInsets.top)
                let viewport = geo.containerSize.height > 1 ? geo.containerSize.height : geo.bounds.height
                let limit = max(
                    0,
                    geo.contentSize.height + geo.contentInsets.top + geo.contentInsets.bottom - viewport
                )
                let travel = min(64, limit)
                guard travel > 0.5 else { return 0 }
                let t = min(1, max(0, offset / travel))
                let smooth = t * t * (3 - 2 * t)
                return (smooth * 100).rounded() / 100
            } action: { _, newProgress in
                guard let scrollState, scrollState.progress != newProgress else { return }
                scrollState.progress = newProgress
            }
    }
}

/// Zero-flash layout that places a fixed-size title at `leadingInset` when `progress == 0`
/// and at exact horizontal center when `progress == 1` on frame 1 (no PreferenceKey feedback loop).
private struct PinnedHeadingTitleLayout: Layout {
    var progress: CGFloat
    var leadingInset: CGFloat = 20

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: 56)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let title = subviews.first else { return }
        let size = title.sizeThatFits(.unspecified)
        let restingX = bounds.minX + leadingInset
        let centeredX = bounds.midX - size.width / 2.0
        let x = restingX + (centeredX - restingX) * progress
        let y = bounds.minY + 4 - 2 * progress
        title.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
    }
}

/// Leaf view reading `scrollState.progress` so scroll updates never invalidate the whole screen modifier.
private struct PinnedHeadingTitleView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.trackHitHighContrast) private var highContrast
    let title: String
    let palette: ResolvedPalette
    let scrollState: TrackHitScrollCollapseState

    var body: some View {
        let progress = scrollState.progress
        let scale = 1.0 - (14.0 / 34.0) * progress
        let useSolid = highContrast || progress > 0.65

        PinnedHeadingTitleLayout(progress: progress, leadingInset: 20) {
            Text(title)
                .font(TrackHitTypography.display(size: 34))
                .tracking(-0.5 + 0.3 * progress)
                .foregroundStyle(
                    useSolid
                        ? AnyShapeStyle(palette.textColor)
                        : AnyShapeStyle(TrackHitTypography.heroMetallicGradient(isDark: colorScheme == .dark))
                )
                .shadow(color: palette.backgroundColor.opacity(0.85), radius: 6, y: 1)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .scaleEffect(scale, anchor: UnitPoint(x: 0.5 * progress, y: 0.5))
                .accessibilityAddTraits(.isHeader)
        }
        .allowsHitTesting(false)
    }
}

/// Pinned screen title. At rest it sits large and left. As the page scrolls it
/// eases via GPU scaleEffect to a smaller centered title in the frost, and emits
/// zero state updates once scrolled past 64pt.
struct TrackHitPinnedHeadingModifier<Trailing: View>: ViewModifier {
    let title: String
    let palette: ResolvedPalette
    let trailing: Trailing

    @State private var scrollState = TrackHitScrollCollapseState()

    init(title: String, palette: ResolvedPalette, trailing: Trailing) {
        self.title = title
        self.palette = palette
        self.trailing = trailing
    }

    func body(content: Content) -> some View {
        content
            .environment(\.trackHitScrollCollapseState, scrollState)
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    SoftTopBlur(tint: palette.backgroundColor)
                        .frame(height: 156)
                        .ignoresSafeArea(edges: .top)

                    ZStack(alignment: .top) {
                        PinnedHeadingTitleView(
                            title: title,
                            palette: palette,
                            scrollState: scrollState
                        )

                        HStack {
                            Spacer(minLength: 0)
                            trailing
                        }
                        .padding(.trailing, 16)
                        .padding(.top, 2)
                    }
                    .frame(height: 56)
                }
            }
            .background {
                NavigationBarHider(hidden: true)
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
    }
}

extension View {
    /// Reserve this much scroll padding so the first row sits just under the pinned title.
    func trackHitPinnedHeading<Trailing: View>(
        _ title: String,
        palette: ResolvedPalette,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        modifier(TrackHitPinnedHeadingModifier(title: title, palette: palette, trailing: trailing()))
    }

    func trackHitPinnedHeading(_ title: String, palette: ResolvedPalette) -> some View {
        modifier(TrackHitPinnedHeadingModifier(title: title, palette: palette, trailing: EmptyView()))
    }

    /// Root scroll views publish quantized 0..1 collapse progress so the pinned heading eases to center.
    func trackHitReportScrollOffset() -> some View {
        modifier(TrackHitScrollOffsetReporter())
    }

    /// iOS 26/27 draws a hard scroll-edge blur under the status bar by default.
    /// Root tabs draw their own feathered veil, so the system edge has to go.
    @ViewBuilder
    func trackHitHideHardTopEdge() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(true, for: .top)
        } else {
            self
        }
    }

    /// Native iOS 26 progressive soft variable blur at the bottom edge so scrolling
    /// transitions seamlessly behind the floating Liquid Glass tab bar.
    @ViewBuilder
    func trackHitSoftBottomEdge() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            self
        }
    }

    /// Pushed screens keep the system title, but the edge should fade, not cut.
    @ViewBuilder
    func trackHitSoftSystemEdge() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

/// UIKit backstop. SwiftUI's toolbar-hidden flag still leaves the iOS 26/27
/// navigation bar (centered title + hard glass edge) on screen.
/// Coordinates with `transitionCoordinator` so cancelling an interactive swipe-back
/// gesture never strands a pushed screen without its navigation bar.
struct NavigationBarHider: UIViewControllerRepresentable {
    var hidden: Bool

    func makeUIViewController(context: Context) -> Controller {
        Controller(hidden: hidden)
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.hidden = hidden
        controller.apply()
    }

    final class Controller: UIViewController {
        var hidden: Bool

        init(hidden: Bool) {
            self.hidden = hidden
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            if let coordinator = transitionCoordinator {
                coordinator.animate(alongsideTransition: nil) { [weak self] ctx in
                    if !ctx.isCancelled {
                        self?.apply()
                    }
                }
                coordinator.notifyWhenInteractionChanges { [weak self] ctx in
                    if !ctx.isCancelled {
                        self?.apply()
                    }
                }
            } else {
                apply()
            }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            apply()
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        func apply() {
            guard let nav = navigationController else { return }
            let host = parent
            let isCurrent = nav.topViewController === host || nav.topViewController === self
            guard isCurrent else { return }
            guard nav.isNavigationBarHidden != hidden else { return }
            nav.setNavigationBarHidden(hidden, animated: false)
        }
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

    /// Liquid Glass surface using `ConcentricRectangle` on iOS 26+ for elements near
    /// screen or sheet boundaries so corners optically align with the device/sheet curve.
    @ViewBuilder
    func trackHitConcentricGlass(
        fallbackRadius: CGFloat = 20,
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        if #available(iOS 26.0, *) {
            let shape = ConcentricRectangle(corners: .concentric(minimum: .fixed(fallbackRadius)), isUniform: true)
            let glass: Glass = {
                var value: Glass = .regular
                if let tint {
                    value = value.tint(tint)
                }
                if interactive {
                    value = value.interactive()
                }
                return value
            }()
            self
                .clipShape(shape)
                .glassEffect(glass, in: shape)
        } else {
            self
                .clipShape(.rect(cornerRadius: fallbackRadius))
                .trackHitGlass(
                    in: RoundedRectangle(cornerRadius: fallbackRadius, style: .continuous),
                    interactive: interactive,
                    tint: tint
                )
        }
    }

    /// Concentric rounded fill for buttons and cards positioned flush with screen/sheet bounds.
    @ViewBuilder
    func trackHitConcentricFill(
        _ color: Color,
        fallbackRadius: CGFloat = 18
    ) -> some View {
        if #available(iOS 26.0, *) {
            let shape = ConcentricRectangle(corners: .concentric(minimum: .fixed(fallbackRadius)), isUniform: true)
            self
                .background(color, in: shape)
                .contentShape(shape)
        } else {
            self
                .background(color, in: .rect(cornerRadius: fallbackRadius))
                .contentShape(.rect(cornerRadius: fallbackRadius))
        }
    }

    /// Native iOS 26 `.safeAreaBar` with automatic scroll-edge optical lensing,
    /// falling back gracefully to `.safeAreaInset` on iOS 18–25.
    @ViewBuilder
    func trackHitSafeAreaBar<BarContent: View>(
        edge: VerticalEdge = .top,
        spacing: CGFloat = 0,
        @ViewBuilder content: () -> BarContent
    ) -> some View {
        if #available(iOS 26.0, *) {
            self.safeAreaBar(edge: edge, spacing: spacing, content: content)
        } else {
            self.safeAreaInset(edge: edge, spacing: spacing, content: content)
        }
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
                    isDark ? Color.white.opacity(0.055) : Color.white.opacity(0.65),
                    palette.backgroundColor,

                    palette.backgroundColor,
                    palette.backgroundColor,
                    isDark ? Color.white.opacity(0.025) : Color.black.opacity(0.025),

                    palette.backgroundColor,
                    palette.backgroundColor,
                    isDark ? Color.white.opacity(0.035) : Color.white.opacity(0.45),
                ]
            )
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Reusable Micro Components

struct MuscleTagPill: View {
    @Environment(\.trackHitHighContrast) private var highContrast
    let group: String
    let isDark: Bool

    var body: some View {
        let style = MuscleTagPalette.colors(for: group, isDark: isDark, highContrast: highContrast)
        let label = MuscleTagPalette.titleCase(group.isEmpty ? "other" : group)
        Text(label.uppercased())
            .font(TrackHitTypography.ui(size: 10, weight: .bold))
            .kerning(0.5)
            .foregroundStyle(Color(hex: style.foreground))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(hex: style.background), in: .capsule)
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(
                        highContrast ? Color(hex: style.foreground).opacity(isDark ? 0.35 : 0.25) : Color.clear,
                        lineWidth: 0.75
                    )
            }
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }
}

/// Centered Full-Width Vernier Time Range Slider — visually & tactually matched
/// to `TactilePlateDialSheet.vernierRuler` (recessed metallic track well, fine/major
/// Vernier ticks spanning the full track symmetrically, glowing accent laser indicator
/// needle that glides smoothly on tap or horizontal drag with haptics + plate tick audio).
struct RangePillsControl: View {
    @Environment(\.trackHitHighContrast) private var highContrast
    @Binding var selection: ChartRange
    var ranges: [ChartRange] = ChartRange.allCases
    let palette: ResolvedPalette
    let isDark: Bool

    @State private var dragFraction: CGFloat?
    @State private var lastScrubTick: Int?

    private let subdivisions: Int = 6
    private let horizontalInset: CGFloat = 26

    private var totalIntervals: Int {
        max(1, (ranges.count - 1) * subdivisions)
    }

    private var selectedIndex: Int {
        ranges.firstIndex(of: selection) ?? 0
    }

    private func fraction(for index: Int) -> CGFloat {
        guard ranges.count > 1 else { return 0.5 }
        return CGFloat(index) / CGFloat(ranges.count - 1)
    }

    private func nearestRangeIndex(for fraction: CGFloat) -> Int {
        guard ranges.count > 1 else { return 0 }
        let raw = Int((Double(fraction) * Double(ranges.count - 1)).rounded())
        return min(ranges.count - 1, max(0, raw))
    }

    var body: some View {
        GeometryReader { geo in
            let usableWidth = max(1, geo.size.width - horizontalInset * 2)
            let activeFraction = dragFraction ?? fraction(for: selectedIndex)
            let activeRangeIndex = dragFraction.map { nearestRangeIndex(for: $0) } ?? selectedIndex
            let needleX = horizontalInset + usableWidth * activeFraction

            ZStack {
                // Recessed metallic track well matching TactilePlateDialSheet
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isDark ? Color.black.opacity(0.32) : palette.surface2Color.opacity(0.95))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                highContrast
                                    ? palette.borderStrongColor
                                    : palette.borderColor.opacity(isDark ? 0.48 : 0.85),
                                lineWidth: highContrast ? 1.0 : (isDark ? 0.65 : 0.9)
                            )
                    }

                // Full-width symmetrical Vernier ticks (centered edge-to-edge)
                Canvas { ctx, size in
                    let span = max(1, size.width - horizontalInset * 2)
                    let bottomY = size.height - 6
                    for tick in 0...totalIntervals {
                        let frac = CGFloat(tick) / CGFloat(totalIntervals)
                        let x = horizontalInset + span * frac
                        let isMajor = (tick % subdivisions == 0)
                        let stopIdx = tick / subdivisions
                        let isSelectedStop = isMajor && stopIdx == activeRangeIndex

                        let tickH: CGFloat = isMajor ? 18 : 10
                        let tickW: CGFloat = isMajor ? 2.1 : 1.2
                        let rect = CGRect(x: x - tickW / 2, y: bottomY - tickH, width: tickW, height: tickH)
                        let path = Path(roundedRect: rect, cornerRadius: tickW / 2)

                        let color: Color = isSelectedStop
                            ? palette.accentColor
                            : (isMajor
                                ? palette.textMutedColor
                                : palette.textSubtleColor.opacity(isDark ? 0.55 : 0.72))
                        ctx.fill(path, with: .color(color))
                    }
                }
                .allowsHitTesting(false)

                // Top Range Labels (non-interactive visual layer; touch handled cleanly by VernierSliderTouchOverlay)
                ForEach(Array(ranges.enumerated()), id: \.element.id) { idx, stop in
                    let x = horizontalInset + usableWidth * fraction(for: idx)
                    let isSelected = idx == activeRangeIndex

                    VStack(spacing: 0) {
                        Text(stop.label)
                            .font(TrackHitTypography.ui(size: isSelected ? 11.5 : 10.5, weight: isSelected ? .bold : .semibold))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? palette.accentColor : palette.textMutedColor)
                            .fixedSize()
                            .padding(.top, 8)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 58)
                    .position(x: x, y: 29)
                    .allowsHitTesting(false)
                }

                // Sliding Laser Precision Indicator Needle locked smoothly onto the Vernier tick band
                VStack(spacing: 1) {
                    Spacer(minLength: 0)
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 6))
                        .foregroundStyle(palette.accentColor)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(palette.accentColor)
                        .frame(width: 2.5, height: 22)
                        .shadow(color: palette.accentColor.opacity(0.55), radius: 4, x: 0, y: 0)
                }
                .padding(.bottom, 5)
                .frame(width: 12, height: 58)
                .position(x: needleX, y: 29)
                .allowsHitTesting(false)
                .animation(
                    dragFraction == nil ? .spring(response: 0.24, dampingFraction: 0.84) : nil,
                    value: needleX
                )

                // Dedicated UIKit touch overlay: locks exclusively on horizontal drags (just like UISlider)
                // while allowing vertical ScrollView swipes to pass straight through, plus instant 1-tap snapping.
                VernierSliderTouchOverlay(
                    horizontalInset: horizontalInset,
                    onTap: { clamped in
                        let idx = nearestRangeIndex(for: clamped)
                        guard ranges.indices.contains(idx) else { return }
                        let target = ranges[idx]
                        if selection != target {
                            HapticEngine.vernierTick(major: true)
                            PlateAudioEngine.shared.playWeightTick(major: true, isPlateMilestone: true)
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                                selection = target
                            }
                        } else {
                            HapticEngine.selection()
                        }
                    },
                    onScrubChanged: { clamped in
                        dragFraction = clamped
                        let tick = Int((Double(clamped) * Double(totalIntervals)).rounded())
                        if tick != lastScrubTick {
                            lastScrubTick = tick
                            let isMajor = (tick % subdivisions == 0)
                            HapticEngine.vernierTick(major: isMajor)
                            PlateAudioEngine.shared.playWeightTick(major: isMajor, isPlateMilestone: isMajor)
                        }
                    },
                    onScrubEnded: { clamped in
                        let idx = nearestRangeIndex(for: clamped)
                        let target = ranges.indices.contains(idx) ? ranges[idx] : selection
                        if target != selection {
                            HapticEngine.vernierTick(major: true)
                            PlateAudioEngine.shared.playWeightTick(major: true, isPlateMilestone: true)
                        }
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.84)) {
                            selection = target
                            dragFraction = nil
                        }
                        lastScrubTick = nil
                    }
                )
            }
        }
        .frame(height: 58)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time range")
        .accessibilityValue(selection.label)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                let next = min(ranges.count - 1, selectedIndex + 1)
                if ranges.indices.contains(next) { selection = ranges[next] }
            case .decrement:
                let prev = max(0, selectedIndex - 1)
                if ranges.indices.contains(prev) { selection = ranges[prev] }
            @unknown default:
                break
            }
        }
    }
}

/// UIKit touch recognizer overlay that behaves like native `UISlider` inside a vertical `ScrollView`:
/// - Horizontal (or shallow diagonal) pans win exclusively over the parent scroll view for 1:1 tracking.
/// - Steep vertical swipes yield immediately to the parent scroll view so page scrolling never sticks.
/// - Single taps snap immediately to the nearest stop.
private struct VernierSliderTouchOverlay: UIViewRepresentable {
    let horizontalInset: CGFloat
    let onTap: (CGFloat) -> Void
    let onScrubChanged: (CGFloat) -> Void
    let onScrubEnded: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = false

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = true
        pan.delegate = context.coordinator

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.require(toFail: pan)

        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: VernierSliderTouchOverlay

        init(parent: VernierSliderTouchOverlay) {
            self.parent = parent
        }

        private func clampedFraction(in view: UIView, x: CGFloat) -> CGFloat {
            let usable = max(1, view.bounds.width - parent.horizontalInset * 2)
            let raw = (x - parent.horizontalInset) / usable
            return min(1, max(0, raw))
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let view = pan.view else {
                return true
            }
            let velocity = pan.velocity(in: view)
            // Engage slider on horizontal & forgiving diagonal drags; yield steep vertical swipes to ScrollView
            return abs(velocity.x) >= abs(velocity.y) * 0.65
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // Once our horizontal pan begins, own the gesture exclusively so ScrollView cannot cancel it
            false
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // Require parent ScrollView's pan recognizer to wait for our horizontal/vertical decision
            // so horizontal slides never lose the race to vertical scrolling (keep edge-back swipes unaffected).
            guard gestureRecognizer is UIPanGestureRecognizer,
                  otherGestureRecognizer is UIPanGestureRecognizer,
                  !(otherGestureRecognizer is UIScreenEdgePanGestureRecognizer) else {
                return false
            }
            return true
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended, let view = recognizer.view else { return }
            let frac = clampedFraction(in: view, x: recognizer.location(in: view).x)
            parent.onTap(frac)
        }

        @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let frac = clampedFraction(in: view, x: recognizer.location(in: view).x)
            switch recognizer.state {
            case .began, .changed:
                parent.onScrubChanged(frac)
            case .ended, .cancelled, .failed:
                parent.onScrubEnded(frac)
            default:
                break
            }
        }
    }
}

struct AnimatedStatNumber: View {
    let text: String
    let font: Font
    let color: Color
    var monospaced: Bool = true

    var body: some View {
        Text(text)
            .font(monospaced ? font.monospacedDigit() : font)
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
        let slug = title.lowercased().replacing(" ", with: "_")
        return "sectionInfo.button.\(slug)"
    }

    var body: some View {
        HStack(spacing: 2) {
            Text(title)
                .font(TrackHitTypography.sectionTitle())
                .kerning(-0.3)
                .foregroundStyle(palette.textColor)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            if let infoText {
                Button {
                    HapticEngine.selection()
                    showInfo.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(palette.textSubtleColor)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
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
                            .font(TrackHitTypography.ui(size: 15))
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
