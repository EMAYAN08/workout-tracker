import SwiftUI
import TrackHitCore

struct ActiveWorkoutView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var expandedIds = Set<String>()
    @State private var showSearch = false
    @State private var showCancelConfirm = false
    @State private var showNumpad = false
    @State private var numpadExerciseIndex = 0
    @State private var numpadSetIndex = 0
    @State private var numpadField: NumpadField = .weight
    @State private var hasInitializedExpanded = false

    private var activeWorkout: ActiveWorkoutState? {
        workoutStore.activeWorkout
    }

    private var numpadSetsBinding: Binding<[ActiveSet]> {
        Binding(
            get: {
                guard let exs = workoutStore.activeWorkout?.exercises,
                      numpadExerciseIndex >= 0, numpadExerciseIndex < exs.count else { return [] }
                return exs[numpadExerciseIndex].sets
            },
            set: { _ in }
        )
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            if let workout = activeWorkout {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            telemetryHUD(palette: palette, isDark: isDark)

                            if workout.exercises.isEmpty {
                                restDayCard(palette: palette, isDark: isDark)
                            } else {
                                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { ei, exercise in
                                    exerciseCard(
                                        exercise: exercise,
                                        ei: ei,
                                        totalExercises: workout.exercises.count,
                                        proxy: proxy,
                                        palette: palette,
                                        isDark: isDark
                                    )
                                    .id("ex.\(exercise.id)")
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
                            .accessibilityIdentifier("activeWorkout.addExercise")
                            .padding(.top, 4)

                            Button {
                                workoutStore.finishWorkout(auto: false)
                            } label: {
                                Text(workoutStore.isRestSession ? "Log Rest Day" : "Finish Workout")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(palette.accentFgColor)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                            }
                            .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                            .buttonBorderShape(.roundedRectangle(radius: 18))
                            .padding(.top, 2)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 120)
                    }
                    .safeAreaInset(edge: .top, spacing: 0) {
                        topGlassBar(workout: workout, palette: palette, isDark: isDark)
                    }
                }
            }

            if showNumpad,
               let exs = activeWorkout?.exercises,
               numpadExerciseIndex < exs.count {
                CustomNumpadOverlay(
                    isPresented: $showNumpad,
                    sets: numpadSetsBinding,
                    activeSetIndex: $numpadSetIndex,
                    activeField: $numpadField,
                    exerciseName: exs[numpadExerciseIndex].name,
                    unit: workoutStore.unit,
                    palette: palette,
                    isDark: isDark,
                    onMutate: { setIdx, field, value in
                        workoutStore.updateSet(
                            exerciseIndex: numpadExerciseIndex,
                            setIndex: setIdx,
                            field: field == .weight ? .weight : .reps,
                            value: value
                        )
                    },
                    onAddSet: {
                        workoutStore.addSetToExercise(at: numpadExerciseIndex)
                    },
                    onRemoveSet: { setIdx in
                        workoutStore.removeSet(exerciseIndex: numpadExerciseIndex, setIndex: setIdx)
                        if let count = workoutStore.activeWorkout?.exercises[numpadExerciseIndex].sets.count,
                           numpadSetIndex >= count {
                            numpadSetIndex = max(0, count - 1)
                        }
                    }
                )
                .transition(.opacity)
                .zIndex(40)
            }

            if let pr = workoutStore.prEvent {
                PRCelebrationOverlay(event: pr, palette: palette, isDark: isDark) {
                    workoutStore.dismissPR()
                }
                .transition(.opacity)
                .zIndex(60)
            }
        }
        .sheet(isPresented: $showSearch) {
            ExerciseSearchSheet { template in
                workoutStore.addExerciseToActiveWorkout(template)
                if let last = workoutStore.activeWorkout?.exercises.last {
                    expandedIds.insert(last.id)
                }
            }
            .environment(themeStore)
            .environment(workoutStore)
            .preferredColorScheme(themeStore.colorScheme)
        }
        .confirmationDialog(
            "Cancel Workout?",
            isPresented: $showCancelConfirm,
            titleVisibility: .visible
        ) {
            Button("Discard Workout", role: .destructive) {
                HapticEngine.warning()
                workoutStore.cancelWorkout()
            }
            Button("Keep Lifting", role: .cancel) {}
        } message: {
            Text("All sets logged in this session will be discarded.")
        }
        .onAppear {
            if !hasInitializedExpanded, let exs = activeWorkout?.exercises {
                expandedIds = Set(exs.map(\.id))
                hasInitializedExpanded = true
            }
        }
    }

    // MARK: - Top Glass Bar

    private func topGlassBar(workout: ActiveWorkoutState, palette: ResolvedPalette, isDark: Bool) -> some View {
        TrackHitGlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    showCancelConfirm = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(palette.dangerColor)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .trackHitGlass(in: Circle(), interactive: true)
                .buttonStyle(.plain)
                .accessibilityIdentifier("activeWorkout.cancel")
                .accessibilityLabel("Cancel workout")

                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.routineName ?? "Workout")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    Text(workoutStore.isRestSession ? "Active Recovery" : "\(workout.exercises.count) exercises")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }

                Spacer(minLength: 4)

                Button {
                    HapticEngine.light()
                    workoutStore.workoutDocked = true
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .trackHitGlass(in: Circle(), interactive: true)
                .buttonStyle(.plain)
                .accessibilityIdentifier("activeWorkout.minimize")
                .accessibilityLabel("Minimize workout")

                Button {
                    workoutStore.finishWorkout(auto: false)
                } label: {
                    Text(workoutStore.isRestSession ? "Log Rest" : "Finish")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                }
                .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                .frame(minHeight: 44)
                .accessibilityIdentifier("activeWorkout.finish")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Telemetry HUD

    private func telemetryHUD(palette: ResolvedPalette, isDark: Bool) -> some View {
        let inSet = workoutStore.playingSet != nil
        let resting = workoutStore.isResting
        let restOver = resting && workoutStore.restRemaining == 0

        let phaseColor: Color = inSet
            ? Color(hex: "#FF453A")
            : (restOver ? Color(hex: "#32D74B") : (resting ? Color(hex: "#389EFF") : palette.accentColor))

        return TrackHitGlassGroup(spacing: 10) {
            HStack(spacing: 12) {
                // Workout Elapsed Clock
                HStack(spacing: 7) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("SESSION")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .kerning(0.7)
                            .foregroundStyle(palette.textSubtleColor)
                        AnimatedStatNumber(
                            text: Calculations.formatDuration(workoutStore.workoutDuration),
                            font: TrackHitTypography.timer(size: 18),
                            color: palette.textColor
                        )
                    }
                }

                Spacer(minLength: 8)

                // Phase-reactive Right Pill
                if inSet {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(phaseColor)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("IN SET")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .kerning(0.7)
                                .foregroundStyle(phaseColor)
                            AnimatedStatNumber(
                                text: Calculations.formatDuration(workoutStore.setTimer),
                                font: TrackHitTypography.timer(size: 18),
                                color: phaseColor
                            )
                        }
                    }
                } else if resting {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .stroke(phaseColor.opacity(0.22), lineWidth: 3)
                            Circle()
                                .trim(from: 0, to: restOver ? 1 : max(0.05, 1.0 - workoutStore.restProgress))
                                .stroke(phaseColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        .frame(width: 26, height: 26)

                        VStack(alignment: .leading, spacing: 0) {
                            Text(restOver ? "GO" : "REST")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .kerning(0.7)
                                .foregroundStyle(phaseColor)
                            AnimatedStatNumber(
                                text: restOver ? "0:00" : LiveActivityLogic.formatRestClock(workoutStore.restRemaining),
                                font: TrackHitTypography.timer(size: 18),
                                color: phaseColor
                            )
                        }

                        Button {
                            workoutStore.stopRestTimer()
                        } label: {
                            Text("Skip")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.textColor)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 34)
                                .background(Capsule().fill(Color.white.opacity(isDark ? 0.16 : 0.7)))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("activeWorkout.skipRest")
                    }
                } else {
                    Text(workoutStore.isRestSession ? "RECOVERY" : "READY")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .kerning(0.8)
                        .foregroundStyle(workoutStore.isRestSession ? palette.accentColor : palette.textSubtleColor)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .trackHitGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous), tint: (inSet || resting) ? phaseColor.opacity(0.28) : nil)
        }
    }

    // MARK: - Rest Day Card

    private func restDayCard(palette: ResolvedPalette, isDark: Bool) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 36))
                .foregroundStyle(palette.accentColor)
            Text("Rest Day Session")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(palette.textColor)
            Text("Tap \"Log Rest\" to record active recovery on your consistency map, or add exercises below to start lifting.")
                .font(.subheadline)
                .foregroundStyle(palette.textMutedColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
    }

    // MARK: - Exercise Card

    private func exerciseCard(
        exercise: ActiveExercise,
        ei: Int,
        totalExercises: Int,
        proxy: ScrollViewProxy,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let isExpanded = expandedIds.contains(exercise.id)
        let prev = Calculations.getPreviousPerformance(
            exerciseId: exercise.id,
            history: workoutStore.shownHistory,
            currentUnit: workoutStore.unit
        )

        return VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(exercise.name)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                        let doneCount = exercise.sets.filter(\.isCompleted).count
                        Text("\(doneCount)/\(exercise.sets.count) sets")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(palette.textMutedColor)
                    }
                }

                Spacer(minLength: 4)

                Menu {
                    if ei > 0 {
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                workoutStore.moveExercise(from: ei, to: ei - 1)
                            }
                        } label: {
                            Label("Move Up", systemImage: "arrow.up")
                        }
                    }
                    if ei < totalExercises - 1 {
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                workoutStore.moveExercise(from: ei, to: ei + 1)
                            }
                        } label: {
                            Label("Move Down", systemImage: "arrow.down")
                        }
                    }
                    Button(role: .destructive) {
                        withAnimation {
                            workoutStore.removeActiveExercise(at: ei)
                        }
                    } label: {
                        Label("Remove Exercise", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 19))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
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

            if isExpanded {
                // Previous Performance Strip
                if let prev = prev {
                    HStack(spacing: 10) {
                        prevBadge("PR", value: "\(Calculations.formatWeight(prev.allTimePR, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)", palette: palette)
                        prevBadge("LAST", value: "\(Calculations.formatWeight(prev.lastSessionHeaviest, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)", palette: palette)
                        prevBadge("EST 1RM", value: "\(Calculations.formatWeight(prev.allTime1RM, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)", palette: palette)
                    }
                }

                // Table Column Headers
                HStack(spacing: 8) {
                    Text("SET").frame(width: 38, alignment: .leading)
                    Text(workoutStore.unit.rawValue.uppercased()).frame(maxWidth: .infinity)
                    Text("REPS").frame(maxWidth: .infinity)
                    Text("LOG").frame(width: 92, alignment: .trailing)
                }
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .kerning(0.6)
                .foregroundStyle(palette.textSubtleColor)
                .padding(.top, 2)

                // Set Rows
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { si, set in
                    setRow(exerciseIndex: ei, setIndex: si, set: set, totalSets: exercise.sets.count, palette: palette, isDark: isDark)
                }

                // Exercise Footer Actions
                HStack(spacing: 10) {
                    Button {
                        HapticEngine.light()
                        workoutStore.addSetToExercise(at: ei)
                    } label: {
                        Label("New Set", systemImage: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.accentColor)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.accentSoftFillColor))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activeWorkout.addSet.\(ei)")

                    if ei + 1 < totalExercises, let nextEx = activeWorkout?.exercises[ei + 1] {
                        Button {
                            HapticEngine.selection()
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                expandedIds.remove(exercise.id)
                                expandedIds.insert(nextEx.id)
                                proxy.scrollTo("ex.\(nextEx.id)", anchor: .top)
                            }
                        } label: {
                            Label("Next Exercise", systemImage: "arrow.down.circle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(palette.textColor)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 44)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.surface2Color))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("activeWorkout.nextExercise.\(ei)")
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
    }

    private func prevBadge(_ label: String, value: String, palette: ResolvedPalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .kerning(0.6)
                .foregroundStyle(palette.textSubtleColor)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.surface2Color))
    }

    private func setRow(
        exerciseIndex ei: Int,
        setIndex si: Int,
        set: ActiveSet,
        totalSets: Int,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let isPlaying = workoutStore.playingSet?.exerciseIndex == ei && workoutStore.playingSet?.setIndex == si
        let isWeightFocused = showNumpad && numpadExerciseIndex == ei && numpadSetIndex == si && numpadField == .weight
        let isRepsFocused = showNumpad && numpadExerciseIndex == ei && numpadSetIndex == si && numpadField == .reps

        return HStack(spacing: 8) {
            // Set number + type toggle menu
            Menu {
                ForEach(SetType.allCases, id: \.self) { t in
                    Button(t.rawValue) {
                        workoutStore.updateSet(exerciseIndex: ei, setIndex: si, field: .type, value: t.rawValue)
                    }
                }
                if totalSets > 1 {
                    Divider()
                    Button(role: .destructive) {
                        workoutStore.removeSet(exerciseIndex: ei, setIndex: si)
                    } label: {
                        Label("Remove Set", systemImage: "trash")
                    }
                }
            } label: {
                VStack(spacing: 1) {
                    Text(set.type == SetType.warmup.rawValue ? "W" : "\(si + 1)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(set.isCompleted ? palette.accentColor : palette.textMutedColor)
                    if set.type != SetType.working.rawValue && set.type != SetType.warmup.rawValue {
                        Text(String(set.type.prefix(1)))
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(palette.textSubtleColor)
                    }
                }
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
            }

            // Weight Cell
            Button {
                openNumpad(ei: ei, si: si, field: .weight)
            } label: {
                Text(set.weightText.isEmpty ? "0" : set.weightText)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(set.weightText.isEmpty ? palette.textSubtleColor : palette.textColor)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.surface2Color)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isWeightFocused ? palette.accentColor : Color.clear, lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("activeWorkout.weight.\(ei).\(si)")

            // Reps Cell
            Button {
                openNumpad(ei: ei, si: si, field: .reps)
            } label: {
                Text(set.repsText.isEmpty ? "0" : set.repsText)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(set.repsText.isEmpty ? palette.textSubtleColor : palette.textColor)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.surface2Color)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isRepsFocused ? palette.accentColor : Color.clear, lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("activeWorkout.reps.\(ei).\(si)")

            // Action Controls (Play -> Cancel/Complete, or Completed Undo)
            HStack(spacing: 4) {
                if set.isCompleted {
                    Button {
                        workoutStore.uncompleteSet(exerciseIndex: ei, setIndex: si)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.textMutedColor)
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(palette.accentColor)
                        }
                        .frame(width: 92, height: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activeWorkout.complete.\(ei).\(si)")
                    .accessibilityLabel("Undo completed set \(si + 1)")
                } else if isPlaying {
                    Button {
                        workoutStore.cancelSet()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textColor)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(palette.surface3Color))
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cancel set \(si + 1)")

                    Button {
                        workoutStore.completeSet(exerciseIndex: ei, setIndex: si)
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(set.hasReps ? Color.black : palette.textSubtleColor)
                            .frame(width: 44, height: 38)
                            .background(
                                Capsule().fill(set.hasReps ? Color(hex: "#32D74B") : palette.surface3Color)
                            )
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!set.hasReps)
                    .accessibilityIdentifier("activeWorkout.complete.\(ei).\(si)")
                    .accessibilityLabel("Complete set \(si + 1)")
                } else {
                    Button {
                        workoutStore.startSet(exerciseIndex: ei, setIndex: si)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.textColor)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(palette.surface2Color))
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("activeWorkout.play.\(ei).\(si)")
                    .accessibilityLabel("Start set \(si + 1)")

                    Button {
                        workoutStore.completeSet(exerciseIndex: ei, setIndex: si)
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(set.hasReps ? palette.accentFgColor : palette.textSubtleColor)
                            .frame(width: 44, height: 38)
                            .background(
                                Capsule().fill(set.hasReps ? palette.accentColor : palette.surface2Color)
                            )
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!set.hasReps)
                    .accessibilityIdentifier("activeWorkout.complete.\(ei).\(si)")
                    .accessibilityLabel("Complete set \(si + 1)")
                }
            }
            .frame(width: 92, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    set.isCompleted
                        ? palette.accentColor.opacity(isDark ? 0.14 : 0.10)
                        : (isPlaying ? Color(hex: "#FF453A").opacity(0.10) : Color.clear)
                )
        )
    }

    private func openNumpad(ei: Int, si: Int, field: NumpadField) {
        HapticEngine.selection()
        numpadExerciseIndex = ei
        numpadSetIndex = si
        numpadField = field
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            showNumpad = true
        }
    }
}
