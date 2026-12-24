import SwiftUI

// MARK: - Zero-Allocation 120Hz Animatable Data

struct DumbbellAnimatableData: VectorArithmetic, Equatable, Sendable {
    var handleProgress: Double
    var plate0: Double
    var plate1: Double
    var plate2: Double
    var vernierOffset: Double
    var vernierOpacity: Double
    var settleOffsetY: Double
    var glintProgress: Double

    static let zero = DumbbellAnimatableData(
        handleProgress: 0,
        plate0: 0,
        plate1: 0,
        plate2: 0,
        vernierOffset: 0,
        vernierOpacity: 0,
        settleOffsetY: 0,
        glintProgress: 0
    )

    static func + (lhs: Self, rhs: Self) -> Self {
        Self(
            handleProgress: lhs.handleProgress + rhs.handleProgress,
            plate0: lhs.plate0 + rhs.plate0,
            plate1: lhs.plate1 + rhs.plate1,
            plate2: lhs.plate2 + rhs.plate2,
            vernierOffset: lhs.vernierOffset + rhs.vernierOffset,
            vernierOpacity: lhs.vernierOpacity + rhs.vernierOpacity,
            settleOffsetY: lhs.settleOffsetY + rhs.settleOffsetY,
            glintProgress: lhs.glintProgress + rhs.glintProgress
        )
    }

    static func += (lhs: inout Self, rhs: Self) {
        lhs.handleProgress += rhs.handleProgress
        lhs.plate0 += rhs.plate0
        lhs.plate1 += rhs.plate1
        lhs.plate2 += rhs.plate2
        lhs.vernierOffset += rhs.vernierOffset
        lhs.vernierOpacity += rhs.vernierOpacity
        lhs.settleOffsetY += rhs.settleOffsetY
        lhs.glintProgress += rhs.glintProgress
    }

    static func - (lhs: Self, rhs: Self) -> Self {
        Self(
            handleProgress: lhs.handleProgress - rhs.handleProgress,
            plate0: lhs.plate0 - rhs.plate0,
            plate1: lhs.plate1 - rhs.plate1,
            plate2: lhs.plate2 - rhs.plate2,
            vernierOffset: lhs.vernierOffset - rhs.vernierOffset,
            vernierOpacity: lhs.vernierOpacity - rhs.vernierOpacity,
            settleOffsetY: lhs.settleOffsetY - rhs.settleOffsetY,
            glintProgress: lhs.glintProgress - rhs.glintProgress
        )
    }

    static func -= (lhs: inout Self, rhs: Self) {
        lhs.handleProgress -= rhs.handleProgress
        lhs.plate0 -= rhs.plate0
        lhs.plate1 -= rhs.plate1
        lhs.plate2 -= rhs.plate2
        lhs.vernierOffset -= rhs.vernierOffset
        lhs.vernierOpacity -= rhs.vernierOpacity
        lhs.settleOffsetY -= rhs.settleOffsetY
        lhs.glintProgress -= rhs.glintProgress
    }

    mutating func scale(by rhs: Double) {
        handleProgress *= rhs
        plate0 *= rhs
        plate1 *= rhs
        plate2 *= rhs
        vernierOffset *= rhs
        vernierOpacity *= rhs
        settleOffsetY *= rhs
        glintProgress *= rhs
    }

    var magnitudeSquared: Double {
        let a = handleProgress * handleProgress + plate0 * plate0
        let b = plate1 * plate1 + plate2 * plate2
        let c = vernierOffset * vernierOffset + vernierOpacity * vernierOpacity
        let d = settleOffsetY * settleOffsetY + glintProgress * glintProgress
        return a + b + c + d
    }
}

// MARK: - 120Hz Pure SwiftUI Canvas Animated Dumbbell Logo

/// Renders TrackHit's cel-shaded stacked-plate dumbbell, diamond-knurled chrome bar,
/// and twin calibrated Vernier ruler tracks with 120Hz `Animatable` choreography.
/// Both Light Mode and Dark Mode render dark charcoal plates (never inverted white plates);
/// Dark Mode elevates the silhouette with crisp silver-slate rim highlights and a subtle
/// studio radial ambient glow.
struct AnimatedDumbbellLogoView: View, Animatable {
    let isDark: Bool
    let accentColor: Color

    var handleProgress: CGFloat
    private var plate0Progress: CGFloat
    private var plate1Progress: CGFloat
    private var plate2Progress: CGFloat
    var vernierOffset: CGFloat
    var vernierOpacity: Double
    var settleOffsetY: CGFloat
    var glintProgress: CGFloat

    var plateProgress: [CGFloat] {
        get { [plate0Progress, plate1Progress, plate2Progress] }
        set {
            plate0Progress = newValue.indices.contains(0) ? newValue[0] : 1
            plate1Progress = newValue.indices.contains(1) ? newValue[1] : 1
            plate2Progress = newValue.indices.contains(2) ? newValue[2] : 1
        }
    }

    init(
        isDark: Bool,
        accentColor: Color = Color(hex: "#4A7C9B"),
        handleProgress: CGFloat = 1,
        plateProgress: [CGFloat] = [1, 1, 1],
        vernierOffset: CGFloat = 0,
        vernierOpacity: Double = 1,
        settleOffsetY: CGFloat = 0,
        glintProgress: CGFloat = -0.4
    ) {
        self.isDark = isDark
        self.accentColor = accentColor
        self.handleProgress = handleProgress
        self.plate0Progress = plateProgress.indices.contains(0) ? plateProgress[0] : 1
        self.plate1Progress = plateProgress.indices.contains(1) ? plateProgress[1] : 1
        self.plate2Progress = plateProgress.indices.contains(2) ? plateProgress[2] : 1
        self.vernierOffset = vernierOffset
        self.vernierOpacity = vernierOpacity
        self.settleOffsetY = settleOffsetY
        self.glintProgress = glintProgress
    }

    var animatableData: DumbbellAnimatableData {
        get {
            DumbbellAnimatableData(
                handleProgress: Double(handleProgress),
                plate0: Double(plate0Progress),
                plate1: Double(plate1Progress),
                plate2: Double(plate2Progress),
                vernierOffset: Double(vernierOffset),
                vernierOpacity: vernierOpacity,
                settleOffsetY: Double(settleOffsetY),
                glintProgress: Double(glintProgress)
            )
        }
        set {
            handleProgress = CGFloat(newValue.handleProgress)
            plate0Progress = CGFloat(newValue.plate0)
            plate1Progress = CGFloat(newValue.plate1)
            plate2Progress = CGFloat(newValue.plate2)
            vernierOffset = CGFloat(newValue.vernierOffset)
            vernierOpacity = newValue.vernierOpacity
            settleOffsetY = CGFloat(newValue.settleOffsetY)
            glintProgress = CGFloat(newValue.glintProgress)
        }
    }

    var body: some View {
        Canvas(opaque: false, colorMode: .nonLinear, rendersAsynchronously: false) { context, size in
            guard size.width > 1, size.height > 1 else { return }
            let metrics = DumbbellMetrics(size: size, settleOffsetY: settleOffsetY)
            let palette = DumbbellRenderPalette(isDark: isDark, accentColor: accentColor)

            // 1. Subtle studio backlight (Dark) or grounding contact shadow (Light)
            drawBackdropEffects(in: &context, metrics: metrics, palette: palette)

            // 2. Twin calibrated Vernier ruler tick tracks beneath left & right plate stacks
            if vernierOpacity > 0.004 {
                drawVernierTracks(in: &context, metrics: metrics, palette: palette)
            }

            // 3. Back-to-front dumbbell assembly (End-caps -> Outer -> Mid -> Inner -> Collars -> Shaft)
            let p0 = plate0Progress
            let p1 = plate1Progress
            let p2 = plate2Progress

            let off0 = slideOffset(for: p0, distance: metrics.plateSlideDistance0)
            let off1 = slideOffset(for: p1, distance: metrics.plateSlideDistance1)
            let off2 = slideOffset(for: p2, distance: metrics.plateSlideDistance2)

            let alpha0 = plateAlpha(for: p0)
            let alpha1 = plateAlpha(for: p1)
            let alpha2 = plateAlpha(for: p2)

            if alpha2 > 0.004 {
                drawEndCap(in: &context, side: .left, metrics: metrics, palette: palette, offsetX: off2, alpha: alpha2)
                drawEndCap(in: &context, side: .right, metrics: metrics, palette: palette, offsetX: off2, alpha: alpha2)
                drawPlate(in: &context, side: .left, index: 2, metrics: metrics, palette: palette, offsetX: off2, alpha: alpha2)
                drawPlate(in: &context, side: .right, index: 2, metrics: metrics, palette: palette, offsetX: off2, alpha: alpha2)
            }

            if alpha1 > 0.004 {
                drawPlate(in: &context, side: .left, index: 1, metrics: metrics, palette: palette, offsetX: off1, alpha: alpha1)
                drawPlate(in: &context, side: .right, index: 1, metrics: metrics, palette: palette, offsetX: off1, alpha: alpha1)
            }

            if alpha0 > 0.004 {
                drawPlate(in: &context, side: .left, index: 0, metrics: metrics, palette: palette, offsetX: off0, alpha: alpha0)
                drawPlate(in: &context, side: .right, index: 0, metrics: metrics, palette: palette, offsetX: off0, alpha: alpha0)
            }

            // 4. Knurled chrome handle & inner chrome collars
            if handleProgress > 0.004 {
                drawHandleAssembly(in: &context, metrics: metrics, palette: palette)
            }

            // 5. Diagonal metallic specular glint clipped cleanly to the dumbbell silhouette
            if glintProgress > -0.35 && glintProgress < 1.35 {
                let silhouette = buildSilhouettePath(
                    metrics: metrics,
                    off0: off0, alpha0: alpha0,
                    off1: off1, alpha1: alpha1,
                    off2: off2, alpha2: alpha2
                )
                drawSpecularGlint(in: &context, metrics: metrics, palette: palette, silhouette: silhouette)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Animation Curve Helpers

    private func slideOffset(for progress: CGFloat, distance: CGFloat) -> CGFloat {
        // Allows subtle physical spring overshoot (~1.8pt inward seat) without clipping into collar.
        let raw = (1.0 - progress) * distance
        return max(-2.2, raw)
    }

    private func plateAlpha(for progress: CGFloat) -> Double {
        guard progress > 0.001 else { return 0 }
        return min(1.0, max(0.0, Double(progress) / 0.26))
    }

    // MARK: - 1. Studio Aura & Contact Shadows

    private func drawBackdropEffects(
        in context: inout GraphicsContext,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette
    ) {
        let assemblyPresence = min(
            1.0,
            max(Double(handleProgress) * 0.45, Double(max(plate0Progress, max(plate1Progress, plate2Progress))))
        )
        guard assemblyPresence > 0.01 else { return }

        if isDark {
            // Subtle luxury studio radial backlight so dark charcoal plates pop cleanly on obsidian #0B0E11
            let glowCenter = CGPoint(x: metrics.cx, y: metrics.cy - 4 * metrics.s)
            let glowRadius = 148 * metrics.s
            let glowRect = CGRect(
                x: glowCenter.x - glowRadius,
                y: glowCenter.y - glowRadius * 0.72,
                width: glowRadius * 2,
                height: glowRadius * 1.44
            )
            let studioGradient = Gradient(stops: [
                .init(color: Color(red: 0.74, green: 0.80, blue: 0.88).opacity(0.16 * assemblyPresence), location: 0.0),
                .init(color: palette.studioTint.opacity(0.11 * assemblyPresence), location: 0.42),
                .init(color: Color.clear, location: 1.0),
            ])
            context.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    studioGradient,
                    center: glowCenter,
                    startRadius: 8 * metrics.s,
                    endRadius: glowRadius
                )
            )
        } else {
            // Crisp grounding contact shadows directly beneath both plate stacks on warm stone
            let shadowStrength = min(1.0, max(0.0, Double(plate0Progress) * 0.5 + Double(plate2Progress) * 0.5))
            guard shadowStrength > 0.01 else { return }
            let shadowY = metrics.vernierY + 0.5 * metrics.s
            for side in [DumbbellSide.left, DumbbellSide.right] {
                let stackCenterX = metrics.cx + side.rawValue * 75 * metrics.s
                let rx: CGFloat = 37 * metrics.s
                let ry: CGFloat = 4.5 * metrics.s
                let rect = CGRect(x: stackCenterX - rx, y: shadowY - ry * 0.5, width: rx * 2, height: ry * 2)
                let grad = Gradient(stops: [
                    .init(color: Color.black.opacity(0.13 * shadowStrength), location: 0.0),
                    .init(color: Color.black.opacity(0.05 * shadowStrength), location: 0.58),
                    .init(color: Color.clear, location: 1.0),
                ])
                context.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        grad,
                        center: CGPoint(x: stackCenterX, y: shadowY + ry * 0.35),
                        startRadius: 2 * metrics.s,
                        endRadius: rx
                    )
                )
            }
        }
    }

    // MARK: - 2. Twin Calibrated Vernier Ruler Tracks

    private func drawVernierTracks(
        in context: inout GraphicsContext,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette
    ) {
        let clampedAlpha = min(1.0, max(0.0, vernierOpacity))
        let s = metrics.s
        // Grounded track depresses only subtly (15%) during the final plate weight settle
        let railY = metrics.vernierY + settleOffsetY * 0.15

        context.drawLayer { layerCtx in
            layerCtx.opacity = clampedAlpha

            for side in [DumbbellSide.left, DumbbellSide.right] {
                let sign = side.rawValue
                let innerTickX = metrics.cx + sign * metrics.vernierInnerX
                let outerTickX = metrics.cx + sign * metrics.vernierOuterX
                let minX = min(innerTickX, outerTickX)
                let maxX = max(innerTickX, outerTickX)
                let baselineMinX = minX - 5.5 * s
                let baselineMaxX = maxX + 5.5 * s

                // Tapered horizontal contact baseline
                var railPath = Path()
                railPath.move(to: CGPoint(x: baselineMinX, y: railY))
                railPath.addLine(to: CGPoint(x: baselineMaxX, y: railY))
                layerCtx.stroke(
                    railPath,
                    with: .color(palette.vernierBaseline),
                    style: StrokeStyle(lineWidth: 1.45 * s, lineCap: .round)
                )

                // Clipped sliding Vernier ticks (11 ticks: indices 0, 5, 10 are major)
                let tickClip = CGRect(
                    x: baselineMinX - 1.5 * s,
                    y: railY - 1.0 * s,
                    width: (baselineMaxX - baselineMinX) + 3.0 * s,
                    height: 18.0 * s
                )
                layerCtx.drawLayer { tickCtx in
                    tickCtx.clip(to: Path(tickClip))

                    // Symmetric horizontal caliper sweep toward center lock
                    let sweepShift = sign * vernierOffset * 24.0 * s
                    let span = maxX - minX
                    let step = span / 10.0

                    var majorPath = Path()
                    var minorPath = Path()

                    for i in 0...10 {
                        let tx = minX + CGFloat(i) * step + sweepShift
                        let isMajor = (i == 0 || i == 5 || i == 10)
                        let tickLen = (isMajor ? 11.2 : 6.4) * s

                        if isMajor {
                            majorPath.move(to: CGPoint(x: tx, y: railY))
                            majorPath.addLine(to: CGPoint(x: tx, y: railY + tickLen))
                        } else {
                            minorPath.move(to: CGPoint(x: tx, y: railY))
                            minorPath.addLine(to: CGPoint(x: tx, y: railY + tickLen))
                        }
                    }

                    tickCtx.stroke(
                        minorPath,
                        with: .color(palette.vernierMinor),
                        style: StrokeStyle(lineWidth: 1.25 * s, lineCap: .butt)
                    )
                    tickCtx.stroke(
                        majorPath,
                        with: .color(palette.vernierMajor),
                        style: StrokeStyle(lineWidth: 1.65 * s, lineCap: .butt)
                    )
                }
            }
        }
    }

    // MARK: - 3. Outer Collar End-Cap (No Text)

    private func drawEndCap(
        in context: inout GraphicsContext,
        side: DumbbellSide,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette,
        offsetX: CGFloat,
        alpha: Double
    ) {
        let s = metrics.s
        let sign = side.rawValue
        let cy = metrics.cy
        let shift = sign * offsetX

        let flangeInnerX = metrics.cx + sign * (metrics.plate2OuterX - 2.0 * s) + shift
        let flangeOuterX = metrics.cx + sign * metrics.endCapFlangeX + shift
        let bossOuterX = metrics.cx + sign * metrics.endCapBossX + shift

        let flangeRy = metrics.endCapFlangeHalfH
        let bossRy = metrics.endCapBossHalfH
        let flangeRx = 3.2 * s
        let bossRx = 3.6 * s

        let flangePath = makeCylinderSlicePath(
            innerX: flangeInnerX,
            outerX: flangeOuterX,
            cy: cy,
            ry: flangeRy,
            innerRx: metrics.plateRx,
            outerRx: flangeRx,
            sideSign: sign,
            innerBowsOutward: true
        )
        let bossPath = makeCylinderSlicePath(
            innerX: flangeOuterX - sign * 1.5 * s,
            outerX: bossOuterX,
            cy: cy,
            ry: bossRy,
            innerRx: flangeRx,
            outerRx: bossRx,
            sideSign: sign,
            innerBowsOutward: true
        )

        context.drawLayer { layerCtx in
            layerCtx.opacity = alpha

            // Base flange fill
            let capGrad = Gradient(stops: [
                .init(color: palette.endCapTop, location: 0.0),
                .init(color: palette.endCapMid, location: 0.48),
                .init(color: palette.endCapBottom, location: 1.0),
            ])
            layerCtx.fill(
                flangePath,
                with: .linearGradient(
                    capGrad,
                    startPoint: CGPoint(x: flangeOuterX, y: cy - flangeRy),
                    endPoint: CGPoint(x: flangeOuterX, y: cy + flangeRy)
                )
            )
            layerCtx.stroke(
                flangePath,
                with: .color(palette.seamDark),
                style: StrokeStyle(lineWidth: 1.15 * s, lineJoin: .round)
            )

            // Outer beveled boss fill + subtle diagonal cel highlight (strictly NO text)
            layerCtx.fill(
                bossPath,
                with: .linearGradient(
                    capGrad,
                    startPoint: CGPoint(x: bossOuterX, y: cy - bossRy),
                    endPoint: CGPoint(x: bossOuterX, y: cy + bossRy)
                )
            )

            layerCtx.drawLayer { bossClip in
                bossClip.clip(to: bossPath)
                let bandRect = CGRect(
                    x: min(flangeOuterX, bossOuterX) - 6 * s,
                    y: cy - bossRy * 0.56,
                    width: abs(bossOuterX - flangeOuterX) + 12 * s,
                    height: bossRy * 0.42
                )
                bossClip.fill(Path(bandRect), with: .color(palette.endCapSheen))

                let lowerShadowRect = CGRect(
                    x: min(flangeOuterX, bossOuterX) - 6 * s,
                    y: cy + bossRy * 0.28,
                    width: abs(bossOuterX - flangeOuterX) + 12 * s,
                    height: bossRy * 0.48
                )
                bossClip.fill(Path(lowerShadowRect), with: .color(palette.plateDeepShadow))
            }

            // Crisp outer contour + Dark Mode silver-slate rim light
            layerCtx.stroke(
                bossPath,
                with: .color(palette.seamDark),
                style: StrokeStyle(lineWidth: 1.2 * s, lineJoin: .round)
            )

            var rimArc = Path()
            rimArc.move(to: CGPoint(x: bossOuterX, y: cy - bossRy + 1.5 * s))
            addHalfEllipseArc(
                to: &rimArc,
                centerX: bossOuterX - sign * 0.7 * s,
                centerY: cy,
                rx: bossRx,
                ry: bossRy - 1.5 * s,
                bowSign: sign,
                topToBottom: true
            )
            layerCtx.stroke(
                rimArc,
                with: .color(palette.darkModeOuterRim),
                style: StrokeStyle(lineWidth: (isDark ? 1.25 : 0.8) * s, lineCap: .round)
            )
        }
    }

    // MARK: - 4. Cel-Shaded Stacked Beveled Plate

    private func drawPlate(
        in context: inout GraphicsContext,
        side: DumbbellSide,
        index: Int,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette,
        offsetX: CGFloat,
        alpha: Double
    ) {
        let s = metrics.s
        let sign = side.rawValue
        let cy = metrics.cy
        let ry = metrics.plateHalfH
        let rx = metrics.plateRx
        let shift = sign * offsetX

        let (baseInner, baseOuter) = metrics.plateBounds(index: index)
        let innerX = metrics.cx + sign * baseInner + shift
        let outerX = metrics.cx + sign * baseOuter + shift

        // Full 3D cylindrical plate body (includes inner elliptical disc so sliding plates read as solid iron)
        let bodyPath = makeCylinderSlicePath(
            innerX: innerX,
            outerX: outerX,
            cy: cy,
            ry: ry,
            innerRx: rx,
            outerRx: rx,
            sideSign: sign,
            innerBowsOutward: false
        )

        // Barrel-only clip (excludes inner flat face on Plate 0 so cel bands wrap only the cylindrical rim)
        let barrelInnerX = index > 0 ? innerX - sign * 1.0 * s : innerX
        let barrelPath = makeCylinderSlicePath(
            innerX: barrelInnerX,
            outerX: outerX,
            cy: cy,
            ry: ry,
            innerRx: rx,
            outerRx: rx,
            sideSign: sign,
            innerBowsOutward: true
        )

        let innerFaceRect = CGRect(
            x: innerX - rx,
            y: cy - ry,
            width: rx * 2,
            height: ry * 2
        )
        let innerFacePath = Path(ellipseIn: innerFaceRect)

        context.drawLayer { layerCtx in
            layerCtx.opacity = alpha

            // Base dark charcoal vertical body gradient
            let bodyGradient = Gradient(stops: [
                .init(color: palette.plateTop, location: 0.0),
                .init(color: palette.plateMid, location: 0.45),
                .init(color: palette.plateLow, location: 0.82),
                .init(color: palette.plateBottomBounce, location: 1.0),
            ])
            layerCtx.fill(
                bodyPath,
                with: .linearGradient(
                    bodyGradient,
                    startPoint: CGPoint(x: innerX, y: cy - ry),
                    endPoint: CGPoint(x: innerX, y: cy + ry)
                )
            )

            // Cel-shaded diagonal sheen band + lower underside shadow clipped cleanly to the barrel
            layerCtx.drawLayer { barrelCtx in
                barrelCtx.clip(to: barrelPath)
                drawPlateCelBands(
                    in: &barrelCtx,
                    sign: sign,
                    shift: shift,
                    metrics: metrics,
                    palette: palette
                )
            }

            // Inner flat elliptical face (prominently visible on Plate 0 and on Plates 1/2 mid-slide)
            let faceGrad = Gradient(stops: [
                .init(color: palette.innerFaceTop, location: 0.0),
                .init(color: palette.innerFaceMid, location: 0.55),
                .init(color: palette.innerFaceBottom, location: 1.0),
            ])
            layerCtx.fill(
                innerFacePath,
                with: .linearGradient(
                    faceGrad,
                    startPoint: CGPoint(x: innerX, y: cy - ry),
                    endPoint: CGPoint(x: innerX, y: cy + ry)
                )
            )

            // Recessed shadow ring on Plate 0's inner face right behind the chrome collar
            if index == 0 {
                let collarShadowRect = CGRect(
                    x: innerX - rx * 0.62,
                    y: cy - metrics.collarHalfH * 1.18,
                    width: rx * 1.24,
                    height: metrics.collarHalfH * 2.36
                )
                layerCtx.fill(Path(ellipseIn: collarShadowRect), with: .color(palette.collarFaceShadow))
            }

            // Crisp specular chamfer bevel separating inner face from barrel
            var innerRimArc = Path()
            innerRimArc.move(to: CGPoint(x: innerX, y: cy - ry + 1.0 * s))
            addHalfEllipseArc(
                to: &innerRimArc,
                centerX: innerX,
                centerY: cy,
                rx: rx,
                ry: ry - 1.0 * s,
                bowSign: sign,
                topToBottom: true
            )
            layerCtx.stroke(
                innerRimArc,
                with: .color(palette.plateRimHighlight),
                style: StrokeStyle(lineWidth: (isDark ? 1.25 : 0.95) * s, lineCap: .round)
            )

            // Crisp plate-to-plate bevel seam groove & rim light along the outer curved edge
            var outerRimArc = Path()
            outerRimArc.move(to: CGPoint(x: outerX, y: cy - ry + 0.8 * s))
            addHalfEllipseArc(
                to: &outerRimArc,
                centerX: outerX,
                centerY: cy,
                rx: rx,
                ry: ry - 0.8 * s,
                bowSign: sign,
                topToBottom: true
            )

            if index < 2 {
                // Dark machined chamfer groove separating this plate from the next outer plate
                layerCtx.stroke(
                    outerRimArc,
                    with: .color(palette.seamDark),
                    style: StrokeStyle(lineWidth: 2.3 * s, lineCap: .round)
                )
                // Bright crisp inner-bevel catchlight hugging the groove
                var grooveHighlight = Path()
                grooveHighlight.move(to: CGPoint(x: outerX - sign * 1.3 * s, y: cy - ry + 2.0 * s))
                addHalfEllipseArc(
                    to: &grooveHighlight,
                    centerX: outerX - sign * 1.3 * s,
                    centerY: cy,
                    rx: rx,
                    ry: ry - 2.0 * s,
                    bowSign: sign,
                    topToBottom: true
                )
                layerCtx.stroke(
                    grooveHighlight,
                    with: .color(palette.plateSeamHighlight),
                    style: StrokeStyle(lineWidth: (isDark ? 1.15 : 0.85) * s, lineCap: .round)
                )
            } else {
                // Outermost plate rim: crisp silver-slate studio edge light in Dark Mode
                layerCtx.stroke(
                    outerRimArc,
                    with: .color(palette.darkModeOuterRim),
                    style: StrokeStyle(lineWidth: (isDark ? 1.35 : 0.8) * s, lineCap: .round)
                )
            }

            // Crisp architectural contour stroke (subtle silver top bevel in Dark Mode + crisp ink outline)
            layerCtx.stroke(
                bodyPath,
                with: .color(palette.plateOutline),
                style: StrokeStyle(lineWidth: 1.15 * s, lineJoin: .round)
            )

            if isDark {
                var topBevel = Path()
                topBevel.move(to: CGPoint(x: innerX, y: cy - ry + 0.55 * s))
                topBevel.addLine(to: CGPoint(x: outerX, y: cy - ry + 0.55 * s))
                layerCtx.stroke(
                    topBevel,
                    with: .color(palette.darkModeTopRim),
                    style: StrokeStyle(lineWidth: 1.05 * s, lineCap: .round)
                )
            }
        }
    }

    private func drawPlateCelBands(
        in context: inout GraphicsContext,
        sign: CGFloat,
        shift: CGFloat,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette
    ) {
        let cy = metrics.cy
        let ry = metrics.plateHalfH
        let outerRefX = metrics.cx + sign * (metrics.plate2OuterX + metrics.plateRx) + shift
        let innerRefX = metrics.cx + sign * (metrics.plate0InnerX - metrics.plateRx) + shift
        let refSpan = abs(outerRefX - innerRefX)

        // Continuous diagonal chevron sheen band sloping downward toward the center handle
        let sheenTopOuterY = cy - ry * 0.46
        let sheenTopInnerY = sheenTopOuterY + refSpan * 0.25
        let sheenThickness = ry * 0.27

        var sheenPath = Path()
        sheenPath.move(to: CGPoint(x: outerRefX, y: sheenTopOuterY))
        sheenPath.addLine(to: CGPoint(x: innerRefX, y: sheenTopInnerY))
        sheenPath.addLine(to: CGPoint(x: innerRefX, y: sheenTopInnerY + sheenThickness))
        sheenPath.addLine(to: CGPoint(x: outerRefX, y: sheenTopOuterY + sheenThickness))
        sheenPath.closeSubpath()
        context.fill(sheenPath, with: .color(palette.plateCelSheen))

        // Narrower upper-crest specular cel ribbon for crisp machined top bevel
        let crestTopOuterY = cy - ry * 0.94
        let crestTopInnerY = crestTopOuterY + refSpan * 0.08
        var crestPath = Path()
        crestPath.move(to: CGPoint(x: outerRefX, y: crestTopOuterY))
        crestPath.addLine(to: CGPoint(x: innerRefX, y: crestTopInnerY))
        crestPath.addLine(to: CGPoint(x: innerRefX, y: crestTopInnerY + ry * 0.10))
        crestPath.addLine(to: CGPoint(x: outerRefX, y: crestTopOuterY + ry * 0.10))
        crestPath.closeSubpath()
        context.fill(crestPath, with: .color(palette.plateTopCrest))

        // Deep underside cel shadow band
        let shadowTopOuterY = cy + ry * 0.36
        let shadowTopInnerY = shadowTopOuterY + refSpan * 0.16
        let shadowThickness = ry * 0.44

        var shadowPath = Path()
        shadowPath.move(to: CGPoint(x: outerRefX, y: shadowTopOuterY))
        shadowPath.addLine(to: CGPoint(x: innerRefX, y: shadowTopInnerY))
        shadowPath.addLine(to: CGPoint(x: innerRefX, y: shadowTopInnerY + shadowThickness))
        shadowPath.addLine(to: CGPoint(x: outerRefX, y: shadowTopOuterY + shadowThickness))
        shadowPath.closeSubpath()
        context.fill(shadowPath, with: .color(palette.plateDeepShadow))
    }

    // MARK: - 5. Knurled Chrome Handle & Inner Collars

    private func drawHandleAssembly(
        in context: inout GraphicsContext,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette
    ) {
        let s = metrics.s
        let clamped = min(1.0, max(0.0, handleProgress))
        let alpha = min(1.0, Double(clamped) / 0.42)

        // Smooth horizontal reveal expanding outward from bar center
        let revealHalfW = (metrics.collarOuterX + 8 * s) * (0.14 + 0.86 * clamped)
        let clipRect = CGRect(
            x: metrics.cx - revealHalfW,
            y: metrics.cy - metrics.collarHalfH - 6 * s,
            width: revealHalfW * 2,
            height: (metrics.collarHalfH + 6 * s) * 2
        )

        context.drawLayer { layerCtx in
            layerCtx.opacity = alpha
            layerCtx.clip(to: Path(clipRect))

            // Draw inner chrome collars first so center shaft sockets cleanly into them
            drawInnerCollar(in: &layerCtx, side: .left, metrics: metrics, palette: palette)
            drawInnerCollar(in: &layerCtx, side: .right, metrics: metrics, palette: palette)

            // Draw diamond-knurled chrome shaft spanning between collars
            drawChromeShaft(in: &layerCtx, metrics: metrics, palette: palette)
        }
    }

    private func drawInnerCollar(
        in context: inout GraphicsContext,
        side: DumbbellSide,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette
    ) {
        let s = metrics.s
        let sign = side.rawValue
        let cy = metrics.cy
        let ry = metrics.collarHalfH
        let rx = metrics.collarRx

        let innerX = metrics.cx + sign * metrics.collarInnerX
        let outerX = metrics.cx + sign * metrics.collarOuterX

        let collarBody = makeCylinderSlicePath(
            innerX: innerX,
            outerX: outerX,
            cy: cy,
            ry: ry,
            innerRx: rx,
            outerRx: rx * 1.15,
            sideSign: sign,
            innerBowsOutward: false
        )

        let chromeGradient = Gradient(stops: [
            .init(color: Color(red: 0.24, green: 0.27, blue: 0.31), location: 0.0),
            .init(color: Color(red: 0.96, green: 0.98, blue: 1.0), location: 0.22),
            .init(color: Color(red: 0.82, green: 0.86, blue: 0.90), location: 0.42),
            .init(color: Color(red: 0.14, green: 0.16, blue: 0.19), location: 0.64),
            .init(color: Color(red: 0.72, green: 0.76, blue: 0.82), location: 0.86),
            .init(color: Color(red: 0.26, green: 0.29, blue: 0.34), location: 1.0),
        ])

        context.fill(
            collarBody,
            with: .linearGradient(
                chromeGradient,
                startPoint: CGPoint(x: innerX, y: cy - ry),
                endPoint: CGPoint(x: innerX, y: cy + ry)
            )
        )

        // Inner elliptical face facing the center bar
        let faceRect = CGRect(x: innerX - rx, y: cy - ry, width: rx * 2, height: ry * 2)
        let facePath = Path(ellipseIn: faceRect)
        let faceGrad = Gradient(stops: [
            .init(color: Color(red: 0.86, green: 0.89, blue: 0.93), location: 0.0),
            .init(color: Color(red: 0.36, green: 0.40, blue: 0.46), location: 0.55),
            .init(color: Color(red: 0.16, green: 0.18, blue: 0.22), location: 1.0),
        ])
        context.fill(
            facePath,
            with: .linearGradient(
                faceGrad,
                startPoint: CGPoint(x: innerX, y: cy - ry),
                endPoint: CGPoint(x: innerX, y: cy + ry)
            )
        )

        // Subtle dark bevel socket where shaft enters collar
        let socketRect = CGRect(
            x: innerX - rx * 0.52,
            y: cy - metrics.shaftHalfH * 1.08,
            width: rx * 1.04,
            height: metrics.shaftHalfH * 2.16
        )
        context.fill(Path(ellipseIn: socketRect), with: .color(Color.black.opacity(0.42)))

        // Crisp collar rim outline
        context.stroke(
            collarBody,
            with: .color(palette.chromeOutline),
            style: StrokeStyle(lineWidth: 1.1 * s, lineJoin: .round)
        )

        var collarEdge = Path()
        collarEdge.move(to: CGPoint(x: innerX, y: cy - ry + 0.8 * s))
        addHalfEllipseArc(
            to: &collarEdge,
            centerX: innerX,
            centerY: cy,
            rx: rx,
            ry: ry - 0.8 * s,
            bowSign: sign,
            topToBottom: true
        )
        context.stroke(
            collarEdge,
            with: .color(Color.white.opacity(isDark ? 0.72 : 0.55)),
            style: StrokeStyle(lineWidth: 0.9 * s, lineCap: .round)
        )
    }

    private func drawChromeShaft(
        in context: inout GraphicsContext,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette
    ) {
        let s = metrics.s
        let cy = metrics.cy
        let halfH = metrics.shaftHalfH
        let leftX = metrics.cx - metrics.collarInnerX - 1.0 * s
        let rightX = metrics.cx + metrics.collarInnerX + 1.0 * s

        let shaftRect = CGRect(x: leftX, y: cy - halfH, width: rightX - leftX, height: halfH * 2)
        let shaftPath = Path(roundedRect: shaftRect, cornerRadius: 1.2 * s)

        // Studio cylindrical chrome reflection gradient
        let shaftGradient = Gradient(stops: [
            .init(color: Color(red: 0.22, green: 0.25, blue: 0.29), location: 0.0),
            .init(color: Color(red: 0.98, green: 0.99, blue: 1.0), location: 0.24),
            .init(color: Color(red: 0.84, green: 0.88, blue: 0.92), location: 0.44),
            .init(color: Color(red: 0.16, green: 0.18, blue: 0.22), location: 0.68),
            .init(color: Color(red: 0.76, green: 0.80, blue: 0.86), location: 0.88),
            .init(color: Color(red: 0.28, green: 0.31, blue: 0.36), location: 1.0),
        ])

        context.fill(
            shaftPath,
            with: .linearGradient(
                shaftGradient,
                startPoint: CGPoint(x: metrics.cx, y: cy - halfH),
                endPoint: CGPoint(x: metrics.cx, y: cy + halfH)
            )
        )

        // Precision 45-degree diamond knurling across the central grip zone
        let knurlLeft = metrics.cx - metrics.knurlHalfW
        let knurlRight = metrics.cx + metrics.knurlHalfW
        let knurlRect = CGRect(
            x: knurlLeft,
            y: cy - halfH + 0.8 * s,
            width: knurlRight - knurlLeft,
            height: halfH * 2 - 1.6 * s
        )

        context.drawLayer { knurlCtx in
            knurlCtx.clip(to: Path(knurlRect))

            // Slight steel-grey tonal base so diamond facets pop crisply
            knurlCtx.fill(
                Path(knurlRect),
                with: .color(Color(red: 0.36, green: 0.40, blue: 0.45).opacity(isDark ? 0.28 : 0.24))
            )

            let step = 3.7 * s
            guard step > 0.1 else { return }
            let h = knurlRect.height
            let startX = knurlRect.minX - h
            let endX = knurlRect.maxX + h

            var darkGrooves = Path()
            var lightFacets = Path()
            let highlightOffset = 0.85 * s

            var x = startX
            while x <= endX {
                // +45 degree diagonal
                darkGrooves.move(to: CGPoint(x: x, y: knurlRect.minY))
                darkGrooves.addLine(to: CGPoint(x: x + h, y: knurlRect.maxY))
                lightFacets.move(to: CGPoint(x: x, y: knurlRect.minY + highlightOffset))
                lightFacets.addLine(to: CGPoint(x: x + h, y: knurlRect.maxY + highlightOffset))

                // -45 degree diagonal
                darkGrooves.move(to: CGPoint(x: x, y: knurlRect.maxY))
                darkGrooves.addLine(to: CGPoint(x: x + h, y: knurlRect.minY))
                lightFacets.move(to: CGPoint(x: x, y: knurlRect.maxY + highlightOffset))
                lightFacets.addLine(to: CGPoint(x: x + h, y: knurlRect.minY + highlightOffset))

                x += step
            }

            knurlCtx.stroke(
                darkGrooves,
                with: .color(Color(red: 0.08, green: 0.10, blue: 0.12).opacity(0.66)),
                style: StrokeStyle(lineWidth: 0.85 * s)
            )
            knurlCtx.stroke(
                lightFacets,
                with: .color(Color.white.opacity(isDark ? 0.62 : 0.56)),
                style: StrokeStyle(lineWidth: 0.72 * s)
            )

            // Cylindrical shading overlay wrapping the diamond knurling in 3D light
            let wrapGradient = Gradient(stops: [
                .init(color: Color.black.opacity(0.42), location: 0.0),
                .init(color: Color.white.opacity(0.32), location: 0.26),
                .init(color: Color.clear, location: 0.50),
                .init(color: Color.black.opacity(0.46), location: 0.72),
                .init(color: Color.white.opacity(0.18), location: 0.90),
                .init(color: Color.black.opacity(0.35), location: 1.0),
            ])
            knurlCtx.fill(
                Path(knurlRect),
                with: .linearGradient(
                    wrapGradient,
                    startPoint: CGPoint(x: metrics.cx, y: knurlRect.minY),
                    endPoint: CGPoint(x: metrics.cx, y: knurlRect.maxY)
                )
            )
        }

        // Crisp machined boundary rings between smooth chrome sleeves and diamond knurling
        var rings = Path()
        rings.move(to: CGPoint(x: knurlLeft, y: cy - halfH + 0.5 * s))
        rings.addLine(to: CGPoint(x: knurlLeft, y: cy + halfH - 0.5 * s))
        rings.move(to: CGPoint(x: knurlRight, y: cy - halfH + 0.5 * s))
        rings.addLine(to: CGPoint(x: knurlRight, y: cy + halfH - 0.5 * s))
        context.stroke(
            rings,
            with: .color(Color.black.opacity(0.48)),
            style: StrokeStyle(lineWidth: 0.95 * s)
        )

        // Crisp top & bottom shaft contour strokes
        var shaftBorders = Path()
        shaftBorders.move(to: CGPoint(x: leftX, y: cy - halfH))
        shaftBorders.addLine(to: CGPoint(x: rightX, y: cy - halfH))
        shaftBorders.move(to: CGPoint(x: leftX, y: cy + halfH))
        shaftBorders.addLine(to: CGPoint(x: rightX, y: cy + halfH))
        context.stroke(
            shaftBorders,
            with: .color(palette.chromeOutline),
            style: StrokeStyle(lineWidth: 1.1 * s)
        )
    }

    // MARK: - 6. Clipped Diagonal Specular Glint Sweep

    private func buildSilhouettePath(
        metrics: DumbbellMetrics,
        off0: CGFloat, alpha0: Double,
        off1: CGFloat, alpha1: Double,
        off2: CGFloat, alpha2: Double
    ) -> Path {
        var path = Path()
        let cy = metrics.cy
        let ry = metrics.plateHalfH
        let rx = metrics.plateRx
        let s = metrics.s

        if handleProgress > 0.01 {
            let leftX = metrics.cx - metrics.collarInnerX - 1.0 * s
            let rightX = metrics.cx + metrics.collarInnerX + 1.0 * s
            path.addRect(CGRect(x: leftX, y: cy - metrics.shaftHalfH, width: rightX - leftX, height: metrics.shaftHalfH * 2))

            for side in [DumbbellSide.left, DumbbellSide.right] {
                let sign = side.rawValue
                let collarPath = makeCylinderSlicePath(
                    innerX: metrics.cx + sign * metrics.collarInnerX,
                    outerX: metrics.cx + sign * metrics.collarOuterX,
                    cy: cy,
                    ry: metrics.collarHalfH,
                    innerRx: metrics.collarRx,
                    outerRx: metrics.collarRx * 1.15,
                    sideSign: sign,
                    innerBowsOutward: false
                )
                path.addPath(collarPath)
            }
        }

        let plateConfigs: [(Int, CGFloat, Double)] = [
            (0, off0, alpha0),
            (1, off1, alpha1),
            (2, off2, alpha2),
        ]
        for (idx, off, alpha) in plateConfigs where alpha > 0.01 {
            let (baseInner, baseOuter) = metrics.plateBounds(index: idx)
            for side in [DumbbellSide.left, DumbbellSide.right] {
                let sign = side.rawValue
                let shift = sign * off
                let platePath = makeCylinderSlicePath(
                    innerX: metrics.cx + sign * baseInner + shift,
                    outerX: metrics.cx + sign * baseOuter + shift,
                    cy: cy,
                    ry: ry,
                    innerRx: rx,
                    outerRx: rx,
                    sideSign: sign,
                    innerBowsOutward: false
                )
                path.addPath(platePath)
            }
        }

        if alpha2 > 0.01 {
            for side in [DumbbellSide.left, DumbbellSide.right] {
                let sign = side.rawValue
                let shift = sign * off2
                let capPath = makeCylinderSlicePath(
                    innerX: metrics.cx + sign * metrics.plate2OuterX + shift,
                    outerX: metrics.cx + sign * metrics.endCapBossX + shift,
                    cy: cy,
                    ry: metrics.endCapFlangeHalfH,
                    innerRx: rx,
                    outerRx: 3.6 * s,
                    sideSign: sign,
                    innerBowsOutward: true
                )
                path.addPath(capPath)
            }
        }

        return path
    }

    private func drawSpecularGlint(
        in context: inout GraphicsContext,
        metrics: DumbbellMetrics,
        palette: DumbbellRenderPalette,
        silhouette: Path
    ) {
        let s = metrics.s
        let cy = metrics.cy
        let halfH = metrics.plateHalfH + 14 * s
        let travelSpan = 276 * s
        let centerX = (metrics.cx - travelSpan * 0.5) + glintProgress * travelSpan
        let skewX = 42 * s
        let mainHalfW = 24 * s
        let secondaryOffset = -28 * s
        let secondaryHalfW = 7.5 * s

        context.drawLayer { glintCtx in
            glintCtx.clip(to: silhouette)

            // Primary metallic specular ribbon
            var mainRibbon = Path()
            mainRibbon.move(to: CGPoint(x: centerX - mainHalfW + skewX, y: cy - halfH))
            mainRibbon.addLine(to: CGPoint(x: centerX + mainHalfW + skewX, y: cy - halfH))
            mainRibbon.addLine(to: CGPoint(x: centerX + mainHalfW - skewX, y: cy + halfH))
            mainRibbon.addLine(to: CGPoint(x: centerX - mainHalfW - skewX, y: cy + halfH))
            mainRibbon.closeSubpath()

            let mainGrad = Gradient(stops: [
                .init(color: Color.white.opacity(0.0), location: 0.0),
                .init(color: palette.glintTint.opacity(isDark ? 0.14 : 0.10), location: 0.24),
                .init(color: Color.white.opacity(isDark ? 0.44 : 0.34), location: 0.50),
                .init(color: palette.glintTint.opacity(isDark ? 0.14 : 0.10), location: 0.76),
                .init(color: Color.white.opacity(0.0), location: 1.0),
            ])
            glintCtx.fill(
                mainRibbon,
                with: .linearGradient(
                    mainGrad,
                    startPoint: CGPoint(x: centerX - mainHalfW, y: cy),
                    endPoint: CGPoint(x: centerX + mainHalfW, y: cy)
                )
            )

            // Crisp companion catch-light trailing behind the primary glint
            let secX = centerX + secondaryOffset
            var secRibbon = Path()
            secRibbon.move(to: CGPoint(x: secX - secondaryHalfW + skewX, y: cy - halfH))
            secRibbon.addLine(to: CGPoint(x: secX + secondaryHalfW + skewX, y: cy - halfH))
            secRibbon.addLine(to: CGPoint(x: secX + secondaryHalfW - skewX, y: cy + halfH))
            secRibbon.addLine(to: CGPoint(x: secX - secondaryHalfW - skewX, y: cy + halfH))
            secRibbon.closeSubpath()

            let secGrad = Gradient(stops: [
                .init(color: Color.white.opacity(0.0), location: 0.0),
                .init(color: Color.white.opacity(isDark ? 0.22 : 0.16), location: 0.50),
                .init(color: Color.white.opacity(0.0), location: 1.0),
            ])
            glintCtx.fill(
                secRibbon,
                with: .linearGradient(
                    secGrad,
                    startPoint: CGPoint(x: secX - secondaryHalfW, y: cy),
                    endPoint: CGPoint(x: secX + secondaryHalfW, y: cy)
                )
            )
        }
    }

    // MARK: - Precision Elliptical Cylinder Path Helpers

    private func makeCylinderSlicePath(
        innerX: CGFloat,
        outerX: CGFloat,
        cy: CGFloat,
        ry: CGFloat,
        innerRx: CGFloat,
        outerRx: CGFloat,
        sideSign: CGFloat,
        innerBowsOutward: Bool
    ) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: innerX, y: cy - ry))
        path.addLine(to: CGPoint(x: outerX, y: cy - ry))
        addHalfEllipseArc(
            to: &path,
            centerX: outerX,
            centerY: cy,
            rx: outerRx,
            ry: ry,
            bowSign: sideSign,
            topToBottom: true
        )
        path.addLine(to: CGPoint(x: innerX, y: cy + ry))
        addHalfEllipseArc(
            to: &path,
            centerX: innerX,
            centerY: cy,
            rx: innerRx,
            ry: ry,
            bowSign: innerBowsOutward ? sideSign : -sideSign,
            topToBottom: false
        )
        path.closeSubpath()
        return path
    }

    /// True cubic-Bezier vertical half-ellipse arc using standard kappa = 0.55228475.
    private func addHalfEllipseArc(
        to path: inout Path,
        centerX: CGFloat,
        centerY: CGFloat,
        rx: CGFloat,
        ry: CGFloat,
        bowSign: CGFloat,
        topToBottom: Bool
    ) {
        let k: CGFloat = 0.55228475
        let signedRx = bowSign * rx
        let midX = centerX + signedRx

        if topToBottom {
            path.addCurve(
                to: CGPoint(x: midX, y: centerY),
                control1: CGPoint(x: centerX + signedRx * k, y: centerY - ry),
                control2: CGPoint(x: midX, y: centerY - ry * k)
            )
            path.addCurve(
                to: CGPoint(x: centerX, y: centerY + ry),
                control1: CGPoint(x: midX, y: centerY + ry * k),
                control2: CGPoint(x: centerX + signedRx * k, y: centerY + ry)
            )
        } else {
            path.addCurve(
                to: CGPoint(x: midX, y: centerY),
                control1: CGPoint(x: centerX + signedRx * k, y: centerY + ry),
                control2: CGPoint(x: midX, y: centerY + ry * k)
            )
            path.addCurve(
                to: CGPoint(x: centerX, y: centerY - ry),
                control1: CGPoint(x: midX, y: centerY - ry * k),
                control2: CGPoint(x: centerX + signedRx * k, y: centerY - ry)
            )
        }
    }
}

// MARK: - Private Geometry & Color Tokens

private enum DumbbellSide: CGFloat {
    case left = -1
    case right = 1
}

private struct DumbbellMetrics {
    let s: CGFloat
    let cx: CGFloat
    let cy: CGFloat
    let vernierY: CGFloat

    // Normalized proportions matching TrackHit's official icon silhouette
    let plateHalfH: CGFloat
    let plateRx: CGFloat

    let plate0InnerX: CGFloat
    let plate0OuterX: CGFloat
    let plate1OuterX: CGFloat
    let plate2OuterX: CGFloat

    let endCapFlangeX: CGFloat
    let endCapBossX: CGFloat
    let endCapFlangeHalfH: CGFloat
    let endCapBossHalfH: CGFloat

    let collarInnerX: CGFloat
    let collarOuterX: CGFloat
    let collarHalfH: CGFloat
    let collarRx: CGFloat

    let shaftHalfH: CGFloat
    let knurlHalfW: CGFloat

    let vernierInnerX: CGFloat
    let vernierOuterX: CGFloat

    let plateSlideDistance0: CGFloat
    let plateSlideDistance1: CGFloat
    let plateSlideDistance2: CGFloat

    init(size: CGSize, settleOffsetY: CGFloat) {
        // Reserve 50 design units on each side so sliding plates never clip against the Canvas bounds
        let designW: CGFloat = 344
        let designH: CGFloat = 190
        let scale = min(size.width / designW, size.height / designH)

        self.s = scale
        self.cx = size.width * 0.5
        // Shift dumbbell slightly above canvas vertical center so Vernier ticks sit harmoniously below
        let restCy = size.height * 0.5 - 6.0 * scale
        self.cy = restCy + settleOffsetY

        self.plateHalfH = 62.5 * scale
        self.plateRx = 6.2 * scale
        self.vernierY = restCy + 62.5 * scale + 1.2 * scale

        self.plate0InnerX = 45.5 * scale
        self.plate0OuterX = 65.5 * scale
        self.plate1OuterX = 85.5 * scale
        self.plate2OuterX = 104.5 * scale

        self.endCapFlangeX = 113.5 * scale
        self.endCapBossX = 117.5 * scale
        self.endCapFlangeHalfH = 27.5 * scale
        self.endCapBossHalfH = 23.0 * scale

        self.collarInnerX = 35.0 * scale
        self.collarOuterX = 46.2 * scale
        self.collarHalfH = 21.2 * scale
        self.collarRx = 3.2 * scale

        self.shaftHalfH = 9.7 * scale
        self.knurlHalfW = 26.5 * scale

        self.vernierInnerX = 44.5 * scale
        self.vernierOuterX = 105.0 * scale

        self.plateSlideDistance0 = 36.0 * scale
        self.plateSlideDistance1 = 34.0 * scale
        self.plateSlideDistance2 = 31.0 * scale
    }

    func plateBounds(index: Int) -> (inner: CGFloat, outer: CGFloat) {
        switch index {
        case 0:
            return (plate0InnerX, plate0OuterX)
        case 1:
            return (plate0OuterX, plate1OuterX)
        default:
            return (plate1OuterX, plate2OuterX)
        }
    }
}

private struct DumbbellRenderPalette {
    let plateTop: Color
    let plateMid: Color
    let plateLow: Color
    let plateBottomBounce: Color
    let plateCelSheen: Color
    let plateTopCrest: Color
    let plateDeepShadow: Color
    let plateRimHighlight: Color
    let plateSeamHighlight: Color
    let plateOutline: Color
    let seamDark: Color
    let darkModeOuterRim: Color
    let darkModeTopRim: Color

    let innerFaceTop: Color
    let innerFaceMid: Color
    let innerFaceBottom: Color
    let collarFaceShadow: Color

    let endCapTop: Color
    let endCapMid: Color
    let endCapBottom: Color
    let endCapSheen: Color

    let chromeOutline: Color

    let vernierBaseline: Color
    let vernierMajor: Color
    let vernierMinor: Color

    let studioTint: Color
    let glintTint: Color

    init(isDark: Bool, accentColor: Color) {
        if isDark {
            // Dark charcoal cel-shaded plates (NOT inverted white!) with silver-slate rim highlights
            self.plateTop = Color(red: 0.23, green: 0.25, blue: 0.29)
            self.plateMid = Color(red: 0.15, green: 0.17, blue: 0.20)
            self.plateLow = Color(red: 0.10, green: 0.12, blue: 0.15)
            self.plateBottomBounce = Color(red: 0.20, green: 0.23, blue: 0.27)
            self.plateCelSheen = Color(red: 0.42, green: 0.46, blue: 0.53).opacity(0.66)
            self.plateTopCrest = Color(red: 0.55, green: 0.60, blue: 0.68).opacity(0.24)
            self.plateDeepShadow = Color(red: 0.05, green: 0.06, blue: 0.08).opacity(0.58)
            self.plateRimHighlight = Color(red: 0.72, green: 0.77, blue: 0.85).opacity(0.76)
            self.plateSeamHighlight = Color(red: 0.74, green: 0.79, blue: 0.87).opacity(0.72)
            self.plateOutline = Color(red: 0.34, green: 0.38, blue: 0.45).opacity(0.65)
            self.seamDark = Color(red: 0.04, green: 0.05, blue: 0.07)
            self.darkModeOuterRim = Color(red: 0.78, green: 0.83, blue: 0.90).opacity(0.74)
            self.darkModeTopRim = Color(red: 0.80, green: 0.85, blue: 0.92).opacity(0.54)

            self.innerFaceTop = Color(red: 0.20, green: 0.22, blue: 0.26)
            self.innerFaceMid = Color(red: 0.13, green: 0.15, blue: 0.18)
            self.innerFaceBottom = Color(red: 0.08, green: 0.10, blue: 0.12)
            self.collarFaceShadow = Color.black.opacity(0.56)

            self.endCapTop = Color(red: 0.22, green: 0.24, blue: 0.28)
            self.endCapMid = Color(red: 0.13, green: 0.15, blue: 0.18)
            self.endCapBottom = Color(red: 0.08, green: 0.09, blue: 0.12)
            self.endCapSheen = Color(red: 0.48, green: 0.53, blue: 0.61).opacity(0.45)

            self.chromeOutline = Color(red: 0.08, green: 0.10, blue: 0.13)

            // Crisp light silver-slate Vernier scale ticks on obsidian
            self.vernierBaseline = Color(red: 0.74, green: 0.79, blue: 0.85).opacity(0.84)
            self.vernierMajor = Color(red: 0.84, green: 0.88, blue: 0.94).opacity(0.94)
            self.vernierMinor = Color(red: 0.66, green: 0.71, blue: 0.78).opacity(0.68)

            self.studioTint = accentColor
            self.glintTint = Color(red: 0.86, green: 0.91, blue: 0.98)
        } else {
            // Crisp deep charcoal cel-shaded plates on warm stone #F2EFE9 / #F4F2EC
            self.plateTop = Color(red: 0.22, green: 0.24, blue: 0.27)
            self.plateMid = Color(red: 0.14, green: 0.16, blue: 0.19)
            self.plateLow = Color(red: 0.09, green: 0.10, blue: 0.12)
            self.plateBottomBounce = Color(red: 0.17, green: 0.19, blue: 0.22)
            self.plateCelSheen = Color(red: 0.36, green: 0.39, blue: 0.44).opacity(0.72)
            self.plateTopCrest = Color(red: 0.48, green: 0.51, blue: 0.56).opacity(0.22)
            self.plateDeepShadow = Color(red: 0.05, green: 0.06, blue: 0.08).opacity(0.55)
            self.plateRimHighlight = Color(red: 0.52, green: 0.56, blue: 0.62).opacity(0.64)
            self.plateSeamHighlight = Color(red: 0.54, green: 0.58, blue: 0.64).opacity(0.58)
            self.plateOutline = Color(red: 0.05, green: 0.06, blue: 0.08)
            self.seamDark = Color(red: 0.04, green: 0.05, blue: 0.06)
            self.darkModeOuterRim = Color(red: 0.45, green: 0.49, blue: 0.55).opacity(0.36)
            self.darkModeTopRim = Color.clear

            self.innerFaceTop = Color(red: 0.19, green: 0.21, blue: 0.24)
            self.innerFaceMid = Color(red: 0.13, green: 0.14, blue: 0.17)
            self.innerFaceBottom = Color(red: 0.08, green: 0.09, blue: 0.11)
            self.collarFaceShadow = Color.black.opacity(0.52)

            self.endCapTop = Color(red: 0.18, green: 0.20, blue: 0.23)
            self.endCapMid = Color(red: 0.11, green: 0.13, blue: 0.15)
            self.endCapBottom = Color(red: 0.06, green: 0.07, blue: 0.09)
            self.endCapSheen = Color(red: 0.36, green: 0.39, blue: 0.44).opacity(0.46)

            self.chromeOutline = Color(red: 0.08, green: 0.09, blue: 0.11)

            // Razor-sharp dark charcoal Vernier scale ticks on warm stone
            self.vernierBaseline = Color(red: 0.10, green: 0.11, blue: 0.13).opacity(0.92)
            self.vernierMajor = Color(red: 0.08, green: 0.09, blue: 0.11)
            self.vernierMinor = Color(red: 0.14, green: 0.16, blue: 0.18).opacity(0.84)

            self.studioTint = accentColor
            self.glintTint = Color(red: 0.94, green: 0.96, blue: 1.0)
        }
    }
}
