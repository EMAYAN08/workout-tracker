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

    @State private var showNumpad = false
    @State private var numpadExerciseIndex = 0
    @State private var numpadSetIndex = 0
    @State private var numpadField: NumpadField = .weight

    private var numpadSetsBinding: Binding<[ActiveSet]> {
        Binding(
            get: {
                guard numpadExerciseIndex >= 0, numpadExerciseIndex < exercises.count else { return [] }
                return exercises[numpadExerciseIndex].sets
            },
            set: { updated in
                guard numpadExerciseIndex >= 0, numpadExerciseIndex < exercises.count else { return }
                exercises[numpadExerciseIndex].sets = updated
            }
        )
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            NavigationStack {
                ZStack {
                    AmbientBackdrop(palette: palette, isDark: isDark)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            // Name field card
                            VStack(alignment: .leading, spacing: 8) {
                                Text("ROUTINE NAME")
                                    .font(TrackHitTypography.label())
                                    .kerning(1.0)
                                    .foregroundStyle(palette.textSubtleColor)

                                TextField("e.g., Push Day", text: $name)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(palette.textColor)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.surface2Color)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(palette.borderColor.opacity(0.6), lineWidth: 0.5)
                                    )
                                    .accessibilityIdentifier("routineBuilder.nameField")
                            }
                            .padding(16)
                            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)

                            if exercises.isEmpty {
                                HStack(spacing: 12) {
                                    Image(systemName: "moon.zzz.fill")
                                        .font(.system(size: 20))
                                        .foregroundStyle(palette.accentColor)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Rest Day Routine")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(palette.textColor)
                                        Text("Saving with 0 exercises logs an active recovery rest day to preserve your streak.")
                                            .font(.caption)
                                            .foregroundStyle(palette.textMutedColor)
                                    }
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 18)
                            } else {
                                HStack {
                                    Text("EXERCISES (\(exercises.count))")
                                        .font(TrackHitTypography.label())
                                        .kerning(1.0)
                                        .foregroundStyle(palette.textSubtleColor)
                                    Spacer()
                                }

                                ForEach(Array(exercises.enumerated()), id: \.element.id) { ei, exercise in
                                    exerciseCard(exercise, index: ei, palette: palette, isDark: isDark)
                                }
                            }

                            Button {
                                HapticEngine.light()
                                showSearch = true
                            } label: {
                                Label("Add Exercise", systemImage: "plus.circle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .trackHitGlassButton(prominent: false, tint: palette.accentColor)
                            .buttonBorderShape(.roundedRectangle(radius: 18))
                            .accessibilityIdentifier("routineBuilder.addExercise")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 120)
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
                        .fontWeight(.bold)
                        .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                        .accessibilityIdentifier("routineBuilder.save")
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

            if showNumpad && numpadExerciseIndex < exercises.count {
                CustomNumpadOverlay(
                    isPresented: $showNumpad,
                    sets: numpadSetsBinding,
                    activeSetIndex: $numpadSetIndex,
                    activeField: $numpadField,
                    exerciseName: exercises[numpadExerciseIndex].name,
                    unit: workoutStore.unit,
                    palette: palette,
                    isDark: isDark,
                    onMutate: { setIdx, field, newValue in
                        applyLocalSetEdit(exerciseIndex: numpadExerciseIndex, setIndex: setIdx, field: field, value: newValue)
                    },
                    onAddSet: {
                        addSet(to: numpadExerciseIndex)
                    },
                    onRemoveSet: { setIdx in
                        removeSet(exerciseIndex: numpadExerciseIndex, setIndex: setIdx)
                    }
                )
                .transition(.opacity)
                .zIndex(50)
            }
        }
        .onAppear {
            loadInitial()
        }
    }

    private func exerciseCard(_ exercise: ActiveExercise, index ei: Int, palette: ResolvedPalette, isDark: Bool) -> some View {
        let isExpanded = expandedIds.contains(exercise.id)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(exercise.name)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.textColor)
                    HStack(spacing: 8) {
                        MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                        Text("\(exercise.sets.count) \(exercise.sets.count == 1 ? "set" : "sets")")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.textMutedColor)
                    }
                }
                Spacer()

                if exercises.count > 1 {
                    Menu {
                        if ei > 0 {
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                    exercises.swapAt(ei, ei - 1)
                                }
                            } label: {
                                Label("Move Up", systemImage: "arrow.up")
                            }
                        }
                        if ei < exercises.count - 1 {
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                    exercises.swapAt(ei, ei + 1)
                                }
                            } label: {
                                Label("Move Down", systemImage: "arrow.down")
                            }
                        }
                        Button(role: .destructive) {
                            withAnimation {
                                removeExercise(at: ei)
                            }
                        } label: {
                            Label("Remove Exercise", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(palette.textMutedColor)
                            .frame(width: 34, height: 34)
                    }
                } else {
                    Button {
                        withAnimation {
                            removeExercise(at: ei)
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.dangerColor)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                }

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.textSubtleColor)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                HapticEngine.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    if isExpanded {
                        expandedIds.remove(exercise.id)
                    } else {
                        expandedIds.insert(exercise.id)
                    }
                }
            }

            if isExpanded {
                VStack(spacing: 8) {
                    HStack {
                        Text("SET").frame(width: 38, alignment: .leading)
                        Text(workoutStore.unit.rawValue.uppercased()).frame(maxWidth: .infinity)
                        Text("REPS").frame(maxWidth: .infinity)
                        Color.clear.frame(width: 32)
                    }
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .kerning(0.6)
                    .foregroundStyle(palette.textSubtleColor)

                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { si, set in
                        HStack(spacing: 8) {
                            Text("\(si + 1)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textMutedColor)
                                .frame(width: 38, alignment: .leading)

                            Button {
                                openNumpad(exerciseIndex: ei, setIndex: si, field: .weight)
                            } label: {
                                Text(set.weightText.isEmpty ? "0" : set.weightText)
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(set.weightText.isEmpty ? palette.textSubtleColor : palette.textColor)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.surface2Color))
                            }
                            .buttonStyle(.plain)

                            Button {
                                openNumpad(exerciseIndex: ei, setIndex: si, field: .reps)
                            } label: {
                                Text(set.repsText.isEmpty ? "0" : set.repsText)
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(set.repsText.isEmpty ? palette.textSubtleColor : palette.textColor)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.surface2Color))
                            }
                            .buttonStyle(.plain)

                            Button {
                                removeSet(exerciseIndex: ei, setIndex: si)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 13))
                                    .foregroundStyle(exercise.sets.count > 1 ? palette.dangerColor : palette.textSubtleColor.opacity(0.4))
                                    .frame(width: 32, height: 32)
                            }
                            .buttonStyle(.plain)
                            .disabled(exercise.sets.count <= 1)
                        }
                    }

                    Button {
                        addSet(to: ei)
                    } label: {
                        Label("Add Set", systemImage: "plus")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.accentColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(palette.accentSoftFillColor)
                            )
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
        if numpadExerciseIndex == ei && numpadSetIndex >= exercises[ei].sets.count {
            numpadSetIndex = max(0, exercises[ei].sets.count - 1)
        }
    }

    private func removeExercise(at index: Int) {
        guard index >= 0, index < exercises.count else { return }
        let removed = exercises.remove(at: index)
        expandedIds.remove(removed.id)
        if numpadExerciseIndex >= exercises.count {
            numpadExerciseIndex = max(0, exercises.count - 1)
        }
    }

    private func openNumpad(exerciseIndex: Int, setIndex: Int, field: NumpadField) {
        HapticEngine.selection()
        numpadExerciseIndex = exerciseIndex
        numpadSetIndex = setIndex
        numpadField = field
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            showNumpad = true
        }
    }

    private func applyLocalSetEdit(exerciseIndex ei: Int, setIndex si: Int, field: NumpadField, value: String) {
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
