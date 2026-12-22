import SwiftUI
import TrackHitCore

struct RoutinesListView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int

    @State private var builderContext: RoutineBuilderContext?
    @State private var pendingStartAction: PendingStartAction?
    @State private var routineToDelete: Routine?
    @State private var showRestDayConfirm = false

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

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let routines = workoutStore.shownRoutines
        let resolver = RoutineColorResolver(routines: routines)

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        Color.clear.frame(height: 1).id("routines.top")

                        HStack(alignment: .center) {
                            Text("Routines")
                                .font(TrackHitTypography.display(size: 32))
                                .kerning(-0.6)
                                .foregroundStyle(palette.textColor)
                            Spacer()
                            Button {
                                HapticEngine.light()
                                builderContext = RoutineBuilderContext(routine: nil)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(palette.textColor)
                                    .frame(width: 40, height: 40)
                                    .contentShape(Circle())
                            }
                            .trackHitGlass(in: Circle(), interactive: true)
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("routines.addButton")
                            .accessibilityLabel("Create routine")
                        }
                        .padding(.top, 2)

                        // Hero Start Empty Workout + Dedicated Rest Day Action
                        VStack(spacing: 10) {
                            Button {
                                triggerStart(.empty)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "bolt.fill")
                                        .font(.system(size: 16, weight: .bold))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Start Empty Workout")
                                            .font(TrackHitTypography.cardTitle(size: 18))
                                        Text("Log sets on the fly with zero setup")
                                            .font(.system(size: 12, weight: .medium))
                                            .opacity(0.9)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.right.circle.fill")
                                        .font(.system(size: 22))
                                }
                                .foregroundStyle(palette.accentFgColor)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 15)
                            }
                            .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                            .buttonBorderShape(.roundedRectangle(radius: 22))
                            .accessibilityIdentifier("routines.startEmpty")

                            Button {
                                HapticEngine.light()
                                showRestDayConfirm = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "moon.zzz.fill")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(palette.accentColor)
                                    Text("Log Rest Day")
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(palette.textColor)
                                    Spacer()
                                    Text("Active recovery")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(palette.textSubtleColor)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(palette.textSubtleColor)
                                }
                                .padding(.horizontal, 16)
                                .frame(height: 44)
                                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 16)
                                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(PressScaleButtonStyle(scale: 0.98))
                            .accessibilityIdentifier("routines.logRestDay")
                        }

                        // Section header
                        HStack {
                            Text("MY ROUTINES")
                                .font(TrackHitTypography.label())
                                .kerning(1.1)
                                .foregroundStyle(palette.textSubtleColor)
                            Spacer()
                            if !routines.isEmpty {
                                Text("\(routines.count)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.textMutedColor)
                            }
                        }
                        .padding(.top, 4)

                        if routines.isEmpty {
                            emptyState(palette: palette, isDark: isDark)
                        } else {
                            ForEach(routines) { routine in
                                routineCard(
                                    routine,
                                    colorHex: resolver.color(forKey: "id:\(routine.id)"),
                                    palette: palette,
                                    isDark: isDark
                                )
                                .scrollTransition(.interactive, axis: .vertical) { content, phase in
                                    content
                                        .scaleEffect(phase.isIdentity ? 1.0 : 0.985)
                                        .opacity(phase.isIdentity ? 1.0 : 0.92)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 120)
                }
                .scrollIndicators(.hidden)
                .overlay(alignment: .top) {
                    ScrollEdgeFadeOverlay(edge: .top, color: palette.backgroundColor, height: 14)
                        .ignoresSafeArea(edges: .top)
                }
                .overlay(alignment: .bottom) {
                    ScrollEdgeFadeOverlay(edge: .bottom, color: palette.backgroundColor, height: 44)
                        .ignoresSafeArea(edges: .bottom)
                }
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("routines.top", anchor: .top)
                    }
                }
            }
        }
        .navigationTitle("Routines")
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $builderContext) { ctx in
            RoutineBuilderView(existingRoutine: ctx.routine)
                .environment(themeStore)
                .environment(workoutStore)
                .preferredColorScheme(themeStore.colorScheme)
        }
        .confirmationDialog(
            "Log Rest Day?",
            isPresented: $showRestDayConfirm,
            titleVisibility: .visible
        ) {
            Button("Log Active Recovery") {
                workoutStore.logRestDay()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Records today as an active recovery day on your consistency map so your streak stays honest.")
        }
        .confirmationDialog(
            "Replace Active Workout?",
            isPresented: Binding(
                get: { pendingStartAction != nil },
                set: { if !$0 { pendingStartAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let action = pendingStartAction {
                Button("Start New Workout", role: .destructive) {
                    executeStart(action)
                    pendingStartAction = nil
                }
                Button("Resume Current", role: .cancel) {
                    workoutStore.workoutDocked = false
                    pendingStartAction = nil
                }
            }
        } message: {
            Text("You already have a workout in progress. Starting a new one will discard it.")
        }
        .confirmationDialog(
            "Delete Routine?",
            isPresented: Binding(
                get: { routineToDelete != nil },
                set: { if !$0 { routineToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let routine = routineToDelete {
                Button("Delete \"\(routine.name)\"", role: .destructive) {
                    HapticEngine.warning()
                    workoutStore.deleteRoutine(id: routine.id)
                    routineToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                routineToDelete = nil
            }
        }
    }

    private func routineCard(_ routine: Routine, colorHex: String, palette: ResolvedPalette, isDark: Bool) -> some View {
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
        let dotColor = Color(hex: colorHex)

        let totalSets = routine.exercises.reduce(0) { $0 + max(1, $1.defaultSets.count) }
        let estMins = max(15, Int((Double(totalSets) * 2.5).rounded()))
        let lastDone = Calculations.lastDoneDate(forRoutine: routine, history: workoutStore.shownHistory)
        let lastLabel = lastDone.map { Calculations.relativeDaysLabel(since: $0) }

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 10, height: 10)
                    .padding(.top, 7)
                    .shadow(color: dotColor.opacity(0.45), radius: 4)

                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.name)
                        .font(TrackHitTypography.cardTitle(size: 20))
                        .kerning(-0.2)
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)

                    if routine.exercises.isEmpty {
                        Text("Active Recovery · Rest Day")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    } else {
                        let exPart = "\(routine.exercises.count) \(routine.exercises.count == 1 ? "exercise" : "exercises")"
                        let metaLine: String = {
                            if let last = lastLabel {
                                return "\(exPart) · ~\(estMins)m · \(last)"
                            }
                            return "\(exPart) · ~\(estMins)m"
                        }()
                        Text(metaLine)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(palette.textMutedColor)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                Button {
                    triggerStart(.routine(routine))
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .frame(width: 38, height: 38)
                        .shadow(color: palette.accentColor.opacity(isDark ? 0.45 : 0.25), radius: 8, x: 0, y: 3)
                }
                .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                .buttonBorderShape(.circle)
                .accessibilityIdentifier("routines.play.\(routine.id)")
                .accessibilityLabel("Start \(routine.name)")
            }

            // Bottom row: Muscle pills + clean overflow menu (zero exposed red trash cans)
            HStack(spacing: 6) {
                if !muscleGroups.isEmpty {
                    ForEach(Array(muscleGroups), id: \.self) { group in
                        MuscleTagPill(group: group, isDark: isDark)
                    }
                } else {
                    MuscleTagPill(group: "other", isDark: isDark)
                }

                Spacer(minLength: 0)

                Menu {
                    Button {
                        triggerStart(.routine(routine))
                    } label: {
                        Label("Start Workout", systemImage: "play.fill")
                    }
                    Button {
                        HapticEngine.light()
                        builderContext = RoutineBuilderContext(routine: routine)
                    } label: {
                        Label("Edit Routine", systemImage: "pencil")
                    }
                    Button {
                        HapticEngine.light()
                        workoutStore.createRoutine(name: "\(routine.name) Copy", exercises: routine.exercises)
                    } label: {
                        Label("Duplicate", systemImage: "plus.square.on.square")
                    }
                    Divider()
                    Button(role: .destructive) {
                        HapticEngine.light()
                        routineToDelete = routine
                    } label: {
                        Label("Delete Routine", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 36, height: 32)
                        .background(Capsule().fill(palette.surface2Color.opacity(isDark ? 0.75 : 0.9)))
                        .frame(width: 44, height: 40)
                        .contentShape(Rectangle())
                }
                .padding(.vertical, -6)
                .padding(.trailing, -6)
                .accessibilityIdentifier("routines.menu.\(routine.id)")
                .accessibilityLabel("More actions for \(routine.name)")
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture {
            HapticEngine.light()
            builderContext = RoutineBuilderContext(routine: routine)
        }
        .contextMenu {
            Button {
                triggerStart(.routine(routine))
            } label: {
                Label("Start Workout", systemImage: "play.fill")
            }
            Button {
                builderContext = RoutineBuilderContext(routine: routine)
            } label: {
                Label("Edit Routine", systemImage: "pencil")
            }
            Button {
                workoutStore.createRoutine(name: "\(routine.name) Copy", exercises: routine.exercises)
            } label: {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            Button(role: .destructive) {
                routineToDelete = routine
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("routines.card.\(routine.id)")
    }

    private func emptyState(palette: ResolvedPalette, isDark: Bool) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "list.bullet.clipboard")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(palette.textSubtleColor)
            Text("No routines yet")
                .font(TrackHitTypography.cardTitle(size: 20))
                .foregroundStyle(palette.textColor)
            Text("Build your Push, Pull, Legs split or tap Start Empty Workout above.")
                .font(.subheadline)
                .foregroundStyle(palette.textMutedColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
            Button {
                HapticEngine.light()
                builderContext = RoutineBuilderContext(routine: nil)
            } label: {
                Label("Create Routine", systemImage: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            .trackHitGlassButton(prominent: false, tint: palette.accentColor)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private func triggerStart(_ action: PendingStartAction) {
        if workoutStore.activeWorkout != nil {
            pendingStartAction = action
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
