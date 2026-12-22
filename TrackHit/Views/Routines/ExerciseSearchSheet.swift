import SwiftUI
import TrackHitCore

struct ExerciseSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    let onSelect: (ExerciseTemplate) -> Void

    @State private var query = ""
    @State private var selectedGroup: String = "all"
    @State private var customMuscleGroup: String = "chest"

    private let filterGroups = ["all", "chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]
    private let muscleOptions = ["chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]

    private var filteredResults: [ExerciseTemplate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let pool: [ExerciseTemplate]
        if trimmed.isEmpty {
            // Show custom exercises first, then full 263 catalog
            var seen = Set<String>()
            var combined: [ExerciseTemplate] = []
            for ex in workoutStore.shownExercises + ExerciseCatalog.all {
                let key = ex.name.lowercased()
                if !seen.contains(key) {
                    seen.insert(key)
                    combined.append(ex)
                }
            }
            pool = combined
        } else {
            pool = ExerciseCatalog.search(query: trimmed, customExercises: workoutStore.shownExercises)
        }

        if selectedGroup == "all" {
            return pool
        }
        return pool.filter { $0.muscleGroup.lowercased() == selectedGroup }
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)

        NavigationStack {
            ZStack {
                AmbientBackdrop(palette: palette, isDark: isDark)

                VStack(spacing: 0) {
                    // Search Field
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(palette.textSubtleColor)
                        TextField("Search 263+ exercises...", text: $query)
                            .foregroundStyle(palette.textColor)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("exerciseSearch.field")
                        if !query.isEmpty {
                            Button {
                                query = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(palette.textSubtleColor)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 14)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    // Horizontal Muscle Filter Chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filterGroups, id: \.self) { group in
                                let isSelected = selectedGroup == group
                                Button {
                                    HapticEngine.selection()
                                    selectedGroup = group
                                } label: {
                                    Text(group == "all" ? "All" : MuscleTagPalette.titleCase(group))
                                        .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                                        .foregroundStyle(isSelected ? palette.accentFgColor : palette.textMutedColor)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(isSelected ? palette.accentColor : palette.surfaceColor)
                                        )
                                        .overlay(
                                            Capsule(style: .continuous)
                                                .strokeBorder(palette.borderColor.opacity(isSelected ? 0 : 0.7), lineWidth: 0.6)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .scrollIndicators(.hidden)

                    List {
                        // Inline Create Custom Exercise card when searching
                        if !trimmedQuery.isEmpty {
                            Section {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Image(systemName: "plus.square.fill")
                                            .foregroundStyle(palette.accentColor)
                                        Text("Create \"\(trimmedQuery)\"")
                                            .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                            .foregroundStyle(palette.textColor)
                                            .lineLimit(1)
                                    }

                                    Picker("Muscle Group", selection: $customMuscleGroup) {
                                        ForEach(muscleOptions, id: \.self) { group in
                                            Text(MuscleTagPalette.titleCase(group)).tag(group)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .tint(palette.accentColor)

                                    Button {
                                        HapticEngine.success()
                                        let created = workoutStore.createCustomExercise(
                                            name: trimmedQuery,
                                            muscleGroup: customMuscleGroup
                                        )
                                        onSelect(created)
                                        dismiss()
                                    } label: {
                                        Text("Add Custom Exercise")
                                            .font(TrackHitTypography.ui(size: 14, weight: .bold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                    }
                                    .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                                    .accessibilityIdentifier("exerciseSearch.addCustom")
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(palette.surfaceColor)
                        }

                        Section {
                            ForEach(filteredResults) { exercise in
                                Button {
                                    HapticEngine.light()
                                    onSelect(exercise)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(exercise.name)
                                                .font(TrackHitTypography.ui(size: 15, weight: .semibold))
                                                .foregroundStyle(palette.textColor)
                                            MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                                        }
                                        Spacer()
                                        Image(systemName: "plus.circle")
                                            .font(.system(size: 19))
                                            .foregroundStyle(palette.accentColor)
                                    }
                                    .padding(.vertical, 4)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("exerciseSearch.row.\(exercise.id)")
                            }
                        }
                        .listRowBackground(palette.surfaceColor)
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.hidden)
                }
            }
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                    .accessibilityIdentifier("exerciseSearch.close")
                }
            }
        }
    }
}
