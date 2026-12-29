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
    @State private var cachedResults: [ExerciseTemplate] = []

    private let filterGroups = ["all", "chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]
    private let muscleOptions = ["chest", "back", "legs", "shoulders", "arms", "core", "cardio", "other"]

    private struct SearchCacheKey: Equatable {
        let query: String
        let selectedGroup: String
        let customExercises: [ExerciseTemplate]
    }

    private func computeFilteredResults(key: SearchCacheKey) -> [ExerciseTemplate] {
        let trimmed = key.query.trimmingCharacters(in: .whitespacesAndNewlines)
        let pool: [ExerciseTemplate]
        if trimmed.isEmpty {
            var seen = Set<String>()
            var combined: [ExerciseTemplate] = []
            for ex in key.customExercises + ExerciseCatalog.all {
                let nameKey = ex.name.lowercased()
                if !seen.contains(nameKey) {
                    seen.insert(nameKey)
                    combined.append(ex)
                }
            }
            pool = combined
        } else {
            pool = ExerciseCatalog.search(query: trimmed, customExercises: key.customExercises)
        }

        if key.selectedGroup == "all" {
            return pool
        }
        return pool.filter { $0.muscleGroup.lowercased() == key.selectedGroup }
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let cacheKey = SearchCacheKey(
            query: query,
            selectedGroup: selectedGroup,
            customExercises: workoutStore.shownExercises
        )

        NavigationStack {
            ZStack {
                AmbientBackdrop(palette: palette, isDark: isDark)

                VStack(spacing: 0) {
                    // Search Field
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(palette.textSubtleColor)
                            .accessibilityHidden(true)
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
                                    .frame(width: 44, height: 44)
                                    .contentShape(.circle)
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, -10)
                            .padding(.trailing, -10)
                            .accessibilityLabel("Clear search")
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 14)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    // Horizontal Muscle Filter Chips
                    ScrollView(.horizontal) {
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
                                            isSelected ? palette.accentColor : palette.surfaceColor,
                                            in: .capsule
                                        )
                                        .overlay {
                                            Capsule(style: .continuous)
                                                .strokeBorder(palette.borderColor.opacity(isSelected ? 0 : 0.7), lineWidth: 0.6)
                                        }
                                        .frame(minHeight: 44)
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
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
                                            .accessibilityHidden(true)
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
                            ForEach(cachedResults) { exercise in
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
                                            .accessibilityHidden(true)
                                    }
                                    .padding(.vertical, 4)
                                    .contentShape(.rect)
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
            .task(id: cacheKey) {
                cachedResults = computeFilteredResults(key: cacheKey)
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
