import SwiftUI
import TrackHitCore

struct RoutinesListView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int

    @State private var builderContext: RoutineBuilderContext?
    @State private var pendingStartAction: PendingStartAction?
    @State private var routineToDelete: Routine?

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
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        Color.clear.frame(height: 1).id("routines.top")

                        // Hero Start Empty Workout button
                        Button {
                            triggerStart(.empty)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 16, weight: .bold))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Start Empty Workout")
                                        .font(.system(size: 17, weight: .bold))
                                    Text("Log sets on the fly or record a rest day")
                                        .font(.system(size: 12, weight: .medium))
                                        .opacity(0.92)
                                }
                                Spacer()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 22))
                            }
                            .foregroundStyle(palette.accentFgColor)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 16)
                        }
                        .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                        .buttonBorderShape(.roundedRectangle(radius: 22))
                        .accessibilityIdentifier("routines.startEmpty")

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
                                routineCard(routine, colorHex: resolver.color(forKey: "id:\(routine.id)"), palette: palette, isDark: isDark)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 100)
                }
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("routines.top", anchor: .top)
                    }
                }
            }
        }
        .navigationTitle("Routines")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    HapticEngine.light()
                    builderContext = RoutineBuilderContext(routine: nil)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                }
                .accessibilityIdentifier("routines.addButton")
                .accessibilityLabel("Create routine")
            }
        }
        .sheet(item: $builderContext) { ctx in
            RoutineBuilderView(existingRoutine: ctx.routine)
                .environment(themeStore)
                .environment(workoutStore)
                .preferredColorScheme(themeStore.colorScheme)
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

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 11, height: 11)
                    .padding(.top, 6)
                    .shadow(color: dotColor.opacity(0.45), radius: 4)

                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.name)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)

                    if routine.exercises.isEmpty {
                        Text("Active Recovery · Rest Day")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    } else {
                        Text("\(routine.exercises.count) \(routine.exercises.count == 1 ? "exercise" : "exercises")")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(palette.textMutedColor)
                    }
                }

                Spacer(minLength: 8)

                Button {
                    triggerStart(.routine(routine))
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .frame(width: 34, height: 34)
                }
                .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                .buttonBorderShape(.circle)
                .accessibilityIdentifier("routines.play.\(routine.id)")
                .accessibilityLabel("Start \(routine.name)")
            }

            if !muscleGroups.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(muscleGroups), id: \.self) { group in
                        MuscleTagPill(group: group, isDark: isDark)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        Button {
                            HapticEngine.light()
                            builderContext = RoutineBuilderContext(routine: routine)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.textMutedColor)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("routines.edit.\(routine.id)")
                        .accessibilityLabel("Edit \(routine.name)")

                        Button {
                            HapticEngine.light()
                            routineToDelete = routine
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.dangerColor)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("routines.delete.\(routine.id)")
                        .accessibilityLabel("Delete \(routine.name)")
                    }
                    .padding(.vertical, -8)
                    .padding(.trailing, -8)
                }
            } else {
                HStack {
                    MuscleTagPill(group: "other", isDark: isDark)
                    Spacer()
                    HStack(spacing: 0) {
                        Button {
                            HapticEngine.light()
                            builderContext = RoutineBuilderContext(routine: routine)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.textMutedColor)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("routines.edit.\(routine.id)")
                        .accessibilityLabel("Edit \(routine.name)")

                        Button {
                            HapticEngine.light()
                            routineToDelete = routine
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(palette.dangerColor)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("routines.delete.\(routine.id)")
                        .accessibilityLabel("Delete \(routine.name)")
                    }
                    .padding(.vertical, -8)
                    .padding(.trailing, -8)
                }
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(palette.textSubtleColor)
            Text("No routines yet")
                .font(.system(size: 18, weight: .semibold))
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
