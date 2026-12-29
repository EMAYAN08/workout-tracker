import SwiftUI
import TrackHitCore

struct RoutineBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    let existingRoutine: Routine?

    @State private var name: String = ""
    @State private var exercises: [ActiveExercise] = []
    @State private var expandedIds = Set<String>()
    @State private var showSearch = false

    @State private var showDial = false
    @State private var dialExerciseIndex = 0
    @State private var dialSetIndex = 0
    @State private var dialField: DialField = .weight
    @State private var reorderState = ExerciseReorderState()
    @State private var isReorderMode = false
    @State private var savedExpandedBeforeReorder = Set<String>()
    @State private var hasLoaded = false

    private var resolvedAccentHex: String {
        let resolver = RoutineColorResolver(routines: workoutStore.shownRoutines)
        if let existing = existingRoutine {
            return resolver.color(forKey: "id:\(existing.id)")
        }
        let normalized = RoutineColors.normalizeRoutineName(name)
        if !normalized.isEmpty {
            return resolver.color(forKey: "name:\(normalized)")
        }
        return RoutineColors.palette[workoutStore.shownRoutines.count % RoutineColors.palette.count]
    }

    private var targetedMuscleGroups: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for ex in exercises {
            let key = ex.muscleGroup.lowercased()
            if seen.insert(key).inserted {
                result.append(key)
            }
        }
        return result
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let dotColor = Color(hex: resolvedAccentHex)
        let muscles = targetedMuscleGroups

        ZStack {
            NavigationStack {
                ZStack {
                    AmbientBackdrop(palette: palette, isDark: isDark)

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            // Name & Routine Identity Card
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(dotColor)
                                        .frame(width: 10, height: 10)
                                        .shadow(color: dotColor.opacity(0.45), radius: 4)
                                        .accessibilityHidden(true)
                                    Text("ROUTINE NAME")
                                        .font(TrackHitTypography.label())
                                        .kerning(1.0)
                                        .foregroundStyle(palette.textSubtleColor)
                                    Spacer()
                                    if !exercises.isEmpty {
                                        let totalSets = exercises.reduce(0) { $0 + $1.sets.count }
                                        Text("\(exercises.count) ex · \(totalSets) sets")
                                            .font(TrackHitTypography.ui(size: 11, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(palette.textMutedColor)
                                    }
                                }

                                TextField("e.g., Push Day", text: $name)
                                    .font(TrackHitTypography.cardTitle(size: 20))
                                    .foregroundStyle(palette.textColor)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)
                                    .background(palette.surface2Color, in: .rect(cornerRadius: 12))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(palette.borderColor.opacity(0.6), lineWidth: 0.5)
                                    }
                                    .accessibilityIdentifier("routineBuilder.nameField")

                                if !muscles.isEmpty {
                                    FlowWrapLayout(spacing: 6) {
                                        ForEach(muscles, id: \.self) { group in
                                            MuscleTagPill(group: group, isDark: isDark)
                                        }
                                    }
                                    .padding(.top, 2)
                                }
                            }
                            .padding(16)
                            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)

                            if exercises.isEmpty {
                                VStack(spacing: 14) {
                                    Image(systemName: "dumbbell.fill")
                                        .font(.system(size: 30, weight: .semibold))
                                        .foregroundStyle(palette.accentColor)
                                        .frame(width: 60, height: 60)
                                        .background(palette.accentSoftFillColor, in: .circle)
                                        .accessibilityHidden(true)

                                    VStack(spacing: 5) {
                                        Text("Build Your Split")
                                            .font(TrackHitTypography.cardTitle(size: 19))
                                            .foregroundStyle(palette.textColor)
                                        Text("Add movements below with default target weights and reps so you can start lifting in one tap.")
                                            .font(TrackHitTypography.ui(size: 15))
                                            .foregroundStyle(palette.textMutedColor)
                                            .multilineTextAlignment(.center)
                                            .padding(.horizontal, 10)
                                    }
                                }
                                .padding(.vertical, 28)
                                .padding(.horizontal, 16)
                                .frame(maxWidth: .infinity)
                                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
                            } else {
                                HStack(spacing: 8) {
                                    Text("EXERCISES (\(exercises.count))")
                                        .font(TrackHitTypography.label())
                                        .kerning(1.0)
                                        .foregroundStyle(palette.textSubtleColor)
                                        .accessibilityAddTraits(.isHeader)
                                    Spacer()
                                    if exercises.count > 1 {
                                        ExerciseReorderTogglePill(
                                            isReorderMode: isReorderMode,
                                            palette: palette,
                                            isDark: isDark,
                                            action: toggleReorderMode
                                        )
                                    }
                                }

                                ForEach(Array(exercises.enumerated()), id: \.element.id) { ei, exercise in
                                    exerciseCard(exercise, index: ei, palette: palette, isDark: isDark)
                                        .trackHitDraggableExerciseCard(
                                            id: exercise.id,
                                            state: reorderState,
                                            cornerRadius: 20,
                                            accentColor: palette.accentColor,
                                            isDark: isDark
                                        ) { newHeight in
                                            reorderState.recordHeight(newHeight, for: exercise.id)
                                        }
                                }
                            }

                            Button {
                                HapticEngine.light()
                                showDial = false
                                showSearch = true
                            } label: {
                                Label("Add Exercise", systemImage: "plus.circle.fill")
                                    .font(TrackHitTypography.ui(size: 16, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .trackHitGlassButton(prominent: false, tint: palette.accentColor)
                            .buttonBorderShape(.roundedRectangle(radius: 18))
                            .accessibilityIdentifier("routineBuilder.addExercise")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, showDial ? 460 : 120)
                    }
                    .scrollIndicators(.hidden)
                    .trackHitSoftSystemEdge()
                    .sheet(isPresented: $showDial) {
                        if dialExerciseIndex < exercises.count {
                            TactilePlateDialSheet(
                                isPresented: $showDial,
                                sets: exercises[dialExerciseIndex].sets,
                                activeSetIndex: $dialSetIndex,
                                activeField: $dialField,
                                exerciseName: exercises[dialExerciseIndex].name,
                                unit: workoutStore.unit,
                                palette: palette,
                                isDark: isDark,
                                isSoundEnabled: workoutStore.plateSoundEnabled,
                                showLogSetCTA: false,
                                canDeleteSet: exercises[dialExerciseIndex].sets.count > 1,
                                onToggleSound: {
                                    workoutStore.setPlateSoundEnabled(!workoutStore.plateSoundEnabled)
                                },
                                onMutate: { setIdx, field, newValue in
                                    applyLocalSetEdit(exerciseIndex: dialExerciseIndex, setIndex: setIdx, field: field, value: newValue)
                                },
                                onAddSet: {
                                    addSet(to: dialExerciseIndex)
                                },
                                onRemoveSet: { setIdx in
                                    removeSet(exerciseIndex: dialExerciseIndex, setIndex: setIdx)
                                }
                            )
                            .preferredColorScheme(themeStore.colorScheme)
                        }
                    }
                }
                .navigationTitle(existingRoutine == nil ? "New Routine" : "Edit Routine")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            HapticEngine.light()
                            dismiss()
                        }
                        .foregroundStyle(palette.textColor)
                        .accessibilityIdentifier("routineBuilder.cancel")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            saveRoutine()
                        }
                        .bold()
                        .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                        .accessibilityIdentifier("routineBuilder.save")
                    }
                }
            }
            .sheet(isPresented: $showSearch) {
                ExerciseSearchSheet { template in
                    addExercise(template)
                }
                .environment(themeStore)
                .environment(workoutStore)
                .preferredColorScheme(themeStore.colorScheme)
            }
        }
        .onAppear {
            guard !hasLoaded else { return }
            hasLoaded = true
            loadInitial()
        }
    }

    private func exerciseCard(_ exercise: ActiveExercise, index ei: Int, palette: ResolvedPalette, isDark: Bool) -> some View {
        let isExpanded = expandedIds.contains(exercise.id)
        let isBeingDragged = reorderState.isDragging(exercise.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                if exercises.count > 1 {
                    ExerciseDragHandle(
                        isDragging: isBeingDragged,
                        isHighlighted: isReorderMode,
                        palette: palette,
                        onDragBegan: {
                            if showDial {
                                showDial = false
                            }
                            reorderState.beginDrag(id: exercise.id)
                        },
                        onDragChanged: { delta in
                            reorderState.updateDrag(
                                totalDeltaY: delta,
                                orderedIds: exercises.map(\.id),
                                spacing: 16
                            ) { from, to in
                                moveExercise(from: from, to: to)
                            }
                        },
                        onDragEnded: {
                            reorderState.endDrag { finishedId in
                                reorderState.clearSettlingIfMatches(finishedId)
                            }
                        },
                        onMoveUp: ei > 0 ? {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                moveExercise(from: ei, to: ei - 1)
                            }
                        } : nil,
                        onMoveDown: ei < exercises.count - 1 ? {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                moveExercise(from: ei, to: ei + 1)
                            }
                        } : nil
                    )
                }

                Button {
                    HapticEngine.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        if isExpanded {
                            expandedIds.remove(exercise.id)
                        } else {
                            expandedIds.insert(exercise.id)
                            if isReorderMode {
                                isReorderMode = false
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(exercise.name)
                                .font(TrackHitTypography.cardTitle(size: 17))
                                .foregroundStyle(palette.textColor)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: 8) {
                                MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                                Text("^[\(exercise.sets.count) set](inflect: true)")
                                    .font(TrackHitTypography.ui(size: 12, weight: .medium))
                                    .foregroundStyle(palette.textMutedColor)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 4)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .contentTransition(.symbolEffect(.replace))
                            .foregroundStyle(palette.textSubtleColor)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .layoutPriority(1)
                .accessibilityHint(isExpanded ? "Collapses exercise sets" : "Expands exercise sets")

                Menu {
                    Button(role: .destructive) {
                        withAnimation {
                            removeExercise(at: ei)
                        }
                    } label: {
                        Label("Remove Exercise", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .padding(.trailing, -10)
                .accessibilityLabel("Options for \(exercise.name)")
            }

            if isExpanded {
                VStack(spacing: 8) {
                    HStack {
                        Text("SET").frame(width: 34, alignment: .leading)
                        Text(workoutStore.unit.rawValue.uppercased()).frame(maxWidth: .infinity)
                        Text("REPS").frame(maxWidth: .infinity)
                        Color.clear.frame(width: 44)
                    }
                    .font(TrackHitTypography.ui(size: 10, weight: .bold))
                    .kerning(0.6)
                    .foregroundStyle(palette.textSubtleColor)

                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { si, set in
                        let isWeightFocused = showDial && dialExerciseIndex == ei && dialSetIndex == si && dialField == .weight
                        let isRepsFocused = showDial && dialExerciseIndex == ei && dialSetIndex == si && dialField == .reps

                        HStack(spacing: 8) {
                            Text("\(si + 1)")
                                .font(TrackHitTypography.ui(size: 14, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(palette.textMutedColor)
                                .frame(width: 34, alignment: .leading)

                            let isBodyweightSet = set.weightText.isEmpty || set.weightValue <= 0
                            Button {
                                openDial(exerciseIndex: ei, setIndex: si, field: .weight)
                            } label: {
                                Text(isBodyweightSet ? "BW" : set.weightText)
                                    .font(TrackHitTypography.ui(size: isBodyweightSet ? 13 : 15, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(isBodyweightSet ? palette.textSubtleColor : palette.textColor)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(palette.surface2Color, in: .rect(cornerRadius: 10))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(isWeightFocused ? palette.accentColor : Color.clear, lineWidth: 1.5)
                                    }
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(isBodyweightSet ? "Set \(si + 1) weight, bodyweight" : "Set \(si + 1) weight, \(set.weightText) \(workoutStore.unit.rawValue)")

                            Button {
                                openDial(exerciseIndex: ei, setIndex: si, field: .reps)
                            } label: {
                                Text(set.repsText.isEmpty ? "0" : set.repsText)
                                    .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(set.repsText.isEmpty ? palette.textSubtleColor : palette.textColor)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(palette.surface2Color, in: .rect(cornerRadius: 10))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(isRepsFocused ? palette.accentColor : Color.clear, lineWidth: 1.5)
                                    }
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Set \(si + 1) reps, \(set.repsText.isEmpty ? "0" : set.repsText)")

                            Button {
                                removeSet(exerciseIndex: ei, setIndex: si)
                            } label: {
                                Image(systemName: "minus.circle")
                                    .font(.system(size: 16))
                                    .foregroundStyle(exercise.sets.count > 1 ? palette.textMutedColor : palette.textSubtleColor.opacity(0.35))
                                    .frame(width: 44, height: 44)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .disabled(exercise.sets.count <= 1)
                            .accessibilityLabel("Remove set \(si + 1)")
                        }
                    }

                    Button {
                        addSet(to: ei)
                    } label: {
                        Label("Add Set", systemImage: "plus")
                            .font(TrackHitTypography.ui(size: 13, weight: .semibold))
                            .foregroundStyle(palette.accentColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(palette.accentSoftFillColor, in: .rect(cornerRadius: 10))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
    }

    private func loadInitial() {
        guard let existing = existingRoutine else { return }
        name = existing.name
        exercises = existing.exercises.map { ex in
            let sets: [ActiveSet] = ex.defaultSets.map { s in
                let w = Calculations.convertWeight(s.weight, from: ex.unitSaved, to: workoutStore.unit)
                return ActiveSet(
                    type: s.type,
                    weightText: w > 0 ? Calculations.formatWeight(w, unit: workoutStore.unit) : "",
                    repsText: s.reps > 0 ? (s.reps.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(s.reps)) : String(s.reps)) : ""
                )
            }
            return ActiveExercise(
                id: ex.id,
                name: ex.name,
                muscleGroup: ex.muscleGroup,
                gifUrl: ex.gifUrl,
                sets: sets.isEmpty ? [ActiveSet(type: SetType.working.rawValue, weightText: "", repsText: "10")] : sets
            )
        }
        expandedIds = Set(exercises.map(\.id))
    }

    private func addExercise(_ template: ExerciseTemplate) {
        let initialSets: [ActiveSet] = template.defaultSets.isEmpty
            ? [ActiveSet(type: SetType.working.rawValue, weightText: "", repsText: "10")]
            : template.defaultSets.map { s in
                let w = Calculations.convertWeight(s.weight, from: template.unitSaved, to: workoutStore.unit)
                return ActiveSet(
                    type: s.type,
                    weightText: w > 0 ? Calculations.formatWeight(w, unit: workoutStore.unit) : "",
                    repsText: s.reps > 0 ? (s.reps.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(s.reps)) : String(s.reps)) : ""
                )
            }
        let ex = ActiveExercise(
            id: template.id,
            name: template.name,
            muscleGroup: template.muscleGroup,
            gifUrl: template.gifUrl,
            sets: initialSets
        )
        exercises.append(ex)
        expandedIds.insert(ex.id)
    }

    private func addSet(to ei: Int) {
        guard ei >= 0, ei < exercises.count else { return }
        HapticEngine.light()
        let last = exercises[ei].sets.last
        exercises[ei].sets.append(
            ActiveSet(
                type: last?.type ?? SetType.working.rawValue,
                weightText: last?.weightText ?? "",
                repsText: last?.repsText ?? ""
            )
        )
    }

    private func removeSet(exerciseIndex ei: Int, setIndex si: Int) {
        guard ei >= 0, ei < exercises.count,
              exercises[ei].sets.count > 1,
              si >= 0, si < exercises[ei].sets.count else { return }
        HapticEngine.light()
        exercises[ei].sets.remove(at: si)
        if dialExerciseIndex == ei && dialSetIndex >= exercises[ei].sets.count {
            dialSetIndex = max(0, exercises[ei].sets.count - 1)
        }
    }

    private func removeExercise(at index: Int) {
        guard index >= 0, index < exercises.count else { return }
        let removed = exercises.remove(at: index)
        expandedIds.remove(removed.id)
        savedExpandedBeforeReorder.remove(removed.id)
        if exercises.count <= 1 && isReorderMode {
            isReorderMode = false
        }
        if dialExerciseIndex >= exercises.count {
            dialExerciseIndex = max(0, exercises.count - 1)
        }
    }

    private func moveExercise(from source: Int, to destination: Int) {
        guard source >= 0, source < exercises.count,
              destination >= 0, destination < exercises.count,
              source != destination else { return }
        let item = exercises.remove(at: source)
        exercises.insert(item, at: destination)
        if showDial {
            if dialExerciseIndex == source {
                dialExerciseIndex = destination
            } else if source < destination && dialExerciseIndex > source && dialExerciseIndex <= destination {
                dialExerciseIndex -= 1
            } else if destination < source && dialExerciseIndex >= destination && dialExerciseIndex < source {
                dialExerciseIndex += 1
            }
        }
    }

    private func toggleReorderMode() {
        HapticEngine.selection()
        if showDial {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                showDial = false
            }
        }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
            if isReorderMode {
                expandedIds = savedExpandedBeforeReorder.intersection(Set(exercises.map(\.id)))
                isReorderMode = false
            } else {
                savedExpandedBeforeReorder = expandedIds
                expandedIds.removeAll()
                isReorderMode = true
            }
        }
    }

    private func openDial(exerciseIndex: Int, setIndex: Int, field: DialField) {
        HapticEngine.selection()
        dialExerciseIndex = exerciseIndex
        dialSetIndex = setIndex
        dialField = field
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            showDial = true
        }
    }

    private func applyLocalSetEdit(exerciseIndex ei: Int, setIndex si: Int, field: DialField, value: String) {
        guard ei >= 0, ei < exercises.count, si >= 0, si < exercises[ei].sets.count else { return }
        if field == .weight {
            exercises[ei].sets[si].weightText = value
            if si == 0 {
                for j in 1..<exercises[ei].sets.count {
                    exercises[ei].sets[j].weightText = value
                }
            }
        } else {
            exercises[ei].sets[si].repsText = value
            if si == 0 {
                for j in 1..<exercises[ei].sets.count {
                    exercises[ei].sets[j].repsText = value
                }
            }
        }
    }

    private func saveRoutine() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? (exercises.isEmpty ? "Rest Day" : "New Routine") : trimmed
        let templates: [ExerciseTemplate] = exercises.map { ex in
            ExerciseTemplate(
                id: ex.id,
                name: ex.name,
                muscleGroup: ex.muscleGroup,
                gifUrl: ex.gifUrl,
                unitSaved: workoutStore.unit,
                defaultSets: ex.sets.map { $0.toWorkoutSet() }
            )
        }

        if let existing = existingRoutine {
            workoutStore.updateRoutine(Routine(id: existing.id, name: finalName, exercises: templates))
        } else {
            workoutStore.createRoutine(name: finalName, exercises: templates)
        }
        HapticEngine.success()
        dismiss()
    }
}
