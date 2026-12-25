import SwiftUI
import TrackHitCore

enum DialField: String, Equatable {
    case weight
    case reps
}

/// Compact floating Liquid Glass tactile vernier dial replacing the legacy calculator numpad.
/// Combines a 120Hz native inertial horizontal ruler, 4 generous sweaty-hand gym-plate delta chips,
/// a 1-tap `Last` recall pill, an inline tap-to-type escape hatch, and synced CoreHaptics + cast-iron audio.
struct TactilePlateDialSheet: View {
    @Binding var isPresented: Bool
    @Binding var sets: [ActiveSet]
    @Binding var activeSetIndex: Int
    @Binding var activeField: DialField

    let exerciseName: String
    let unit: WeightUnit
    let palette: ResolvedPalette
    let isDark: Bool
    var isSoundEnabled: Bool = true
    var previousWeight: Double? = nil
    var previousReps: Double? = nil
    var showLogSetCTA: Bool = false
    var canDeleteSet: Bool = true

    var onToggleSound: (() -> Void)? = nil
    var onMutate: ((Int, DialField, String) -> Void)? = nil
    var onLogSet: ((Int) -> Void)? = nil
    var onAddSet: (() -> Void)? = nil
    var onRemoveSet: ((Int) -> Void)? = nil

    @State private var scrolledTick: Int? = nil
    @State private var suppressScrollCallback = true
    @State private var syncGeneration: Int = 0
    @State private var dragOffset: CGFloat = 0
    @State private var isEditingText = false
    @State private var manualText = ""
    @FocusState private var textFieldFocused: Bool
    @Namespace private var fieldNamespace

    private let tickSpacing: CGFloat = 14

    private var safeSetIndex: Int {
        guard !sets.isEmpty else { return 0 }
        return min(max(0, activeSetIndex), sets.count - 1)
    }

    private var currentSet: ActiveSet? {
        guard !sets.isEmpty else { return nil }
        return sets[safeSetIndex]
    }

    private var currentText: String {
        guard let set = currentSet else { return "" }
        return activeField == .weight ? set.weightText : set.repsText
    }

    private var currentNumericValue: Double {
        max(0, Double(currentText) ?? 0)
    }

    private var stepSize: Double {
        if activeField == .reps { return 1.0 }
        return unit == .kgs ? 1.25 : 2.5
    }

    private var maxTickIndex: Int {
        if activeField == .reps { return 100 }
        // 0...1000 lb by 2.5 (400 ticks), 0...450 kg by 1.25 (360 ticks)
        return unit == .kgs ? 360 : 400
    }

    private var majorIntervalTicks: Int {
        if activeField == .reps { return 5 }
        // Every 10 lb (4 ticks of 2.5) or 5 kg (4 ticks of 1.25)
        return 4
    }

    private var plateMilestoneTicks: Int? {
        guard activeField == .weight else { return nil }
        // 45 lb = 18 ticks of 2.5; 20 kg = 16 ticks of 1.25
        return unit == .kgs ? 16 : 18
    }

    private var deltaOptions: [(label: String, idSuffix: String, delta: Double, heavy: Bool)] {
        if activeField == .reps {
            return [
                ("-5", "-5", -5, true),
                ("-1", "-1", -1, false),
                ("+1", "+1", 1, false),
                ("+5", "+5", 5, true),
            ]
        }
        if unit == .kgs {
            return [
                ("-10", "-10", -10, true),
                ("-2.5", "-2.5", -2.5, false),
                ("+2.5", "+2.5", 2.5, false),
                ("+10", "+10", 10, true),
            ]
        }
        return [
            ("-25", "-25", -25, true),
            ("-5", "-5", -5, false),
            ("+5", "+5", 5, false),
            ("+25", "+25", 25, true),
        ]
    }

    private var recallValue: Double? {
        if activeField == .weight {
            guard let w = previousWeight, w > 0 else { return nil }
            return w
        } else {
            guard let r = previousReps, r > 0 else { return nil }
            return r
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Subtle progressive scrim so active workout cards stay grounded & readable above
            LinearGradient(
                colors: [
                    Color.black.opacity(isDark ? 0.14 : 0.05),
                    Color.black.opacity(isDark ? 0.42 : 0.18),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .onTapGesture {
                dismissDial()
            }

            VStack(spacing: 12) {
                // Drag Handle
                Capsule()
                    .fill(palette.borderStrongColor.opacity(0.85))
                    .frame(width: 38, height: 4)
                    .padding(.top, 8)

                // Compact Header: Exercise title + Mute + Done
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(exerciseName)
                            .font(TrackHitTypography.cardTitle(size: 16))
                            .foregroundStyle(palette.textColor)
                            .lineLimit(1)
                        Text("Set \(safeSetIndex + 1) of \(max(sets.count, 1))")
                            .font(TrackHitTypography.ui(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textMutedColor)
                    }

                    Spacer(minLength: 4)

                    if let onToggleSound = onToggleSound {
                        Button {
                            HapticEngine.selection()
                            onToggleSound()
                        } label: {
                            Image(systemName: isSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(isSoundEnabled ? palette.accentColor : palette.textSubtleColor)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(palette.surface2Color.opacity(0.9)))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dial.mute")
                        .accessibilityLabel(isSoundEnabled ? "Mute plate sounds" : "Enable plate sounds")
                    }

                    Button {
                        dismissDial()
                    } label: {
                        Text("Done")
                            .font(TrackHitTypography.ui(size: 13, weight: .bold))
                            .foregroundStyle(palette.textColor)
                            .padding(.horizontal, 14)
                            .frame(height: 34)
                            .background(Capsule(style: .continuous).fill(palette.surface2Color.opacity(0.95)))
                            .frame(minHeight: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dial.done")
                }

                // Compact Set Switcher Strip (if multiple sets)
                if sets.count > 1 || onAddSet != nil {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(sets.enumerated()), id: \.element.id) { idx, set in
                                let isSelected = idx == safeSetIndex
                                Button {
                                    HapticEngine.selection()
                                    commitManualTextIfNeeded()
                                    activeSetIndex = idx
                                } label: {
                                    HStack(spacing: 5) {
                                        Text(set.type == SetType.warmup.rawValue ? "W" : "S\(idx + 1)")
                                            .font(TrackHitTypography.ui(size: 10, weight: .bold))
                                            .foregroundStyle(isSelected ? palette.accentFgColor.opacity(0.82) : palette.textSubtleColor)
                                        let weightLabel = (set.weightText.isEmpty || set.weightValue <= 0) ? "BW" : set.weightText
                                        Text("\(weightLabel)×\(set.repsText.isEmpty ? "0" : set.repsText)")
                                            .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(isSelected ? palette.accentFgColor : palette.textColor)
                                    }
                                    .padding(.horizontal, 11)
                                    .frame(height: 30)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(isSelected ? palette.accentColor : palette.surface2Color.opacity(0.85))
                                    )
                                    .contentShape(Capsule())
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }

                            if let onAddSet = onAddSet {
                                Button {
                                    HapticEngine.light()
                                    onAddSet()
                                    activeSetIndex = max(0, sets.count - 1)
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(palette.accentColor)
                                        .frame(width: 30, height: 30)
                                        .background(Circle().fill(palette.accentSoftFillColor))
                                }
                                .buttonStyle(PressScaleButtonStyle())
                                .accessibilityIdentifier("dial.addSet")
                                .accessibilityLabel("Add set")
                            }

                            if onRemoveSet != nil && canDeleteSet && !sets.isEmpty {
                                Rectangle()
                                    .fill(palette.borderColor.opacity(0.65))
                                    .frame(width: 1, height: 18)
                                    .padding(.horizontal, 3)

                                Button {
                                    HapticEngine.warning()
                                    onRemoveSet?(safeSetIndex)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(palette.dangerColor)
                                        .frame(width: 30, height: 30)
                                        .background(Circle().fill(palette.dangerColor.opacity(0.14)))
                                }
                                .buttonStyle(PressScaleButtonStyle())
                                .accessibilityIdentifier("dial.deleteSet")
                                .accessibilityLabel("Delete set")
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                // Field Switcher + Hero VioletSans Readout + Optional Last Recall Pill
                HStack(alignment: .center, spacing: 10) {
                    // WEIGHT | REPS Segmented Control
                    HStack(spacing: 3) {
                        fieldPill(.weight, label: unit.rawValue.uppercased(), id: "dial.field.weight")
                        fieldPill(.reps, label: "REPS", id: "dial.field.reps")
                    }
                    .padding(3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.08))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.85), lineWidth: isDark ? 0.6 : 0.8)
                    )

                    Spacer(minLength: 4)

                    // Optional 1-tap Last recall badge
                    if let recall = recallValue, !isEditingText {
                        let recallText = activeField == .weight
                            ? Calculations.formatWeight(recall, unit: unit)
                            : (recall.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(recall))" : "\(recall)")
                        Button {
                            applyNumericValue(recall, playClinkHeavy: false)
                        } label: {
                            HStack(spacing: 4) {
                                Text("LAST")
                                    .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                    .kerning(0.5)
                                    .foregroundStyle(palette.textSubtleColor)
                                Text(recallText)
                                    .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.accentColor)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(Capsule(style: .continuous).fill(palette.accentSoftFillColor))
                            .frame(minHeight: 40)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("dial.lastRecall")
                        .accessibilityLabel("Set to last \(recallText)")
                    }
                }

                // Tappable Hero Readout (or Inline Numeric Keyboard Escape Hatch)
                heroReadoutArea

                // 4 Generous Sweaty-Hand Gym-Plate Delta Chips (44pt+ tall)
                HStack(spacing: 8) {
                    ForEach(deltaOptions, id: \.idSuffix) { opt in
                        Button {
                            commitManualTextIfNeeded()
                            let nextVal = clampValue(currentNumericValue + opt.delta)
                            applyNumericValue(nextVal, playClinkHeavy: opt.heavy)
                        } label: {
                            Text(opt.label)
                                .font(TrackHitTypography.ui(size: 15, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(opt.delta > 0 ? palette.accentColor : palette.textColor)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(
                                            opt.delta > 0
                                                ? palette.accentColor.opacity(isDark ? 0.16 : 0.15)
                                                : (isDark ? Color.white.opacity(0.08) : palette.surface2Color)
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(
                                            opt.delta > 0
                                                ? palette.accentColor.opacity(isDark ? 0.32 : 0.48)
                                                : palette.borderColor.opacity(isDark ? 0.55 : 0.85),
                                            lineWidth: isDark ? 0.75 : 0.9
                                        )
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(PressScaleButtonStyle(scale: 0.94))
                        .accessibilityIdentifier("dial.delta.\(opt.idSuffix)")
                    }
                }

                // 120Hz Native Inertial Precision Vernier Ruler
                vernierRuler
                    .frame(height: 76)

                // Primary Thumb-Zone CTA
                primaryCTAButton
                    .padding(.bottom, 6)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .background(
                ZStack {
                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28,
                        style: .continuous
                    )
                    .fill(.ultraThinMaterial)

                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28,
                        style: .continuous
                    )
                    .fill(palette.surfaceColor.opacity(isDark ? 0.94 : 0.98))
                }
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28,
                        style: .continuous
                    )
                    .stroke(
                        LinearGradient(
                            colors: [
                                isDark ? Color.white.opacity(0.22) : palette.borderStrongColor.opacity(0.65),
                                palette.borderColor.opacity(isDark ? 0.25 : 0.45),
                                Color.clear,
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: isDark ? 0.75 : 0.9
                    )
                )
                .shadow(color: Color.black.opacity(isDark ? 0.56 : 0.22), radius: 28, x: 0, y: -6)
                .ignoresSafeArea(.container, edges: .bottom)
            )
            .offset(y: max(0, dragOffset))
            .gesture(
                DragGesture(minimumDistance: 16)
                    .onChanged { value in
                        // Only capture downward swipe gestures so horizontal ruler drags never conflict
                        if value.translation.height > abs(value.translation.width) && value.translation.height > 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if dragOffset > 80 || value.predictedEndTranslation.height > 180 {
                            dismissDial()
                        } else {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                dragOffset = 0
                            }
                        }
                    }
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dial.sheet")
        .onAppear {
            PlateAudioEngine.shared.warmUpIfNeeded()
            syncRulerToCurrentValue(animated: false)
        }
        .onChange(of: activeField) { _, _ in
            commitManualTextIfNeeded()
            syncRulerToCurrentValue(animated: false)
        }
        .onChange(of: activeSetIndex) { _, _ in
            commitManualTextIfNeeded()
            syncRulerToCurrentValue(animated: false)
        }
        .onChange(of: currentSet?.id) { _, _ in
            isEditingText = false
            textFieldFocused = false
            syncRulerToCurrentValue(animated: false)
        }
    }

    // MARK: - Hero Readout & Tap-to-Type Escape Hatch

    @ViewBuilder
    private var heroReadoutArea: some View {
        if isEditingText {
            HStack(spacing: 10) {
                TextField(
                    activeField == .weight ? "0" : "0",
                    text: $manualText
                )
                .font(TrackHitTypography.dialValue(size: 36))
                .foregroundStyle(palette.accentColor)
                .multilineTextAlignment(.center)
                .keyboardType(activeField == .weight ? .decimalPad : .numberPad)
                .focused($textFieldFocused)
                .onSubmit {
                    commitManualTextIfNeeded()
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.surface2Color)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(palette.accentColor, lineWidth: 1.2)
                )

                Button {
                    commitManualTextIfNeeded()
                } label: {
                    Text("Set")
                        .font(TrackHitTypography.ui(size: 14, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(Capsule(style: .continuous).fill(palette.accentColor))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .frame(height: 54)
        } else {
            Button {
                HapticEngine.selection()
                manualText = currentText
                isEditingText = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    textFieldFocused = true
                }
            } label: {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    let displayStr = currentText.isEmpty ? "0" : currentText
                    Text(displayStr)
                        .font(TrackHitTypography.dialValue(size: 44))
                        .kerning(-1.0)
                        .foregroundStyle(palette.textColor)
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.16), value: displayStr)

                    Text(activeField == .weight ? unit.rawValue : "reps")
                        .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)

                    if activeField == .weight && currentNumericValue == 0 {
                        Text("BODYWEIGHT")
                            .font(TrackHitTypography.ui(size: 9, weight: .bold))
                            .kerning(0.7)
                            .foregroundStyle(palette.accentColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.accentSoftFillColor))
                            .offset(y: -4)
                    }

                    Image(systemName: "keyboard")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSubtleColor.opacity(0.75))
                        .padding(.leading, 4)
                        .offset(y: -4)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("dial.value")
            .accessibilityLabel("Current \(activeField == .weight ? "weight" : "reps") \(currentText.isEmpty ? "0" : currentText). Tap to type.")
        }
    }

    // MARK: - 120Hz Native Inertial Vernier Ruler

    private var vernierRuler: some View {
        GeometryReader { geo in
            let sideInset = max(0, (geo.size.width - tickSpacing) / 2.0)

            ZStack {
                // Recessed metallic track well
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isDark ? Color.black.opacity(0.32) : palette.surface2Color.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.borderColor.opacity(isDark ? 0.45 : 0.85), lineWidth: isDark ? 0.6 : 0.9)
                    )

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .bottom, spacing: 0) {
                        ForEach(0...maxTickIndex, id: \.self) { tick in
                            tickColumn(for: tick)
                                .frame(width: tickSpacing, height: 64, alignment: .bottom)
                                .id(tick)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, sideInset, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $scrolledTick, anchor: .center)
                .scrollIndicators(.hidden)
                .id("\(activeField.rawValue)-\(unit.rawValue)")
                .accessibilityIdentifier("dial.ruler")
                .onChange(of: scrolledTick) { oldTick, newTick in
                    guard !suppressScrollCallback,
                          let tick = newTick,
                          tick != oldTick else { return }
                    let val = Double(tick) * stepSize
                    let milestone = isPlateMilestone(tick)
                    let isMajor = (tick % majorIntervalTicks == 0) || milestone
                    writeFormattedValue(val)
                    if activeField == .reps {
                        HapticEngine.repTick(major: isMajor)
                        PlateAudioEngine.shared.playRepTick(major: isMajor)
                    } else {
                        HapticEngine.vernierTick(major: isMajor)
                        PlateAudioEngine.shared.playWeightTick(major: isMajor, isPlateMilestone: milestone)
                    }
                }
                // Progressive left/right fade mask so scale melts seamlessly into the glass edges
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.14),
                            .init(color: .black, location: 0.86),
                            .init(color: .clear, location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                // Center Laser Precision Indicator Needle
                VStack(spacing: 0) {
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 7))
                        .foregroundStyle(palette.accentColor)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(palette.accentColor)
                        .frame(width: 2.5, height: 44)
                        .shadow(color: palette.accentColor.opacity(0.55), radius: 5, x: 0, y: 0)
                }
                .allowsHitTesting(false)
                .offset(y: -4)
            }
        }
    }

    private func isPlateMilestone(_ tick: Int) -> Bool {
        guard tick > 0, let milestone = plateMilestoneTicks else { return false }
        return tick % milestone == 0
    }

    private func tickColumn(for tick: Int) -> some View {
        let isMilestone = isPlateMilestone(tick)
        let isMajor = tick % majorIntervalTicks == 0
        let tickHeight: CGFloat = isMilestone ? 30 : (isMajor ? 22 : 13)
        let tickWidth: CGFloat = isMilestone ? 2.5 : (isMajor ? 2.0 : 1.25)
        let tickColor: Color = isMilestone
            ? palette.accentColor
            : (isMajor ? palette.textMutedColor : palette.textSubtleColor.opacity(isDark ? 0.55 : 0.72))
        let centerTick = scrolledTick ?? tickIndex(for: currentNumericValue)
        let nearCenter = abs(tick - centerTick) <= 1

        return VStack(spacing: 4) {
            if isMajor || isMilestone {
                let val = Double(tick) * stepSize
                Text(val.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(val))" : String(format: "%.1f", val))
                    .font(TrackHitTypography.ui(size: 9, weight: isMilestone ? .bold : .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isMilestone ? palette.accentColor : palette.textSubtleColor)
                    .fixedSize()
                    .opacity(nearCenter ? 0 : 1)
                    .animation(.easeOut(duration: 0.12), value: nearCenter)
            } else {
                Color.clear.frame(height: 11)
            }

            Capsule(style: .continuous)
                .fill(tickColor)
                .frame(width: tickWidth, height: tickHeight)
        }
        .padding(.bottom, 8)
    }

    // MARK: - Field Switcher & Primary CTA

    private func fieldPill(_ field: DialField, label: String, id: String) -> some View {
        let selected = activeField == field
        return Button {
            guard activeField != field else { return }
            HapticEngine.selection()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.84)) {
                activeField = field
            }
        } label: {
            Text(label)
                .font(TrackHitTypography.ui(size: 12, weight: .bold))
                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                .padding(.horizontal, 16)
                .frame(height: 32)
                .background {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(palette.accentColor)
                            .matchedGeometryEffect(id: "dialFieldPill", in: fieldNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private var primaryCTAButton: some View {
        let isWeightStep = activeField == .weight
        let canLogDirectly = showLogSetCTA && !isWeightStep && (currentSet?.hasReps ?? false)
        let title: String = {
            if isWeightStep { return "Next: Reps" }
            if showLogSetCTA { return currentSet?.isCompleted == true ? "Update Set" : "Log Set" }
            return safeSetIndex + 1 < sets.count ? "Next Set" : "Done"
        }()
        let iconName: String = {
            if isWeightStep { return "arrow.right" }
            if showLogSetCTA { return "checkmark" }
            return safeSetIndex + 1 < sets.count ? "arrow.right" : "checkmark"
        }()

        return Button {
            commitManualTextIfNeeded()
            if isWeightStep {
                HapticEngine.selection()
                withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                    activeField = .reps
                }
            } else if showLogSetCTA {
                if let onLogSet = onLogSet, currentSet?.isCompleted != true {
                    onLogSet(safeSetIndex)
                } else {
                    HapticEngine.light()
                }
                dismissDial()
            } else if safeSetIndex + 1 < sets.count {
                HapticEngine.selection()
                activeSetIndex = safeSetIndex + 1
                activeField = .weight
            } else {
                dismissDial()
            }
        } label: {
            HStack(spacing: 8) {
                Text(title)
                    .font(TrackHitTypography.ui(size: 16, weight: .bold))
                Image(systemName: iconName)
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(canLogDirectly ? Color.white : palette.accentFgColor)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(canLogDirectly ? Color(red: 0.13, green: 0.72, blue: 0.42) : palette.accentColor)
            )
            .shadow(
                color: (canLogDirectly ? Color(red: 0.13, green: 0.72, blue: 0.42) : palette.accentColor).opacity(isDark ? 0.34 : 0.22),
                radius: 12,
                x: 0,
                y: 4
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.97))
        .accessibilityIdentifier("dial.primaryAction")
    }

    // MARK: - Helpers

    private func clampValue(_ value: Double) -> Double {
        let maxVal = Double(maxTickIndex) * stepSize
        return min(maxVal, max(0, value))
    }

    private func tickIndex(for value: Double) -> Int {
        let raw = Int((value / stepSize).rounded())
        return min(maxTickIndex, max(0, raw))
    }

    private func syncRulerToCurrentValue(animated: Bool) {
        let targetTick = tickIndex(for: currentNumericValue)
        syncGeneration &+= 1
        let expectedGeneration = syncGeneration
        suppressScrollCallback = true
        if animated {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                scrolledTick = targetTick
            }
        } else {
            scrolledTick = targetTick
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
            if syncGeneration == expectedGeneration {
                suppressScrollCallback = false
            }
        }
    }

    private func applyNumericValue(_ value: Double, playClinkHeavy: Bool) {
        let clamped = clampValue(value)
        writeFormattedValue(clamped)
        if activeField == .reps {
            HapticEngine.repClink(heavy: playClinkHeavy)
            PlateAudioEngine.shared.playRepDelta(heavy: playClinkHeavy)
        } else {
            HapticEngine.plateClink(heavy: playClinkHeavy)
            PlateAudioEngine.shared.playWeightDelta(heavy: playClinkHeavy)
        }
        syncRulerToCurrentValue(animated: true)
    }

    private func commitManualTextIfNeeded() {
        guard isEditingText else { return }
        textFieldFocused = false
        isEditingText = false
        let trimmed = manualText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            writeValue("")
            syncRulerToCurrentValue(animated: true)
            return
        }
        if let parsed = Double(trimmed) {
            let clamped = clampValue(parsed)
            writeFormattedValue(clamped)
            HapticEngine.light()
            syncRulerToCurrentValue(animated: true)
        }
    }

    private func writeFormattedValue(_ value: Double) {
        let text: String
        if activeField == .reps {
            text = String(Int(value.rounded()))
        } else if value.truncatingRemainder(dividingBy: 1) == 0 {
            text = String(Int(value))
        } else {
            text = Calculations.formatWeight(value, unit: unit)
        }
        writeValue(text)
    }

    private func writeValue(_ value: String) {
        guard !sets.isEmpty else { return }
        if let onMutate = onMutate {
            onMutate(safeSetIndex, activeField, value)
        } else {
            if activeField == .weight {
                sets[safeSetIndex].weightText = value
            } else {
                sets[safeSetIndex].repsText = value
            }
        }
    }

    private func dismissDial() {
        commitManualTextIfNeeded()
        HapticEngine.light()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
            dragOffset = 0
            isPresented = false
        }
    }
}
