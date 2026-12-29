import SwiftUI
import TrackHitCore
import UIKit

struct RoutinesListView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int

    @State private var builderContext: RoutineBuilderContext?
    @State private var pendingStartAction: PendingStartAction?
    @State private var showReplaceAlert = false
    @State private var routineToDelete: Routine?
    @State private var showDeleteAlert = false
    @State private var showRestDayConfirm = false
    @State private var cachedMetaById: [String: RoutineCardMeta] = [:]
    @Namespace private var routineZoomNamespace

    private enum PendingStartAction: Identifiable {
        case empty
        case routine(Routine)

        var id: String {
            switch self {
            case .empty: return "empty"
            case .routine(let r): return r.id
            }
        }
    }

    private struct RoutineBuilderContext: Identifiable {
        let id = UUID()
        let routine: Routine?
    }

    private struct MetaCacheKey: Equatable {
        let historyRevision: Int
        let routines: [Routine]
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let routines = workoutStore.shownRoutines
        let cacheKey = MetaCacheKey(historyRevision: workoutStore.historyRevision, routines: routines)

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        Color.clear.frame(height: 1).id("routines.top")

                        // Hero Start Empty Workout + Dedicated Rest Day Action
                        VStack(spacing: 10) {
                            StartEmptyWorkoutHeroCard(
                                palette: palette,
                                isDark: isDark
                            ) {
                                triggerStart(.empty)
                            }
                            .accessibilityIdentifier("routines.startEmpty")

                            Button {
                                HapticEngine.light()
                                showRestDayConfirm = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "moon.zzz.fill")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(palette.accentColor)
                                        .accessibilityHidden(true)
                                    Text("Log Rest Day")
                                        .font(TrackHitTypography.ui(size: 13.5, weight: .semibold))
                                        .foregroundStyle(palette.textColor)
                                    Spacer()
                                    Text("Active recovery")
                                        .font(TrackHitTypography.ui(size: 11.5, weight: .medium))
                                        .foregroundStyle(palette.textSubtleColor)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(palette.textSubtleColor)
                                        .accessibilityHidden(true)
                                }
                                .padding(.horizontal, 16)
                                .frame(height: 44)
                                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16)
                                .contentShape(.rect(cornerRadius: 16))
                            }
                            .buttonStyle(PressScaleButtonStyle(scale: 0.98))
                            .accessibilityIdentifier("routines.logRestDay")
                        }

                        if routines.isEmpty {
                            emptyState(palette: palette, isDark: isDark)
                        } else {
                            ForEach(routines) { routine in
                                let meta = cachedMetaById[routine.id] ?? RoutineCardMeta.build(
                                    for: routine,
                                    colorHex: RoutineColors.palette[0],
                                    history: workoutStore.shownHistory
                                )
                                RoutineCardView(
                                    routine: routine,
                                    meta: meta,
                                    palette: palette,
                                    isDark: isDark,
                                    onStart: { triggerStart(.routine(routine)) },
                                    onEdit: {
                                        HapticEngine.light()
                                        builderContext = RoutineBuilderContext(routine: routine)
                                    },
                                    onDuplicate: {
                                        HapticEngine.light()
                                        workoutStore.createRoutine(name: "\(routine.name) Copy", exercises: routine.exercises)
                                    },
                                    onDelete: {
                                        HapticEngine.light()
                                        routineToDelete = routine
                                        showDeleteAlert = true
                                    }
                                )
                                .matchedTransitionSource(id: routine.id, in: routineZoomNamespace)
                                .scrollTransition(.interactive, axis: .vertical) { content, phase in
                                    content
                                        .scaleEffect(phase.isIdentity ? 1.0 : 0.985)
                                        .opacity(phase.isIdentity ? 1.0 : 0.92)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 64)
                    .padding(.bottom, 120)
                }
                .scrollIndicators(.hidden)
                .trackHitHideHardTopEdge()
                .trackHitSoftBottomEdge()
                .trackHitReportScrollOffset()
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("routines.top", anchor: .top)
                    }
                }
            }

            SoftBottomBlur(tint: palette.backgroundColor)
        }
        .task(id: cacheKey) {
            rebuildCardMetadata(routines: cacheKey.routines)
        }
        .trackHitPinnedHeading("Routines", palette: palette) {
            Button {
                HapticEngine.light()
                builderContext = RoutineBuilderContext(routine: nil)
            } label: {
                Image(systemName: "plus")
                    .font(.body.weight(.bold))
                    .foregroundStyle(palette.textColor)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .trackHitGlass(in: Circle(), interactive: true)
            .matchedTransitionSource(id: "routine.create", in: routineZoomNamespace)
            .buttonStyle(.plain)
            .accessibilityIdentifier("routines.addButton")
            .accessibilityLabel("Create routine")
        }
        .sheet(item: $builderContext) { ctx in
            RoutineBuilderView(existingRoutine: ctx.routine)
                .environment(themeStore)
                .environment(workoutStore)
                .preferredColorScheme(themeStore.colorScheme)
                .navigationTransition(.zoom(sourceID: ctx.routine?.id ?? "routine.create", in: routineZoomNamespace))
        }
        .alert(
            "Log Rest Day?",
            isPresented: $showRestDayConfirm
        ) {
            Button("Log Active Recovery") {
                workoutStore.logRestDay()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Records today as an active recovery day on your consistency map so your streak stays honest.")
        }
        .alert(
            "Replace Active Workout?",
            isPresented: $showReplaceAlert,
            presenting: pendingStartAction
        ) { action in
            Button("Start New Workout", role: .destructive) {
                executeStart(action)
                pendingStartAction = nil
            }
            Button("Resume Current", role: .cancel) {
                workoutStore.workoutDocked = false
                pendingStartAction = nil
            }
        } message: { _ in
            Text("You already have a workout in progress. Starting a new one will discard it.")
        }
        .alert(
            "Delete Routine?",
            isPresented: $showDeleteAlert,
            presenting: routineToDelete
        ) { routine in
            Button("Delete \"\(routine.name)\"", role: .destructive) {
                HapticEngine.warning()
                workoutStore.deleteRoutine(id: routine.id)
                routineToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                routineToDelete = nil
            }
        }
    }

    private func rebuildCardMetadata(routines: [Routine]) {
        let resolver = RoutineColorResolver(routines: routines)
        let history = workoutStore.shownHistory
        var map: [String: RoutineCardMeta] = [:]
        map.reserveCapacity(routines.count)
        for routine in routines {
            map[routine.id] = RoutineCardMeta.build(
                for: routine,
                colorHex: resolver.color(forKey: "id:\(routine.id)"),
                history: history
            )
        }
        cachedMetaById = map
    }

    private func emptyState(palette: ResolvedPalette, isDark: Bool) -> some View {
        ContentUnavailableView {
            Label("No routines yet", systemImage: "list.bullet.clipboard")
                .font(TrackHitTypography.cardTitle(size: 20))
                .foregroundStyle(palette.textColor)
        } description: {
            Text("Build your Push, Pull, Legs split or tap Start Empty Workout above.")
                .font(TrackHitTypography.ui(size: 15))
                .foregroundStyle(palette.textMutedColor)
        } actions: {
            Button {
                HapticEngine.light()
                builderContext = RoutineBuilderContext(routine: nil)
            } label: {
                Label("Create Routine", systemImage: "plus")
                    .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            .trackHitGlassButton(prominent: false, tint: palette.accentColor)
        }
        .padding(.vertical, 16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private func triggerStart(_ action: PendingStartAction) {
        if workoutStore.activeWorkout != nil {
            pendingStartAction = action
            showReplaceAlert = true
        } else {
            executeStart(action)
        }
    }

    private func executeStart(_ action: PendingStartAction) {
        HapticEngine.medium()
        switch action {
        case .empty:
            workoutStore.startEmptyWorkout()
        case .routine(let routine):
            workoutStore.startWorkoutFromRoutine(routine)
        }
    }
}

private struct RoutineCardMeta: Equatable {
    let colorHex: String
    let muscleGroups: [String]
    let estMins: Int
    let lastLabel: String?

    static func build(for routine: Routine, colorHex: String, history: [WorkoutSession]) -> RoutineCardMeta {
        let counts = Dictionary(grouping: routine.exercises, by: { $0.muscleGroup.lowercased() }).mapValues(\.count)
        let orderIndex: (String) -> Int = { g in
            routine.exercises.firstIndex(where: { $0.muscleGroup.lowercased() == g }) ?? Int.max
        }
        let muscleGroups = counts.keys.sorted { a, b in
            let ca = counts[a] ?? 0
            let cb = counts[b] ?? 0
            if ca != cb { return ca > cb }
            return orderIndex(a) < orderIndex(b)
        }.prefix(3)
        let totalSets = routine.exercises.reduce(0) { $0 + max(1, $1.defaultSets.count) }
        let estMins = max(15, Int((Double(totalSets) * 2.5).rounded()))
        let lastDone = Calculations.lastDoneDate(forRoutine: routine, history: history)
        let lastLabel = lastDone.map { Calculations.relativeDaysLabel(since: $0) }
        return RoutineCardMeta(
            colorHex: colorHex,
            muscleGroups: Array(muscleGroups),
            estMins: estMins,
            lastLabel: lastLabel
        )
    }
}

private struct RoutineCardView: View {
    let routine: Routine
    let meta: RoutineCardMeta
    let palette: ResolvedPalette
    let isDark: Bool
    let onStart: () -> Void
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let dotColor = Color(hex: meta.colorHex)

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Button(action: onEdit) {
                    HStack(alignment: .top, spacing: 12) {
                        Circle()
                            .fill(dotColor)
                            .frame(width: 10, height: 10)
                            .padding(.top, 7)
                            .shadow(color: dotColor.opacity(0.45), radius: 4)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(routine.name)
                                .font(TrackHitTypography.cardTitle(size: 20))
                                .kerning(-0.2)
                                .foregroundStyle(palette.textColor)
                                .lineLimit(1)

                            if routine.exercises.isEmpty {
                                Text("Active Recovery · Rest Day")
                                    .font(TrackHitTypography.ui(size: 12.5, weight: .medium))
                                    .foregroundStyle(palette.textMutedColor)
                            } else {
                                HStack(spacing: 0) {
                                    Text("^[\(routine.exercises.count) exercise](inflect: true)")
                                    if let last = meta.lastLabel {
                                        Text(" · ~\(meta.estMins)m · \(last)")
                                    } else {
                                        Text(" · ~\(meta.estMins)m")
                                    }
                                }
                                .font(TrackHitTypography.ui(size: 12.5, weight: .medium))
                                .foregroundStyle(palette.textMutedColor)
                                .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 6)
                    }
                    .frame(minHeight: 44, alignment: .topLeading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edits routine")

                Button(action: onStart) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .frame(width: 38, height: 38)
                        .shadow(color: palette.accentColor.opacity(isDark ? 0.45 : 0.25), radius: 8, x: 0, y: 3)
                }
                .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                .buttonBorderShape(.circle)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("routines.play.\(routine.id)")
                .accessibilityLabel("Start \(routine.name)")
            }

            // Bottom row: Muscle pills + clean overflow menu
            HStack(spacing: 6) {
                Button(action: onEdit) {
                    HStack(spacing: 6) {
                        if !meta.muscleGroups.isEmpty {
                            ForEach(meta.muscleGroups, id: \.self) { group in
                                MuscleTagPill(group: group, isDark: isDark)
                            }
                        } else {
                            MuscleTagPill(group: "other", isDark: isDark)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 32)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)

                Menu {
                    Button(action: onStart) {
                        Label("Start Workout", systemImage: "play.fill")
                    }
                    Button(action: onEdit) {
                        Label("Edit Routine", systemImage: "pencil")
                    }
                    Button(action: onDuplicate) {
                        Label("Duplicate", systemImage: "plus.square.on.square")
                    }
                    Divider()
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete Routine", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 36, height: 32)
                        .background(palette.surface2Color.opacity(isDark ? 0.75 : 0.9), in: .capsule)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .padding(.vertical, -8)
                .padding(.trailing, -6)
                .accessibilityIdentifier("routines.menu.\(routine.id)")
                .accessibilityLabel("More actions for \(routine.name)")
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
        .contextMenu {
            Button(action: onStart) {
                Label("Start Workout", systemImage: "play.fill")
            }
            Button(action: onEdit) {
                Label("Edit Routine", systemImage: "pencil")
            }
            Button(action: onDuplicate) {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("routines.card.\(routine.id)")
    }
}

// MARK: - Subtle Textured Gradient Hero Card

private struct StartEmptyWorkoutHeroCard: View {
    @Environment(\.trackHitHighContrast) private var highContrast

    let palette: ResolvedPalette
    let isDark: Bool
    let action: () -> Void

    private var gradientStops: (top: Color, mid: Color, bottom: Color) {
        let hsv = ThemeTokens.hexToHsv(palette.accent)
        let isChromatic = hsv.s >= 0.09

        if isDark {
            let sat = isChromatic ? min(0.90, max(hsv.s, hsv.s * 1.12)) : hsv.s * 0.5
            let topHex = ThemeTokens.hsvToHex(
                h: hsv.h,
                s: isChromatic ? min(0.92, sat * 1.04) : sat,
                v: isChromatic ? 0.43 : 0.27
            )
            let midHex = ThemeTokens.hsvToHex(
                h: hsv.h,
                s: isChromatic ? min(0.88, sat * 0.96) : sat,
                v: isChromatic ? 0.26 : 0.19
            )
            let bottomHex = ThemeTokens.hsvToHex(
                h: hsv.h,
                s: isChromatic ? min(0.80, sat * 0.86) : sat,
                v: isChromatic ? 0.13 : 0.11
            )
            return (Color(hex: topHex), Color(hex: midHex), Color(hex: bottomHex))
        } else {
            // Light Mode: airy satin theme-tinted wash melting into clean luminous pearl
            let baseSat = isChromatic ? max(0.32, min(0.92, hsv.s)) : 0.03
            let hcBoost = highContrast ? 1.22 : 1.0
            let topHex = ThemeTokens.hsvToHex(
                h: hsv.h,
                s: isChromatic ? min(0.30, baseSat * 0.28 * hcBoost) : 0.03,
                v: isChromatic ? (highContrast ? 0.91 : 0.94) : 0.91
            )
            let midHex = ThemeTokens.hsvToHex(
                h: hsv.h,
                s: isChromatic ? min(0.18, baseSat * 0.15 * hcBoost) : 0.015,
                v: isChromatic ? (highContrast ? 0.955 : 0.975) : 0.955
            )
            let bottomHex = ThemeTokens.hsvToHex(
                h: hsv.h,
                s: isChromatic ? min(0.08, baseSat * 0.06 * hcBoost) : 0.0,
                v: 0.995
            )
            return (Color(hex: topHex), Color(hex: midHex), Color(hex: bottomHex))
        }
    }

    var body: some View {
        let stops = gradientStops
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

        Button(action: action) {
            HStack(spacing: 13) {
                ZStack {
                    Circle()
                        .fill(isDark ? Color.white.opacity(0.12) : palette.accentColor.opacity(highContrast ? 0.18 : 0.13))
                    Circle()
                        .strokeBorder(
                            isDark ? Color.white.opacity(0.20) : palette.accentColor.opacity(highContrast ? 0.42 : 0.26),
                            lineWidth: 0.75
                        )
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(isDark ? Color.white : palette.accentColor)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Start Empty Workout")
                        .font(TrackHitTypography.cardTitle(size: 18))
                        .foregroundStyle(isDark ? Color.white : palette.textColor)
                    Text("Log sets on the fly with zero setup")
                        .font(TrackHitTypography.ui(size: 12.5, weight: .medium))
                        .foregroundStyle(
                            isDark
                                ? Color.white.opacity(highContrast ? 0.86 : 0.74)
                                : palette.textMutedColor
                        )
                }

                Spacer(minLength: 6)

                ZStack {
                    Circle()
                        .fill(isDark ? Color.white.opacity(0.14) : palette.accentColor)
                    Circle()
                        .strokeBorder(
                            isDark ? Color.white.opacity(0.22) : Color.white.opacity(0.28),
                            lineWidth: 0.7
                        )
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isDark ? Color.white : palette.accentFgColor)
                }
                .frame(width: 32, height: 32)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background {
                ZStack {
                    // Theme-tinted vertical satin gradient (deep jewel in Dark Mode, airy tinted pearl in Light Mode)
                    LinearGradient(
                        stops: [
                            .init(color: stops.top, location: 0.0),
                            .init(color: stops.mid, location: 0.48),
                            .init(color: stops.bottom, location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // Soft top-leading atmospheric glow tinted with the chosen theme accent
                    RadialGradient(
                        colors: [
                            palette.accentColor.opacity(isDark ? 0.24 : (highContrast ? 0.22 : 0.16)),
                            Color.clear,
                        ],
                        center: UnitPoint(x: 0.18, y: 0.0),
                        startRadius: 4,
                        endRadius: 240
                    )

                    // Subtle diagonal satin sheen for depth
                    LinearGradient(
                        colors: isDark
                            ? [
                                Color.white.opacity(0.08),
                                Color.clear,
                                Color.black.opacity(0.16),
                            ]
                            : [
                                Color.white.opacity(0.55),
                                Color.clear,
                                palette.accentColor.opacity(0.06),
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    // Ultra-fine matte micro-grain texture
                    if let grain = SubtleGrainTexture.tile {
                        Image(uiImage: grain)
                            .resizable(resizingMode: .tile)
                            .opacity(isDark ? 0.055 : 0.036)
                            .blendMode(isDark ? .overlay : .softLight)
                    }
                }
                .clipShape(shape)
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            palette.accentColor.opacity(highContrast ? 0.72 : (isDark ? 0.56 : 0.42)),
                            palette.accentColor.opacity(highContrast ? 0.34 : (isDark ? 0.20 : 0.18)),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: highContrast ? 1.25 : 0.9
                )
            }
            .shadow(
                color: isDark
                    ? Color.black.opacity(0.36)
                    : palette.accentColor.opacity(0.12),
                radius: isDark ? 12 : 10,
                x: 0,
                y: isDark ? 6 : 4
            )
            .contentShape(shape)
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.98))
    }
}

private enum SubtleGrainTexture {
    static let tile: UIImage? = {
        let size = 128
        var bytes = [UInt8](repeating: 128, count: size * size)
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        for i in 0..<bytes.count {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            bytes[i] = UInt8((state >> 56) & 0xFF)
        }
        let colorSpace = CGColorSpaceCreateDeviceGray()
        return bytes.withUnsafeMutableBytes { rawBuffer -> UIImage? in
            guard let baseAddress = rawBuffer.baseAddress,
                  let ctx = CGContext(
                      data: baseAddress,
                      width: size,
                      height: size,
                      bitsPerComponent: 8,
                      bytesPerRow: size,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ),
                  let cgImage = ctx.makeImage() else {
                return nil
            }
            return UIImage(cgImage: cgImage, scale: 2.0, orientation: .up)
        }
    }()
}

