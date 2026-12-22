import SwiftUI
import TrackHitCore

enum NumpadField: String, Equatable {
    case weight
    case reps
}

struct CustomNumpadOverlay: View {
    @Binding var isPresented: Bool
    @Binding var sets: [ActiveSet]
    @Binding var activeSetIndex: Int
    @Binding var activeField: NumpadField

    let exerciseName: String
    let unit: WeightUnit
    let palette: ResolvedPalette
    let isDark: Bool
    var onMutate: ((Int, NumpadField, String) -> Void)? = nil
    var onAddSet: (() -> Void)? = nil
    var onRemoveSet: ((Int) -> Void)? = nil

    @State private var dragOffset: CGFloat = 0
    @State private var replaceOnNextDigit = true

    private var safeSetIndex: Int {
        guard !sets.isEmpty else { return 0 }
        return min(max(0, activeSetIndex), sets.count - 1)
    }

    private var currentText: String {
        guard !sets.isEmpty else { return "" }
        let s = sets[safeSetIndex]
        return activeField == .weight ? s.weightText : s.repsText
    }

    private var stepAmount: Double {
        activeField == .weight ? 2.5 : 1.0
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Dimmed frosted backdrop
            Color.black.opacity(isDark ? 0.58 : 0.34)
                .background(.ultraThinMaterial.opacity(0.65))
                .ignoresSafeArea()
                .onTapGesture {
                    dismissOverlay()
                }

            VStack(spacing: 12) {
                // Live Sets Preview Card
                previewCard
                    .padding(.horizontal, 14)

                // Numpad Surface
                VStack(spacing: 10) {
                    // Drag handle
                    Capsule()
                        .fill(palette.borderStrongColor)
                        .frame(width: 40, height: 5)
                        .padding(.top, 8)

                    // Field tab switcher + Add/Remove Set
                    HStack(spacing: 8) {
                        fieldTab(.weight, title: unit.rawValue.uppercased(), id: "numpad.tab.weight")
                        fieldTab(.reps, title: "REPS", id: "numpad.tab.reps")
                        Spacer(minLength: 4)
                        Button {
                            guard sets.count > 1 else { return }
                            HapticEngine.light()
                            onRemoveSet?(safeSetIndex)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(sets.count > 1 ? palette.dangerColor : palette.textSubtleColor.opacity(0.4))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .disabled(sets.count <= 1)
                        .accessibilityIdentifier("numpad.removeSet")

                        Button {
                            HapticEngine.light()
                            onAddSet?()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(palette.accentColor)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("numpad.addSet")
                    }
                    .padding(.horizontal, 4)

                    // 4-column numeric keypad
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            digitKey("7")
                            digitKey("8")
                            digitKey("9")
                            actionKey(
                                label: activeField == .weight ? "+2.5" : "+1",
                                id: "numpad.key.+",
                                tint: isDark ? Color.white.opacity(0.14) : palette.surface3Color,
                                fg: palette.accentColor
                            ) {
                                stepValue(delta: stepAmount)
                            }
                        }
                        HStack(spacing: 8) {
                            digitKey("4")
                            digitKey("5")
                            digitKey("6")
                            actionKey(
                                label: activeField == .weight ? "-2.5" : "-1",
                                id: "numpad.key.-",
                                tint: isDark ? Color.white.opacity(0.14) : palette.surface3Color,
                                fg: palette.accentColor
                            ) {
                                stepValue(delta: -stepAmount)
                            }
                        }
                        HStack(spacing: 8) {
                            digitKey("1")
                            digitKey("2")
                            digitKey("3")
                            symbolKey(
                                systemName: "delete.left.fill",
                                id: "numpad.key.delete",
                                tint: isDark ? Color.white.opacity(0.14) : palette.surface3Color,
                                fg: palette.textColor
                            ) {
                                backspace()
                            }
                        }
                        HStack(spacing: 8) {
                            decimalKey()
                            digitKey("0")
                            symbolKey(
                                systemName: "chevron.down",
                                id: "numpad.key.dismiss",
                                tint: isDark ? Color.white.opacity(0.14) : palette.surface3Color,
                                fg: palette.textMutedColor
                            ) {
                                dismissOverlay()
                            }
                            symbolKey(
                                systemName: "arrow.right",
                                id: "numpad.key.next",
                                tint: palette.accentColor,
                                fg: palette.accentFgColor
                            ) {
                                advanceNext()
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .trackHitGlass(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: Color.black.opacity(isDark ? 0.5 : 0.16), radius: 22, x: 0, y: -4)
                .padding(.horizontal, 6)
            }
            .offset(y: max(0, dragOffset))
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        if value.translation.height > 0 {
                            dragOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > 90 || value.predictedEndTranslation.height > 180 {
                            dismissOverlay()
                        } else {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                dragOffset = 0
                            }
                        }
                    }
            )
        }
        .accessibilityIdentifier("numpad.overlay")
        .onChange(of: activeSetIndex) { _, _ in
            replaceOnNextDigit = true
        }
        .onChange(of: activeField) { _, _ in
            replaceOnNextDigit = true
        }
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(exerciseName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    Text("Set \(safeSetIndex + 1) of \(max(sets.count, 1)) · \(activeField == .weight ? unit.rawValue.uppercased() : "REPS")")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.textMutedColor)
                }
                Spacer()
                Text(currentText.isEmpty ? "0" : currentText)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.accentColor)
                    .contentTransition(.numericText())
            }

            // Scrollable quick set selector strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(sets.enumerated()), id: \.element.id) { idx, set in
                        let isSelected = idx == safeSetIndex
                        Button {
                            HapticEngine.selection()
                            activeSetIndex = idx
                            replaceOnNextDigit = true
                        } label: {
                            HStack(spacing: 6) {
                                Text("S\(idx + 1)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(isSelected ? palette.accentFgColor.opacity(0.8) : palette.textSubtleColor)
                                Text("\(set.weightText.isEmpty ? "0" : set.weightText) × \(set.repsText.isEmpty ? "0" : set.repsText)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(isSelected ? palette.accentFgColor : palette.textColor)
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? palette.accentColor : palette.surface2Color)
                            )
                            .frame(minHeight: 40)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
        }
        .padding(14)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private func fieldTab(_ field: NumpadField, title: String, id: String) -> some View {
        let selected = activeField == field
        return Button {
            HapticEngine.selection()
            activeField = field
            replaceOnNextDigit = true
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                .padding(.horizontal, 16)
                .frame(minHeight: 36)
                .background(
                    Capsule(style: .continuous)
                        .fill(selected ? palette.accentColor : palette.surface2Color)
                )
                .frame(minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier(id)
    }

    private func digitKey(_ digit: String) -> some View {
        Button {
            HapticEngine.selection()
            appendDigit(digit)
        } label: {
            Text(digit)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.textColor)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.09) : palette.surface2Color)
                )
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.94))
        .accessibilityIdentifier("numpad.key.\(digit)")
    }

    private func decimalKey() -> some View {
        let disabled = activeField == .reps
        return Button {
            guard !disabled else { return }
            HapticEngine.selection()
            appendDecimal()
        } label: {
            Text(".")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(disabled ? palette.textSubtleColor.opacity(0.35) : palette.textColor)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill((isDark ? Color.white.opacity(0.09) : palette.surface2Color).opacity(disabled ? 0.45 : 1.0))
                )
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.94))
        .disabled(disabled)
        .accessibilityIdentifier("numpad.key..")
    }

    private func actionKey(label: String, id: String, tint: Color, fg: Color, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.light()
            action()
        } label: {
            Text(label)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(fg)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint))
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.94))
        .accessibilityIdentifier(id)
    }

    private func symbolKey(systemName: String, id: String, tint: Color, fg: Color, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.light()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(fg)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint))
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.94))
        .accessibilityIdentifier(id)
    }

    private func appendDigit(_ digit: String) {
        let base = replaceOnNextDigit ? "" : currentText
        replaceOnNextDigit = false
        if base == "0" {
            writeValue(digit)
            return
        }
        let next = base + digit
        guard next.count <= 7 else { return }
        writeValue(next)
    }

    private func appendDecimal() {
        let base = replaceOnNextDigit ? "" : currentText
        replaceOnNextDigit = false
        if base.contains(".") { return }
        let next = base.isEmpty ? "0." : base + "."
        guard next.count <= 7 else { return }
        writeValue(next)
    }

    private func backspace() {
        replaceOnNextDigit = false
        guard !currentText.isEmpty else { return }
        var next = currentText
        next.removeLast()
        writeValue(next)
    }

    private func stepValue(delta: Double) {
        replaceOnNextDigit = false
        let current = Double(currentText) ?? 0
        let updated = max(0, current + delta)
        let text: String
        if activeField == .reps {
            text = String(Int(updated.rounded()))
        } else if updated.truncatingRemainder(dividingBy: 1) == 0 {
            text = String(Int(updated))
        } else {
            text = Calculations.formatWeight(updated, unit: unit)
        }
        writeValue(text)
    }

    private func advanceNext() {
        if activeField == .weight {
            activeField = .reps
            replaceOnNextDigit = true
        } else if safeSetIndex + 1 < sets.count {
            activeSetIndex = safeSetIndex + 1
            activeField = .weight
            replaceOnNextDigit = true
        } else {
            dismissOverlay()
        }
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

    private func dismissOverlay() {
        HapticEngine.light()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
            dragOffset = 0
            isPresented = false
        }
    }
}
