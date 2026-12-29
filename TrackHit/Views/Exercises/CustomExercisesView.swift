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
    @State private var showDeleteAlert = false

    private struct EditorContext: Identifiable {
        let id = UUID()
        let exercise: ExerciseTemplate?
    }

    private let filterGroups = ["all", "chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]

    private var filteredExercises: [ExerciseTemplate] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return workoutStore.shownExercises.filter { ex in
            let matchesGroup = selectedGroup == "all" || ex.muscleGroup.lowercased() == selectedGroup
            let matchesQuery = trimmed.isEmpty
                || ex.name.localizedStandardContains(trimmed)
                || ex.muscleGroup.localizedStandardContains(trimmed)
            return matchesGroup && matchesQuery
        }
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let filtered = filteredExercises

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        Color.clear.frame(height: 1).id("exercises.top")

                        // Search bar
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(palette.textSubtleColor)
                                .accessibilityHidden(true)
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
                                        .frame(width: 44, height: 44)
                                        .contentShape(.circle)
                                }
                                .buttonStyle(.plain)
                                .padding(.trailing, -10)
                                .accessibilityLabel("Clear search")
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(palette.surfaceColor, in: .capsule)
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(palette.borderColor.opacity(0.65), lineWidth: 0.6)
                        }
                        .padding(.horizontal, 16)

                        // Muscle group filter chips (edge-to-edge scroll)
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(filterGroups, id: \.self) { group in
                                    let selected = selectedGroup == group
                                    Button {
                                        HapticEngine.selection()
                                        selectedGroup = group
                                    } label: {
                                        Text(group == "all" ? "All" : MuscleTagPalette.titleCase(group))
                                            .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                                            .foregroundStyle(selected ? palette.accentFgColor : palette.textMutedColor)
                                            .padding(.horizontal, 14)
                                            .frame(minHeight: 34)
                                            .background(
                                                selected ? palette.accentColor : palette.surfaceColor,
                                                in: .capsule
                                            )
                                            .overlay {
                                                Capsule(style: .continuous)
                                                    .strokeBorder(palette.borderColor.opacity(selected ? 0 : 0.7), lineWidth: 0.6)
                                            }
                                            .frame(minHeight: 44)
                                            .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .contentMargins(.horizontal, 16, for: .scrollContent)
                        .scrollIndicators(.hidden)
                        .mask {
                            HStack(spacing: 0) {
                                Color.black
                                LinearGradient(
                                    colors: [.black, .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: 16)
                            }
                        }

                        if filtered.isEmpty {
                            emptyState(palette: palette, isDark: isDark)
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                        } else {
                            ForEach(filtered) { ex in
                                exerciseCard(ex, palette: palette, isDark: isDark)
                                    .padding(.horizontal, 16)
                            }
                        }
                    }
                    .padding(.top, 64)
                    .padding(.bottom, 120)
                }
                .scrollIndicators(.hidden)
                .trackHitHideHardTopEdge()
                .trackHitSoftBottomEdge()
                .trackHitReportScrollOffset()
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        proxy.scrollTo("exercises.top", anchor: .top)
                    }
                }
            }

            SoftBottomBlur(tint: palette.backgroundColor)
        }
        .trackHitPinnedHeading("Exercises", palette: palette) {
            Button {
                HapticEngine.light()
                editorContext = EditorContext(exercise: nil)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.textColor)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .trackHitGlass(in: Circle(), interactive: true)
            .buttonStyle(.plain)
            .accessibilityIdentifier("exercises.addButton")
            .accessibilityLabel("Add custom exercise")
        }
        .sheet(item: $editorContext) { ctx in
            CustomExerciseEditorView(existing: ctx.exercise)
                .environment(themeStore)
                .environment(workoutStore)
                .preferredColorScheme(themeStore.colorScheme)
        }
        .alert(
            "Delete Exercise?",
            isPresented: $showDeleteAlert,
            presenting: exerciseToDelete
        ) { ex in
            Button("Delete \"\(ex.name)\"", role: .destructive) {
                HapticEngine.warning()
                workoutStore.deleteCustomExercise(id: ex.id)
                exerciseToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                exerciseToDelete = nil
            }
        } message: { _ in
            Text("This also removes the exercise from any routines that include it.")
        }
    }

    private func exerciseCard(_ exercise: ExerciseTemplate, palette: ResolvedPalette, isDark: Bool) -> some View {
        let isExpanded = expandedIds.contains(exercise.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Button {
                    HapticEngine.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        if isExpanded { expandedIds.remove(exercise.id) }
                        else { expandedIds.insert(exercise.id) }
                    }
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(exercise.name)
                                .font(TrackHitTypography.cardTitle(size: 18))
                                .kerning(-0.2)
                                .foregroundStyle(palette.textColor)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: 8) {
                                MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                                Text("^[\(exercise.defaultSets.count) default set](inflect: true)")
                                    .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                    .foregroundStyle(palette.textMutedColor)
                            }
                        }

                        Spacer(minLength: 4)

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textSubtleColor)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(isExpanded ? "Collapses default sets" : "Expands default sets")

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
                        showDeleteAlert = true
                    } label: {
                        Label("Delete Exercise", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 34, height: 30)
                        .background(palette.surface2Color.opacity(isDark ? 0.75 : 0.9), in: .capsule)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Actions for \(exercise.name)")
            }

            if isExpanded && !exercise.defaultSets.isEmpty {
                VStack(spacing: 6) {
                    HStack {
                        Text("SET").frame(width: 40, alignment: .leading)
                        Text("WEIGHT").frame(maxWidth: .infinity, alignment: .leading)
                        Text("REPS").frame(width: 60, alignment: .trailing)
                    }
                    .font(TrackHitTypography.ui(size: 10, weight: .bold))
                    .kerning(0.6)
                    .foregroundStyle(palette.textSubtleColor)

                    Divider().overlay(palette.borderColor)

                    ForEach(Array(exercise.defaultSets.enumerated()), id: \.offset) { si, set in
                        let convertedW = Calculations.convertWeight(set.weight, from: exercise.unitSaved, to: workoutStore.unit)
                        let weightLabel = convertedW <= 0
                            ? "BW"
                            : "\(Calculations.formatWeight(convertedW, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)"
                        let rStr = Calculations.formatReps(set.reps)
                        HStack {
                            Text("\(si + 1)")
                                .font(TrackHitTypography.ui(size: 13, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(palette.textMutedColor)
                                .frame(width: 40, alignment: .leading)
                            Text(weightLabel)
                                .font(TrackHitTypography.ui(size: 14, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(palette.accentColor)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(rStr)
                                .font(TrackHitTypography.ui(size: 14, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(palette.textColor)
                                .frame(width: 60, alignment: .trailing)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .padding(12)
                .background(palette.surface2Color, in: .rect(cornerRadius: 12))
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
                showDeleteAlert = true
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
                .accessibilityHidden(true)
            Text(hasFilter ? "No matching exercises" : "No custom exercises")
                .font(TrackHitTypography.cardTitle(size: 20))
                .foregroundStyle(palette.textColor)
            Text(hasFilter ? "Try clearing your search or switching muscle group." : "Create custom movements with default weights and reps that sync into routines.")
                .font(TrackHitTypography.ui(size: 15))
                .foregroundStyle(palette.textMutedColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            if !hasFilter {
                Button {
                    editorContext = EditorContext(exercise: nil)
                } label: {
                    Label("Add Custom Exercise", systemImage: "plus")
                        .font(TrackHitTypography.ui(size: 14, weight: .bold))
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
