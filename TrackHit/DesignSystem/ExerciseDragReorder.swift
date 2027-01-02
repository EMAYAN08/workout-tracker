import SFGiant
import SwiftUI
import TrackHitCore
import UIKit

// MARK: - Drag-to-Reorder State Engine

/// Tracks live 1:1 vertical drag reordering for exercise cards inside a `ScrollView`.
/// Uses a two-offset cancellation model so the lifted card stays glued to the user's finger
/// while neighboring cards glide smoothly into their new slots with zero height-mismatch oscillation.
struct ExerciseReorderState {
    var draggingId: String? = nil
    var settlingId: String? = nil
    var fingerDeltaY: CGFloat = 0
    var accumulatedSlotShift: CGFloat = 0
    var cardHeights: [String: CGFloat] = [:]

    var isDragging: Bool { draggingId != nil }

    func isDragging(_ id: String) -> Bool {
        draggingId == id
    }

    func isElevated(_ id: String) -> Bool {
        draggingId == id || settlingId == id
    }

    mutating func recordHeight(_ height: CGFloat, for id: String) {
        guard height > 0 else { return }
        if abs((cardHeights[id] ?? 0) - height) > 0.5 {
            cardHeights[id] = height
        }
    }

    @MainActor
    mutating func beginDrag(id: String) {
        draggingId = id
        settlingId = id
        fingerDeltaY = 0
        accumulatedSlotShift = 0
        HapticEngine.medium()
    }

    @MainActor
    mutating func updateDrag(
        totalDeltaY: CGFloat,
        orderedIds: [String],
        spacing: CGFloat,
        onMove: (_ from: Int, _ to: Int) -> Void
    ) {
        guard let activeId = draggingId else { return }
        // Live finger tracking stays un-animated for zero-lag 120Hz responsiveness
        fingerDeltaY = totalDeltaY

        var currentIds = orderedIds
        var steps = 0
        while steps < 8, let currentIdx = currentIds.firstIndex(of: activeId) {
            let effectiveOffset = fingerDeltaY - accumulatedSlotShift
            if effectiveOffset > 0, currentIdx < currentIds.count - 1 {
                let nextId = currentIds[currentIdx + 1]
                let nextStep = (cardHeights[nextId] ?? 80) + spacing
                // 55% crossing threshold provides a built-in 10% hysteresis band preventing oscillation
                if effectiveOffset > nextStep * 0.55 {
                    currentIds.swapAt(currentIdx, currentIdx + 1)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        onMove(currentIdx, currentIdx + 1)
                        accumulatedSlotShift += nextStep
                    }
                    HapticEngine.vernierTick(major: true)
                    steps += 1
                    continue
                }
            } else if effectiveOffset < 0, currentIdx > 0 {
                let prevId = currentIds[currentIdx - 1]
                let prevStep = (cardHeights[prevId] ?? 80) + spacing
                if effectiveOffset < -prevStep * 0.55 {
                    currentIds.swapAt(currentIdx, currentIdx - 1)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        onMove(currentIdx, currentIdx - 1)
                        accumulatedSlotShift -= prevStep
                    }
                    HapticEngine.vernierTick(major: true)
                    steps += 1
                    continue
                }
            }
            break
        }
    }

    @MainActor
    mutating func endDrag(onSettled: @escaping @MainActor (String) -> Void) {
        guard let finishedId = draggingId else { return }
        HapticEngine.light()
        withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
            fingerDeltaY = 0
            accumulatedSlotShift = 0
            draggingId = nil
        } completion: {
            onSettled(finishedId)
        }
    }

    mutating func clearSettlingIfMatches(_ id: String) {
        if draggingId == nil && settlingId == id {
            settlingId = nil
        }
    }
}

// MARK: - Lifted Card Visual & Offset Modifier

private struct DraggableExerciseCardModifier: ViewModifier {
    let isDragging: Bool
    let isElevated: Bool
    let fingerDeltaY: CGFloat
    let accumulatedSlotShift: CGFloat
    let cornerRadius: CGFloat
    let accentColor: Color
    let isDark: Bool
    let onHeightChange: (CGFloat) -> Void

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                onHeightChange(newHeight)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isDragging ? accentColor.opacity(isDark ? 0.88 : 0.78) : Color.clear,
                        lineWidth: isDragging ? 1.5 : 0
                    )
                    .allowsHitTesting(false)
            }
            .scaleEffect(isDragging ? 1.02 : 1.0)
            .shadow(
                color: isDragging ? Color.black.opacity(isDark ? 0.48 : 0.18) : Color.clear,
                radius: isDragging ? 18 : 0,
                x: 0,
                y: isDragging ? 10 : 0
            )
            // 1) Animated slot compensation cancels the card's own layout shift on swap
            .offset(y: isDragging ? -accumulatedSlotShift : 0)
            // 2) Live 1:1 finger offset tracks un-animated during drag, springs to 0 on drop
            .offset(y: isDragging ? fingerDeltaY : 0)
            .zIndex(isDragging ? 100 : (isElevated ? 90 : 0))
            .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isDragging)
    }
}

extension View {
    func trackHitDraggableExerciseCard(
        id: String,
        state: ExerciseReorderState,
        cornerRadius: CGFloat,
        accentColor: Color,
        isDark: Bool,
        onHeightChange: @escaping (CGFloat) -> Void
    ) -> some View {
        let dragging = state.isDragging(id)
        return modifier(
            DraggableExerciseCardModifier(
                isDragging: dragging,
                isElevated: state.isElevated(id),
                fingerDeltaY: dragging ? state.fingerDeltaY : 0,
                accumulatedSlotShift: dragging ? state.accumulatedSlotShift : 0,
                cornerRadius: cornerRadius,
                accentColor: accentColor,
                isDark: isDark,
                onHeightChange: onHeightChange
            )
        )
    }
}

// MARK: - Grab Handle (UIKit Pan Recognizer + Edge Auto-Scroll)

/// Tactile drag handle placed on exercise card headers.
/// Owns drags exclusively against the parent `UIScrollView` (excluding screen-edge back swipes)
/// and automatically scrolls the list when dragging near the top or bottom edge.
struct ExerciseDragHandle: View {
    let isDragging: Bool
    let isHighlighted: Bool
    let palette: ResolvedPalette
    let onDragBegan: () -> Void
    let onDragChanged: (CGFloat) -> Void
    let onDragEnded: () -> Void
    var onMoveUp: (() -> Void)? = nil
    var onMoveDown: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Image(systemName: "line.3.horizontal")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    isDragging
                        ? palette.accentColor
                        : (isHighlighted ? palette.textMutedColor : palette.textSubtleColor)
                )
                .scaleEffect(isDragging ? 1.12 : 1.0)
                .animation(.spring(response: 0.22, dampingFraction: 0.8), value: isDragging)

            ExerciseDragHandleOverlay(
                onDragBegan: onDragBegan,
                onDragChanged: onDragChanged,
                onDragEnded: onDragEnded
            )
        }
        .frame(width: 44, height: 44)
        .contentShape(.rect)
        .padding(.leading, -10)
        .padding(.trailing, -4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reorder exercise")
        .accessibilityHint("Drag up or down, or use actions to rearrange")
        .modifier(OptionalMoveActionsModifier(onMoveUp: onMoveUp, onMoveDown: onMoveDown))
    }
}

private struct OptionalMoveActionsModifier: ViewModifier {
    let onMoveUp: (() -> Void)?
    let onMoveDown: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .accessibilityActions {
                if let onMoveUp {
                    Button("Move up", action: onMoveUp)
                }
                if let onMoveDown {
                    Button("Move down", action: onMoveDown)
                }
            }
    }
}

private struct ExerciseDragHandleOverlay: UIViewRepresentable {
    let onDragBegan: () -> Void
    let onDragChanged: (CGFloat) -> Void
    let onDragEnded: () -> Void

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
        view.addGestureRecognizer(pan)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.cancelIfPanning()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: ExerciseDragHandleOverlay

        private var isPanning = false
        private weak var activeScrollView: UIScrollView?
        private var startWindowY: CGFloat = 0
        private var currentWindowY: CGFloat = 0
        private var startScrollOffsetY: CGFloat = 0
        private var displayLink: CADisplayLink?

        init(parent: ExerciseDragHandleOverlay) {
            self.parent = parent
        }

        private func findEnclosingScrollView(from view: UIView) -> UIScrollView? {
            var cursor = view.superview
            while let current = cursor {
                if let scrollView = current as? UIScrollView {
                    return scrollView
                }
                cursor = current.superview
            }
            return nil
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard gestureRecognizer is UIPanGestureRecognizer,
                  otherGestureRecognizer is UIPanGestureRecognizer,
                  !(otherGestureRecognizer is UIScreenEdgePanGestureRecognizer) else {
                return false
            }
            return true
        }

        @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let windowY = recognizer.location(in: nil).y

            switch recognizer.state {
            case .began:
                isPanning = true
                let scrollView = findEnclosingScrollView(from: view)
                activeScrollView = scrollView
                startWindowY = windowY
                currentWindowY = windowY
                startScrollOffsetY = scrollView?.contentOffset.y ?? 0
                startAutoScroll()
                parent.onDragBegan()

            case .changed:
                guard isPanning else { return }
                currentWindowY = windowY
                emitDragDelta()

            case .ended, .cancelled, .failed:
                guard isPanning else { return }
                isPanning = false
                stopAutoScroll()
                activeScrollView = nil
                parent.onDragEnded()

            default:
                break
            }
        }

        func cancelIfPanning() {
            stopAutoScroll()
            guard isPanning else { return }
            isPanning = false
            activeScrollView = nil
            parent.onDragEnded()
        }

        private func emitDragDelta() {
            let scrollDelta = (activeScrollView?.contentOffset.y ?? startScrollOffsetY) - startScrollOffsetY
            let totalDelta = (currentWindowY - startWindowY) + scrollDelta
            parent.onDragChanged(totalDelta)
        }

        private func startAutoScroll() {
            stopAutoScroll()
            let link = CADisplayLink(target: self, selector: #selector(handleAutoScrollTick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        func stopAutoScroll() {
            displayLink?.invalidate()
            displayLink = nil
        }

        @objc private func handleAutoScrollTick(_ link: CADisplayLink) {
            guard isPanning,
                  let scrollView = activeScrollView,
                  let window = scrollView.window else {
                return
            }

            let scrollFrameInWindow: CGRect = {
                if let superview = scrollView.superview {
                    return superview.convert(scrollView.frame, to: window)
                }
                return scrollView.convert(scrollView.bounds, to: window)
            }()

            let insets = scrollView.adjustedContentInset
            let visibleTop = scrollFrameInWindow.minY + insets.top
            let visibleBottom = scrollFrameInWindow.maxY - insets.bottom
            let edgeZone: CGFloat = 88

            let velocity: CGFloat
            if currentWindowY < visibleTop + edgeZone {
                let proximity = min(1, max(0, (visibleTop + edgeZone - currentWindowY) / edgeZone))
                velocity = -proximity * proximity * 420
            } else if currentWindowY > visibleBottom - edgeZone {
                let proximity = min(1, max(0, (currentWindowY - (visibleBottom - edgeZone)) / edgeZone))
                velocity = proximity * proximity * 420
            } else {
                velocity = 0
            }

            guard velocity != 0 else { return }

            let dt = min(0.05, max(0.004, link.targetTimestamp - link.timestamp))
            let minOffsetY = -insets.top
            let maxOffsetY = max(minOffsetY, scrollView.contentSize.height - scrollView.bounds.height + insets.bottom)
            let proposed = min(maxOffsetY, max(minOffsetY, scrollView.contentOffset.y + velocity * dt))

            if abs(proposed - scrollView.contentOffset.y) > 0.1 {
                scrollView.contentOffset.y = proposed
                emitDragDelta()
            }
        }
    }
}

// MARK: - Compact Expand All / Collapse All Pill

/// One-tap pill in exercise section headers that expands or collapses all exercise cards
/// to reveal or hide set and rep tables (direct drag-to-reorder stays available via card handles).
struct ExerciseExpandCollapsePill: View {
    let hasAnyExpanded: Bool
    let palette: ResolvedPalette
    let isDark: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                SFGiant(hasAnyExpanded ? SFName(.rectangle.compress.vertical) : SFName(.rectangle.expand.vertical))
                    .font(.system(size: 11, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                Text(hasAnyExpanded ? "Collapse All" : "Expand All")
                    .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
            }
            .foregroundStyle(palette.textMutedColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(palette.surface2Color, in: .capsule)
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(
                        palette.borderColor.opacity(isDark ? 0.65 : 0.85),
                        lineWidth: 0.6
                    )
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.96))
        .accessibilityLabel(hasAnyExpanded ? "Collapse all exercise cards" : "Expand all exercise cards")
        .accessibilityIdentifier("exercises.expandCollapseAll")
    }
}
