import SwiftUI
import TrackHitCore

struct CustomExerciseEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    let existing: ExerciseTemplate?

    @State private var name = ""
    @State private var muscleGroup = "chest"
    @State private var sets: [ActiveSet] = [ActiveSet(type: SetType.working.rawValue, weightText: "", repsText: "10")]

    @State private var showDial = false
    @State private var dialSetIndex = 0
    @State private var dialField: DialField = .weight
    @State private var hasLoaded = false

    private let muscleOptions = ["chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            NavigationStack {
                ZStack {
                    AmbientBackdrop(palette: palette, isDark: isDark)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            // Details card
                            VStack(alignment: .leading, spacing: 14) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("EXERCISE NAME")
                                        .font(TrackHitTypography.label())
                                        .kerning(1.0)
                                        .foregroundStyle(palette.textSubtleColor)
                                    TextField("e.g., Cable Lateral Raise", text: $name)
                                        .font(TrackHitTypography.cardTitle(size: 18))
                                        .foregroundStyle(palette.textColor)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .background(palette.surface2Color, in: .rect(cornerRadius: 12))
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text("MUSCLE GROUP")
                                        .font(TrackHitTypography.label())
                                        .kerning(1.0)
                                        .foregroundStyle(palette.textSubtleColor)
                                    Picker("Muscle Group", selection: $muscleGroup) {
                                        ForEach(muscleOptions, id: \.self) { g in
                                            Text(MuscleTagPalette.titleCase(g)).tag(g)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(palette.surface2Color, in: .rect(cornerRadius: 12))
                                }
                            }
                            .padding(16)
                            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)

                            // Default Sets card
                            VStack(alignment: .leading, spacing: 12) {
                                Text("DEFAULT SETS")
                                    .font(TrackHitTypography.label())
                                    .kerning(1.0)
                                    .foregroundStyle(palette.textSubtleColor)

                                HStack {
                                    Text("SET").frame(width: 34, alignment: .leading)
                                    Text(workoutStore.unit.rawValue.uppercased()).frame(maxWidth: .infinity)
                                    Text("REPS").frame(maxWidth: .infinity)
                                    Color.clear.frame(width: 44)
                                }
                                .font(TrackHitTypography.ui(size: 10, weight: .bold))
                                .kerning(0.6)
                                .foregroundStyle(palette.textSubtleColor)

                                ForEach(Array(sets.enumerated()), id: \.element.id) { si, set in
                                    let isWeightFocused = showDial && dialSetIndex == si && dialField == .weight
                                    let isRepsFocused = showDial && dialSetIndex == si && dialField == .reps
                                    let isBodyweightSet = set.weightText.isEmpty || set.weightValue <= 0

                                    HStack(spacing: 8) {
                                        Text("\(si + 1)")
                                            .font(TrackHitTypography.ui(size: 14, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundStyle(palette.textMutedColor)
                                            .frame(width: 34, alignment: .leading)

                                        Button {
                                            HapticEngine.selection()
                                            dialSetIndex = si
                                            dialField = .weight
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) { showDial = true }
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
                                            HapticEngine.selection()
                                            dialSetIndex = si
                                            dialField = .reps
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) { showDial = true }
                                        } label: {
                                            Text(set.repsText.isEmpty ? "0" : set.repsText)
                                                .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(palette.textColor)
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
                                            removeSet(at: si)
                                        } label: {
                                            Image(systemName: "minus.circle")
                                                .font(.system(size: 16))
                                                .foregroundStyle(sets.count > 1 ? palette.textMutedColor : palette.textSubtleColor.opacity(0.35))
                                                .frame(width: 44, height: 44)
                                                .contentShape(.rect)
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(sets.count <= 1)
                                        .accessibilityLabel("Remove set \(si + 1)")
                                    }
                                }

                                Button {
                                    addSet()
                                } label: {
                                    Label("Add Default Set", systemImage: "plus")
                                        .font(TrackHitTypography.ui(size: 14, weight: .bold))
                                        .foregroundStyle(palette.accentColor)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(palette.accentSoftFillColor, in: .rect(cornerRadius: 12))
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(16)
                            .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, showDial ? 440 : 100)
                    }
                    .scrollIndicators(.hidden)
                    .trackHitSoftSystemEdge()
                }
                .navigationTitle(existing == nil ? "New Exercise" : "Edit Exercise")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .bold()
                            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .sheet(isPresented: $showDial) {
                    TactilePlateDialSheet(
                        isPresented: $showDial,
                        sets: sets,
                        activeSetIndex: $dialSetIndex,
                        activeField: $dialField,
                        exerciseName: name.isEmpty ? "Exercise" : name,
                        unit: workoutStore.unit,
                        palette: palette,
                        isDark: isDark,
                        isSoundEnabled: workoutStore.plateSoundEnabled,
                        showLogSetCTA: false,
                        canDeleteSet: sets.count > 1,
                        onToggleSound: {
                            workoutStore.setPlateSoundEnabled(!workoutStore.plateSoundEnabled)
                        },
                        onMutate: { setIdx, field, value in
                            guard sets.indices.contains(setIdx) else { return }
                            if field == .weight {
                                sets[setIdx].weightText = value
                            } else {
                                sets[setIdx].repsText = value
                            }
                        },
                        onAddSet: addSet,
                        onRemoveSet: removeSet
                    )
                    .preferredColorScheme(themeStore.colorScheme)
                }
            }
        }
        .onAppear {
            guard !hasLoaded else { return }
            hasLoaded = true
            if let existing {
                name = existing.name
                muscleGroup = existing.muscleGroup.lowercased()
                let converted = existing.defaultSets.map { s in
                    let w = Calculations.convertWeight(s.weight, from: existing.unitSaved, to: workoutStore.unit)
                    return ActiveSet(
                        type: s.type,
                        weightText: w > 0 ? Calculations.formatWeight(w, unit: workoutStore.unit) : "",
                        repsText: s.reps > 0 ? (s.reps.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(s.reps)) : String(s.reps)) : ""
                    )
                }
                if !converted.isEmpty {
                    sets = converted
                }
            }
        }
    }

    private func addSet() {
        HapticEngine.light()
        let last = sets.last
        sets.append(ActiveSet(type: last?.type ?? SetType.working.rawValue, weightText: last?.weightText ?? "", repsText: last?.repsText ?? ""))
    }

    private func removeSet(at index: Int) {
        guard sets.count > 1, index >= 0, index < sets.count else { return }
        HapticEngine.light()
        sets.remove(at: index)
        if dialSetIndex >= sets.count {
            dialSetIndex = max(0, sets.count - 1)
        }
    }

    private func save() {
        let convertedSets = sets.map { $0.toWorkoutSet() }
        if let existing {
            workoutStore.updateCustomExercise(
                id: existing.id,
                name: name,
                muscleGroup: muscleGroup,
                defaultSets: convertedSets
            )
        } else {
            workoutStore.createCustomExercise(
                name: name,
                muscleGroup: muscleGroup,
                defaultSets: convertedSets
            )
        }
        HapticEngine.success()
        dismiss()
    }
}
