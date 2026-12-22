import SwiftUI
import TrackHitCore

struct CustomExercisesView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore
    let scrollToTopToken: Int

    @State private var searchQuery = ""
    @State private var selectedGroup = "all"
    @State private var expandedIds = Set<String>()
    @State private var editorContext: EditorContext?
    @State private var exerciseToDelete: ExerciseTemplate?

    private struct EditorContext: Identifiable {
        let id = UUID()
        let exercise: ExerciseTemplate?
    }

    private let filterGroups = ["all", "chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]

    private var filteredExercises: [ExerciseTemplate] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return workoutStore.shownExercises.filter { ex in
            let matchesGroup = selectedGroup == "all" || ex.muscleGroup.lowercased() == selectedGroup
            let matchesQuery = trimmed.isEmpty
                || ex.name.lowercased().contains(trimmed)
                || ex.muscleGroup.lowercased().contains(trimmed)
            return matchesGroup && matchesQuery
        }
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        Color.clear.frame(height: 1).id("exercises.top")

                        HStack(alignment: .center) {
                            Text("Exercises")
                                .font(TrackHitTypography.display(size: 32))
                                .kerning(-0.6)
                                .foregroundStyle(palette.textColor)
                            Spacer()
                            Button {
                                HapticEngine.light()
                                editorContext = EditorContext(exercise: nil)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(palette.textColor)
                                    .frame(width: 40, height: 40)
                                    .contentShape(Circle())
                            }
                            .trackHitGlass(in: Circle(), interactive: true)
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("exercises.addButton")
                            .accessibilityLabel("Add custom exercise")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 2)

                        // Search bar
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(palette.textSubtleColor)
                            TextField("Search custom exercises...", text: $searchQuery)
                                .foregroundStyle(palette.textColor)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("exercises.search")
                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(palette.textSubtleColor)
                                        .frame(width: 32, height: 32)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(Capsule(style: .continuous).fill(palette.surfaceColor))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(palette.borderColor.opacity(0.65), lineWidth: 0.6)
                        )
                        .padding(.horizontal, 16)

                        // Muscle group filter chips (edge-to-edge scroll)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(filterGroups, id: \.self) { group in
                                    let selected = selectedGroup == group
                                    Button {
                                        HapticEngine.selection()
                                        selectedGroup = group
                                    } label: {
                                        Text(group == "all" ? "All" : MuscleTagPalette.titleCase(group))
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                                            .padding(.horizontal, 14)
                                            .frame(minHeight: 34)
                                            .background(
                                                Capsule(style: .continuous)
                                                    .fill(selected ? palette.accentColor : palette.surfaceColor)
                                            )
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(palette.borderColor.opacity(selected ? 0 : 0.7), lineWidth: 0.6)
                                            )
                                            .frame(minHeight: 40)
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .contentMargins(.horizontal, 16, for: .scrollContent)
                        .scrollIndicators(.hidden)

                        if filteredExercises.isEmpty {
                            emptyState(palette: palette, isDark: isDark)
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                        } else {
                            ForEach(filteredExercises) { ex in
                                exerciseCard(ex, palette: palette, isDark: isDark)
                                    .padding(.horizontal, 16)
                            }
                        }
                    }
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
                        proxy.scrollTo("exercises.top", anchor: .top)
                    }
                }
            }
        }
        .navigationTitle("Exercises")
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $editorContext) { ctx in
            CustomExerciseEditorView(existing: ctx.exercise)
                .environment(themeStore)
                .environment(workoutStore)
                .preferredColorScheme(themeStore.colorScheme)
        }
        .confirmationDialog(
            "Delete Exercise?",
            isPresented: Binding(
                get: { exerciseToDelete != nil },
                set: { if !$0 { exerciseToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let ex = exerciseToDelete {
                Button("Delete \"\(ex.name)\"", role: .destructive) {
                    HapticEngine.warning()
                    workoutStore.deleteCustomExercise(id: ex.id)
                    exerciseToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                exerciseToDelete = nil
            }
        } message: {
            Text("This also removes the exercise from any routines that include it.")
        }
    }

    private func exerciseCard(_ exercise: ExerciseTemplate, palette: ResolvedPalette, isDark: Bool) -> some View {
        let isExpanded = expandedIds.contains(exercise.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(exercise.name)
                        .font(TrackHitTypography.cardTitle(size: 18))
                        .kerning(-0.2)
                        .foregroundStyle(palette.textColor)
                    HStack(spacing: 8) {
                        MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                        Text("\(exercise.defaultSets.count) default \(exercise.defaultSets.count == 1 ? "set" : "sets")")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    }
                }

                Spacer(minLength: 4)

                Menu {
                    Button {
                        HapticEngine.light()
                        editorContext = EditorContext(exercise: exercise)
                    } label: {
                        Label("Edit Exercise", systemImage: "pencil")
                    }
                    Divider()
                    Button(role: .destructive) {
                        HapticEngine.light()
                        exerciseToDelete = exercise
                    } label: {
                        Label("Delete Exercise", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 34, height: 30)
                        .background(Capsule().fill(palette.surface2Color.opacity(isDark ? 0.75 : 0.9)))
                        .frame(width: 42, height: 42)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Actions for \(exercise.name)")

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSubtleColor)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                HapticEngine.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    if isExpanded { expandedIds.remove(exercise.id) }
                    else { expandedIds.insert(exercise.id) }
                }
            }

            if isExpanded && !exercise.defaultSets.isEmpty {
                VStack(spacing: 6) {
                    HStack {
                        Text("SET").frame(width: 40, alignment: .leading)
                        Text("WEIGHT").frame(maxWidth: .infinity, alignment: .leading)
                        Text("REPS").frame(width: 60, alignment: .trailing)
                    }
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .kerning(0.6)
                    .foregroundStyle(palette.textSubtleColor)

                    Divider().overlay(palette.borderColor)

                    ForEach(Array(exercise.defaultSets.enumerated()), id: \.offset) { si, set in
                        let convertedW = Calculations.convertWeight(set.weight, from: exercise.unitSaved, to: workoutStore.unit)
                        let rStr = set.reps.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(set.reps))" : "\(set.reps)"
                        HStack {
                            Text("\(si + 1)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textMutedColor)
                                .frame(width: 40, alignment: .leading)
                            Text("\(Calculations.formatWeight(convertedW, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.accentColor)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(rStr)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textColor)
                                .frame(width: 60, alignment: .trailing)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.surface2Color))
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        .contextMenu {
            Button {
                editorContext = EditorContext(exercise: exercise)
            } label: {
                Label("Edit Exercise", systemImage: "pencil")
            }
            Button(role: .destructive) {
                exerciseToDelete = exercise
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("exercises.card.\(exercise.id)")
    }

    private func emptyState(palette: ResolvedPalette, isDark: Bool) -> some View {
        let hasFilter = !searchQuery.isEmpty || selectedGroup != "all"
        return VStack(spacing: 12) {
            Image(systemName: hasFilter ? "magnifyingglass" : "dumbbell")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(palette.textSubtleColor)
            Text(hasFilter ? "No matching exercises" : "No custom exercises")
                .font(TrackHitTypography.cardTitle(size: 20))
                .foregroundStyle(palette.textColor)
            Text(hasFilter ? "Try clearing your search or switching muscle group." : "Create custom movements with default weights and reps that sync into routines.")
                .font(.subheadline)
                .foregroundStyle(palette.textMutedColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            if !hasFilter {
                Button {
                    editorContext = EditorContext(exercise: nil)
                } label: {
                    Label("Add Custom Exercise", systemImage: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .trackHitGlassButton(prominent: false, tint: palette.accentColor)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }
}
