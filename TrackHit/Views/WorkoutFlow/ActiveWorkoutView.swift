import SwiftUI
import TrackHitCore

struct ActiveWorkoutView: View {
    @Environment(ThemeStore.self) private var themeStore
    @Environment(WorkoutStore.self) private var workoutStore

    @State private var expandedIds = Set<String>()
    @State private var showSearch = false
    @State private var showCancelConfirm = false
    @State private var showDial = false
    @State private var dialExerciseIndex = 0
    @State private var dialSetIndex = 0
    @State private var dialField: DialField = .weight
    @State private var hasInitializedExpanded = false
    @State private var reorderState = ExerciseReorderState()
    @State private var isReorderMode = false
    @State private var savedExpandedBeforeReorder = Set<String>()

    private var activeWorkout: ActiveWorkoutState? {
        workoutStore.activeWorkout
    }

    var body: some View {
        let palette = themeStore.palette
        let isDark = themeStore.isDark
        let unit = workoutStore.unit
        let historyIndex = workoutStore.exerciseHistoryIndex
        let playingSet = workoutStore.playingSet

        ZStack {
            AmbientBackdrop(palette: palette, isDark: isDark)

            if let workout = activeWorkout {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            if workout.exercises.isEmpty {
                                ActiveRestDayCardView(palette: palette, isDark: isDark)
                            } else {
                                if workout.exercises.count > 1 {
                                    HStack(spacing: 8) {
                                        Text("EXERCISES (\(workout.exercises.count))")
                                            .font(TrackHitTypography.label())
                                            .kerning(1.0)
                                            .foregroundStyle(palette.textSubtleColor)
                                            .accessibilityAddTraits(.isHeader)
                                        Spacer()
                                        ExerciseReorderTogglePill(
                                            isReorderMode: isReorderMode,
                                            palette: palette,
                                            isDark: isDark,
                                            action: toggleReorderMode
                                        )
                                    }
                                    .padding(.horizontal, 2)
                                }

                                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { ei, exercise in
                                    let playingIdx: Int? = (playingSet?.exerciseIndex == ei) ? playingSet?.setIndex : nil
                                    let focusedDial: (setIndex: Int, field: DialField)? = (showDial && dialExerciseIndex == ei)
                                        ? (dialSetIndex, dialField)
                                        : nil

                                    ActiveExerciseCardView(
                                        exercise: exercise,
                                        ei: ei,
                                        totalExercises: workout.exercises.count,
                                        isExpanded: expandedIds.contains(exercise.id),
                                        isDragging: reorderState.isDragging(exercise.id),
                                        isReorderMode: isReorderMode,
                                        historySnapshot: historyIndex[exercise.id],
                                        focusedDial: focusedDial,
                                        playingSetIndex: playingIdx,
                                        unit: unit,
                                        palette: palette,
                                        isDark: isDark,
                                        onToggleExpanded: {
                                            HapticEngine.selection()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                                if expandedIds.contains(exercise.id) {
                                                    expandedIds.remove(exercise.id)
                                                } else {
                                                    expandedIds.insert(exercise.id)
                                                    if isReorderMode {
                                                        isReorderMode = false
                                                    }
                                                }
                                            }
                                        },
                                        onDragBegan: {
                                            if showDial {
                                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                                    showDial = false
                                                }
                                            }
                                            reorderState.beginDrag(id: exercise.id)
                                        },
                                        onDragChanged: { delta in
                                            reorderState.updateDrag(
                                                totalDeltaY: delta,
                                                orderedIds: workoutStore.activeWorkout?.exercises.map(\.id) ?? [],
                                                spacing: 14
                                            ) { from, to in
                                                handleExerciseMove(from: from, to: to)
                                            }
                                        },
                                        onDragEnded: {
                                            reorderState.endDrag { finishedId in
                                                reorderState.clearSettlingIfMatches(finishedId)
                                            }
                                        },
                                        onMoveUp: ei > 0 ? {
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                                handleExerciseMove(from: ei, to: ei - 1)
                                            }
                                        } : nil,
                                        onMoveDown: ei < workout.exercises.count - 1 ? {
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                                handleExerciseMove(from: ei, to: ei + 1)
                                            }
                                        } : nil,
                                        onRemoveExercise: {
                                            withAnimation {
                                                workoutStore.removeActiveExercise(at: ei)
                                                expandedIds.remove(exercise.id)
                                                savedExpandedBeforeReorder.remove(exercise.id)
                                                if (workoutStore.activeWorkout?.exercises.count ?? 0) <= 1 && isReorderMode {
                                                    isReorderMode = false
                                                }
                                                if showDial {
                                                    if dialExerciseIndex == ei {
                                                        showDial = false
                                                    } else if dialExerciseIndex > ei {
                                                        dialExerciseIndex = max(0, dialExerciseIndex - 1)
                                                    }
                                                }
                                            }
                                        },
                                        onAddSet: {
                                            HapticEngine.light()
                                            workoutStore.addSetToExercise(at: ei)
                                        },
                                        onOpenDial: { si, field in
                                            openDial(exerciseId: exercise.id, ei: ei, si: si, field: field, proxy: proxy)
                                        },
                                        onSetTypeChange: { si, rawType in
                                            HapticEngine.selection()
                                            workoutStore.updateSet(exerciseIndex: ei, setIndex: si, field: .type, value: rawType)
                                        },
                                        onStartSet: { si in
                                            workoutStore.startSet(exerciseIndex: ei, setIndex: si)
                                        },
                                        onRemoveSet: { si in
                                            HapticEngine.warning()
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                                workoutStore.removeSet(exerciseIndex: ei, setIndex: si)
                                                reconcileDialAfterSetRemoval(exerciseIndex: ei, removedSetIndex: si)
                                            }
                                        },
                                        onToggleComplete: { si, currentlyCompleted in
                                            if currentlyCompleted {
                                                workoutStore.uncompleteSet(exerciseIndex: ei, setIndex: si)
                                            } else {
                                                workoutStore.completeSet(exerciseIndex: ei, setIndex: si)
                                            }
                                        }
                                    )
                                    .trackHitDraggableExerciseCard(
                                        id: exercise.id,
                                        state: reorderState,
                                        cornerRadius: 22,
                                        accentColor: palette.accentColor,
                                        isDark: isDark
                                    ) { newHeight in
                                        reorderState.recordHeight(newHeight, for: exercise.id)
                                    }
                                    .id("ex.\(exercise.id)")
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
                            .accessibilityIdentifier("activeWorkout.addExercise")
                            .padding(.top, 4)

                            Button {
                                showDial = false
                                workoutStore.finishWorkout(auto: false)
                            } label: {
                                Text(workoutStore.isRestSession ? "Log Rest Day" : "Finish Workout")
                                    .font(TrackHitTypography.ui(size: 16, weight: .bold))
                                    .foregroundStyle(palette.accentFgColor)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                            }
                            .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                            .buttonBorderShape(.roundedRectangle(radius: 18))
                            .padding(.top, 2)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, showDial ? 460 : 120)
                    }
                    .scrollIndicators(.hidden)
                    .trackHitHideHardTopEdge()
                    .trackHitSafeAreaBar(edge: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            VStack(spacing: 8) {
                                topGlassBar(workout: workout, palette: palette, isDark: isDark)
                                // Isolated 1Hz clock observer — ticks re-render ONLY this 56pt HUD!
                                WorkoutTelemetryHUDView(
                                    workout: workout,
                                    palette: palette,
                                    isDark: isDark
                                )
                                .padding(.horizontal, 16)
                            }
                            .padding(.bottom, 8)
                            .background {
                                if #unavailable(iOS 26.0) {
                                    palette.backgroundColor
                                        .ignoresSafeArea(edges: .top)
                                }
                            }

                            if #unavailable(iOS 26.0) {
                                LinearGradient(
                                    colors: [
                                        palette.backgroundColor,
                                        palette.backgroundColor.opacity(0.65),
                                        palette.backgroundColor.opacity(0.0),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 24)
                                .allowsHitTesting(false)
                            }
                        }
                    }
                    .trackHitSoftBottomEdge()
                }
                .sheet(isPresented: $showDial) {
                    if let exs = activeWorkout?.exercises, dialExerciseIndex < exs.count {
                        let currentEx = exs[dialExerciseIndex]
                        let prevSets = historyIndex[currentEx.id]?.previousSets ?? []
                        let matchedPrev: WorkoutSet? = dialSetIndex < prevSets.count ? prevSets[dialSetIndex] : prevSets.last

                        TactilePlateDialSheet(
                            isPresented: $showDial,
                            sets: currentEx.sets,
                            activeSetIndex: $dialSetIndex,
                            activeField: $dialField,
                            exerciseName: currentEx.name,
                            unit: unit,
                            palette: palette,
                            isDark: isDark,
                            isSoundEnabled: workoutStore.plateSoundEnabled,
                            previousWeight: matchedPrev?.weight,
                            previousReps: matchedPrev?.reps,
                            showLogSetCTA: true,
                            onToggleSound: {
                                workoutStore.setPlateSoundEnabled(!workoutStore.plateSoundEnabled)
                            },
                            onMutate: { setIdx, field, value in
                                workoutStore.updateSet(
                                    exerciseIndex: dialExerciseIndex,
                                    setIndex: setIdx,
                                    field: field == .weight ? .weight : .reps,
                                    value: value
                                )
                            },
                            onLogSet: { setIdx in
                                workoutStore.completeSet(exerciseIndex: dialExerciseIndex, setIndex: setIdx)
                            },
                            onAddSet: {
                                workoutStore.addSetToExercise(at: dialExerciseIndex)
                            },
                            onRemoveSet: { setIdx in
                                workoutStore.removeSet(exerciseIndex: dialExerciseIndex, setIndex: setIdx)
                                reconcileDialAfterSetRemoval(exerciseIndex: dialExerciseIndex, removedSetIndex: setIdx)
                            }
                        )
                        .preferredColorScheme(themeStore.colorScheme)
                    }
                }
            }

            if !showDial {
                ScrollEdgeFadeOverlay(edge: .bottom, color: palette.backgroundColor, height: 64)
            }

            if let pr = workoutStore.prEvent {
                PRCelebrationOverlay(event: pr) {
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
        .alert(
            "Cancel Workout?",
            isPresented: $showCancelConfirm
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
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.dangerColor)
                        .frame(width: 44, height: 44)
                        .contentShape(.circle)
                }
                .trackHitGlass(in: Circle(), interactive: true)
                .buttonStyle(.plain)
                .accessibilityIdentifier("activeWorkout.cancel")
                .accessibilityLabel("Cancel workout")

                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.routineName ?? "Workout")
                        .font(TrackHitTypography.cardTitle(size: 18))
                        .kerning(-0.2)
                        .foregroundStyle(palette.textColor)
                        .lineLimit(1)
                    if workoutStore.isRestSession {
                        Text("Active Recovery")
                            .font(TrackHitTypography.ui(size: 11, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    } else {
                        Text("^[\(workout.exercises.count) exercise](inflect: true)")
                            .font(TrackHitTypography.ui(size: 11, weight: .medium))
                            .foregroundStyle(palette.textMutedColor)
                    }
                }

                Spacer(minLength: 4)

                Button {
                    HapticEngine.light()
                    workoutStore.workoutDocked = true
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .frame(width: 44, height: 44)
                        .contentShape(.circle)
                }
                .trackHitGlass(in: Circle(), interactive: true)
                .buttonStyle(.plain)
                .accessibilityIdentifier("activeWorkout.minimize")
                .accessibilityLabel("Minimize workout")

                Button {
                    workoutStore.finishWorkout(auto: false)
                } label: {
                    Text(workoutStore.isRestSession ? "Log Rest" : "Finish")
                        .font(TrackHitTypography.ui(size: 14, weight: .bold))
                        .foregroundStyle(palette.accentFgColor)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                }
                .trackHitGlassButton(prominent: true, tint: palette.accentColor)
                .frame(minHeight: 44)
                .accessibilityIdentifier("activeWorkout.finish")
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
        }
    }

    private func reconcileDialAfterSetRemoval(exerciseIndex ei: Int, removedSetIndex si: Int) {
        guard showDial, dialExerciseIndex == ei else { return }
        guard let exercises = workoutStore.activeWorkout?.exercises,
              dialExerciseIndex < exercises.count else {
            showDial = false
            return
        }
        let count = exercises[dialExerciseIndex].sets.count
        if count == 0 {
            showDial = false
        } else if si < dialSetIndex {
            dialSetIndex = max(0, dialSetIndex - 1)
        } else if dialSetIndex >= count {
            dialSetIndex = max(0, count - 1)
        }
    }

    private func openDial(exerciseId: String, ei: Int, si: Int, field: DialField, proxy: ScrollViewProxy) {
        HapticEngine.selection()
        dialExerciseIndex = ei
        dialSetIndex = si
        dialField = field
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            showDial = true
            proxy.scrollTo("set.\(exerciseId).\(si)", anchor: .top)
        }
    }

    private func handleExerciseMove(from source: Int, to destination: Int) {
        workoutStore.moveExercise(from: source, to: destination)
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
        let validIds = Set((workoutStore.activeWorkout?.exercises ?? []).map(\.id))
        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
            if isReorderMode {
                expandedIds = savedExpandedBeforeReorder.intersection(validIds)
                isReorderMode = false
            } else {
                savedExpandedBeforeReorder = expandedIds
                expandedIds.removeAll()
                isReorderMode = true
            }
        }
    }
}

// MARK: - Rest Day Card

private struct ActiveRestDayCardView: View {
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 36))
                .foregroundStyle(palette.accentColor)
                .accessibilityHidden(true)
            Text("Rest Day Session")
                .font(TrackHitTypography.cardTitle(size: 22))
                .foregroundStyle(palette.textColor)
            Text("Tap \"Log Rest\" to record active recovery on your consistency map, or add exercises below to start lifting.")
                .font(TrackHitTypography.ui(size: 15))
                .foregroundStyle(palette.textMutedColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
    }
}

// MARK: - Isolated 1Hz Sticky Telemetry HUD (Re-renders ONLY this compact bar on clock ticks)

private struct WorkoutTelemetryHUDView: View {
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let workout: ActiveWorkoutState
    let palette: ResolvedPalette
    let isDark: Bool

    @Namespace private var hudGlassNamespace

    private func sessionMetrics() -> (completedSets: Int, totalSets: Int, volume: Double) {
        var done = 0
        var total = 0
        var volume = 0.0
        for ex in workout.exercises {
            for s in ex.sets {
                total += 1
                if s.isCompleted {
                    done += 1
                    if s.type != SetType.warmup.rawValue {
                        volume += s.weightValue * s.repsValue
                    }
                }
            }
        }
        return (done, total, volume)
    }

    private func formatCompactVolume(_ value: Double) -> String {
        if value >= 100_000 {
            return value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
        }
        return Int(value.rounded()).formatted(.number)
    }

    var body: some View {
        let clock = workoutStore.clock
        let inSet = workoutStore.playingSet != nil
        let resting = workoutStore.isResting
        let restRemaining = resting ? max(0, workoutStore.activeRestTargetSec - clock.restTimer) : 0
        let restProgress: Double = {
            let target = workoutStore.activeRestTargetSec
            guard target > 0 else { return 0 }
            return min(1.0, max(0.0, Double(clock.restTimer) / Double(target)))
        }()
        let restOver = resting && restRemaining == 0
        let metrics = sessionMetrics()
        let progressRatio: Double = metrics.totalSets > 0
            ? Double(metrics.completedSets) / Double(metrics.totalSets)
            : 0

        let phaseColor: Color = inSet
            ? Color(hex: "#FF453A")
            : (restOver ? Color(red: 0.13, green: 0.72, blue: 0.42) : (resting ? Color(hex: "#389EFF") : palette.accentColor))

        let nextIncomplete = (!inSet && !resting) ? LiveActivityLogic.findNextIncompleteSet(in: workout) : nil

        VStack(spacing: 0) {
            TrackHitGlassGroup(spacing: 6) {
                if inSet, let playing = workoutStore.playingSet {
                    // LIVE IN-SET MODE
                    HStack(spacing: 10) {
                        Circle()
                            .fill(phaseColor)
                            .frame(width: 8, height: 8)
                            .shadow(color: phaseColor.opacity(0.75), radius: 5)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 1) {
                            Text("IN SET · S\(playing.setIndex + 1)")
                                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                .kerning(0.8)
                                .foregroundStyle(phaseColor)
                            AnimatedStatNumber(
                                text: Calculations.formatDuration(clock.setTimer),
                                font: TrackHitTypography.timer(size: 19),
                                color: palette.textColor
                            )
                        }

                        Spacer(minLength: 6)

                        Button {
                            workoutStore.cancelSet()
                        } label: {
                            Text("Stop")
                                .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                .foregroundStyle(palette.textMutedColor)
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .trackHitGlass(in: Capsule(), interactive: true)
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .trackHitGlassID("hud.secondary", in: hudGlassNamespace)
                        .accessibilityIdentifier("workout.hud.cancelSet")

                        Button {
                            workoutStore.completeSet(exerciseIndex: playing.exerciseIndex, setIndex: playing.setIndex)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark")
                                    .font(.caption2.weight(.bold))
                                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                                    .accessibilityHidden(true)
                                Text("Complete")
                                    .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .background(Color(red: 0.13, green: 0.72, blue: 0.42), in: .capsule)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .trackHitGlassID("hud.primary", in: hudGlassNamespace)
                        .accessibilityIdentifier("workout.hud.completeSet")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                } else if resting {
                    // LIVE REST MODE with -15s / +15s / Skip
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .stroke(phaseColor.opacity(0.24), lineWidth: 3)
                            Circle()
                                .trim(from: 0, to: restOver ? 1 : max(0.04, 1.0 - restProgress))
                                .stroke(phaseColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .animation(.linear(duration: 0.4), value: restProgress)
                            if restOver {
                                Image(systemName: "bolt.fill")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(phaseColor)
                                    .symbolEffect(.pulse, value: reduceMotion ? false : restOver)
                            }
                        }
                        .frame(width: 26, height: 26)
                        .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 0) {
                            Text(restOver ? "GO" : "REST")
                                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                                .kerning(0.8)
                                .foregroundStyle(phaseColor)
                            AnimatedStatNumber(
                                text: restOver ? "0:00" : LiveActivityLogic.formatRestClock(restRemaining),
                                font: TrackHitTypography.timer(size: 18),
                                color: palette.textColor
                            )
                        }

                        Spacer(minLength: 4)

                        HStack(spacing: 4) {
                            Button {
                                workoutStore.adjustRestTimer(deltaSeconds: -15)
                            } label: {
                                Text("-15s")
                                    .font(TrackHitTypography.ui(size: 11, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.textColor)
                                    .padding(.horizontal, 10)
                                    .frame(height: 32)
                                    .trackHitGlass(in: Capsule(), interactive: true)
                                    .frame(minHeight: 44)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .trackHitGlassID("hud.restMinus", in: hudGlassNamespace)
                            .accessibilityIdentifier("workout.rest.minus15")
                            .accessibilityLabel("Subtract 15 seconds from rest")

                            Button {
                                workoutStore.adjustRestTimer(deltaSeconds: 15)
                            } label: {
                                Text("+15s")
                                    .font(TrackHitTypography.ui(size: 11, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(palette.textColor)
                                    .padding(.horizontal, 10)
                                    .frame(height: 32)
                                    .trackHitGlass(in: Capsule(), interactive: true)
                                    .frame(minHeight: 44)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .trackHitGlassID("hud.secondary", in: hudGlassNamespace)
                            .accessibilityIdentifier("workout.rest.plus15")
                            .accessibilityLabel("Add 15 seconds to rest")

                            Button {
                                workoutStore.stopRestTimer()
                            } label: {
                                Text("Skip")
                                    .font(TrackHitTypography.ui(size: 11, weight: .bold))
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, 11)
                                    .frame(height: 32)
                                    .background(phaseColor, in: .capsule)
                                    .frame(minHeight: 44)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .trackHitGlassID("hud.primary", in: hudGlassNamespace)
                            .accessibilityIdentifier("workout.rest.skip")
                            .accessibilityLabel("Skip rest timer")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                } else {
                    // ACTIVE SESSION TELEMETRY + START SET PILL
                    HStack(spacing: 10) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 10) {
                                hudMetric(
                                    label: "TIME",
                                    value: Calculations.formatDuration(clock.workoutDuration)
                                )

                                if !workoutStore.isRestSession {
                                    Rectangle()
                                        .fill(palette.borderColor.opacity(0.6))
                                        .frame(width: 0.75, height: 24)

                                    hudMetric(
                                        label: "VOL",
                                        value: formatCompactVolume(metrics.volume)
                                    )

                                    Rectangle()
                                        .fill(palette.borderColor.opacity(0.6))
                                        .frame(width: 0.75, height: 24)

                                    hudMetric(
                                        label: "SETS",
                                        value: "\(metrics.completedSets)/\(metrics.totalSets)"
                                    )
                                }
                            }

                            HStack(spacing: 8) {
                                hudMetric(
                                    label: "TIME",
                                    value: Calculations.formatDuration(clock.workoutDuration)
                                )
                                if !workoutStore.isRestSession {
                                    Rectangle()
                                        .fill(palette.borderColor.opacity(0.6))
                                        .frame(width: 0.75, height: 22)
                                    hudMetric(
                                        label: "SETS",
                                        value: "\(metrics.completedSets)/\(metrics.totalSets)"
                                    )
                                }
                            }
                        }

                        Spacer(minLength: 4)

                        if let next = nextIncomplete {
                            Button {
                                workoutStore.startSet(exerciseIndex: next.exerciseIndex, setIndex: next.setIndex)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "play.fill")
                                        .font(.caption2.weight(.bold))
                                        .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                                        .accessibilityHidden(true)
                                    Text("Start")
                                        .font(TrackHitTypography.ui(size: 12, weight: .bold))
                                        .lineLimit(1)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(palette.accentFgColor)
                                .padding(.horizontal, 13)
                                .frame(height: 32)
                                .background(palette.accentColor, in: .capsule)
                                .frame(minHeight: 44)
                                .contentShape(.rect)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .buttonStyle(PressScaleButtonStyle())
                            .trackHitGlassID("hud.primary", in: hudGlassNamespace)
                            .accessibilityIdentifier("workout.hud.startSet")
                            .accessibilityLabel("Start \(next.setLabel)")
                        } else if workoutStore.isRestSession {
                            Text("RECOVERY")
                                .font(TrackHitTypography.ui(size: 10, weight: .bold))
                                .kerning(0.9)
                                .foregroundStyle(palette.accentColor)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: inSet)
            .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: resting)

            // Sleek hairline progress bar along HUD bottom edge
            if !workoutStore.isRestSession {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(palette.borderColor.opacity(0.35))
                        Rectangle()
                            .fill(resting ? phaseColor : palette.accentColor)
                            .frame(width: geo.size.width * (resting ? max(0.03, 1.0 - restProgress) : progressRatio))
                            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: metrics.completedSets)
                    }
                }
                .frame(height: 2.5)
                .accessibilityHidden(true)
            }
        }
        .trackHitConcentricGlass(
            fallbackRadius: 20,
            tint: (inSet || resting) ? phaseColor.opacity(0.24) : nil
        )
        .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.08), radius: 14, x: 0, y: 6)
    }

    private func hudMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(TrackHitTypography.ui(size: 8.5, weight: .bold))
                .kerning(0.6)
                .foregroundStyle(palette.textSubtleColor)
                .lineLimit(1)
            AnimatedStatNumber(
                text: value,
                font: TrackHitTypography.timer(size: 15),
                color: palette.textColor
            )
        }
    }
}

// MARK: - Standalone Exercise Card View (O(1) Precomputed History Snapshot — Zero Per-Tick Work)

private struct ActiveExerciseCardView: View {
    let exercise: ActiveExercise
    let ei: Int
    let totalExercises: Int
    let isExpanded: Bool
    let isDragging: Bool
    let isReorderMode: Bool
    let historySnapshot: ExerciseHistorySnapshot?
    let focusedDial: (setIndex: Int, field: DialField)?
    let playingSetIndex: Int?
    let unit: WeightUnit
    let palette: ResolvedPalette
    let isDark: Bool

    let onToggleExpanded: () -> Void
    let onDragBegan: () -> Void
    let onDragChanged: (CGFloat) -> Void
    let onDragEnded: () -> Void
    let onMoveUp: (() -> Void)?
    let onMoveDown: (() -> Void)?
    let onRemoveExercise: () -> Void
    let onAddSet: () -> Void
    let onOpenDial: (Int, DialField) -> Void
    let onSetTypeChange: (Int, String) -> Void
    let onStartSet: (Int) -> Void
    let onRemoveSet: (Int) -> Void
    let onToggleComplete: (Int, Bool) -> Void

    private let completedEmerald = Color(red: 0.13, green: 0.72, blue: 0.42)

    var body: some View {
        let prev = historySnapshot?.performance
        let prevSets = historySnapshot?.previousSets ?? []
        let doneCount = exercise.sets.count(where: \.isCompleted)

        VStack(alignment: .leading, spacing: 11) {
            // Header
            HStack(alignment: .center, spacing: 4) {
                if totalExercises > 1 {
                    ExerciseDragHandle(
                        isDragging: isDragging,
                        isHighlighted: isReorderMode,
                        palette: palette,
                        onDragBegan: onDragBegan,
                        onDragChanged: onDragChanged,
                        onDragEnded: onDragEnded,
                        onMoveUp: onMoveUp,
                        onMoveDown: onMoveDown
                    )
                }

                Button(action: onToggleExpanded) {
                    HStack(alignment: .center, spacing: 8) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(exercise.name)
                                .font(TrackHitTypography.cardTitle(size: 18))
                                .kerning(-0.2)
                                .foregroundStyle(palette.textColor)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)

                            HStack(spacing: 8) {
                                MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                                Text("\(doneCount)/\(exercise.sets.count) sets")
                                    .font(TrackHitTypography.ui(size: 12, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(doneCount == exercise.sets.count && doneCount > 0 ? completedEmerald : palette.textMutedColor)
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
                    Button(role: .destructive, action: onRemoveExercise) {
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
                // Compact Single-Line Previous Performance Ribbon
                if let prev {
                    HStack(spacing: 12) {
                        if prev.isBodyweightOnly {
                            compactPrevToken("PR", "\(Calculations.formatReps(prev.allTimeBestReps)) reps", accent: true)
                            Text("·")
                                .foregroundStyle(palette.borderStrongColor)
                            compactPrevToken("LAST", "\(Calculations.formatReps(prev.lastSessionBestReps)) reps", accent: false)
                            Text("·")
                                .foregroundStyle(palette.borderStrongColor)
                            compactPrevToken("TOTAL", "\(Calculations.formatReps(prev.lastSessionTotalReps))", accent: false)
                        } else {
                            compactPrevToken("PR", "\(Calculations.formatWeight(prev.allTimePR, unit: unit)) \(unit.rawValue)", accent: true)
                            Text("·")
                                .foregroundStyle(palette.borderStrongColor)
                            compactPrevToken("LAST", "\(Calculations.formatWeight(prev.lastSessionHeaviest, unit: unit))", accent: false)
                            Text("·")
                                .foregroundStyle(palette.borderStrongColor)
                            compactPrevToken("1RM", "\(Calculations.formatWeight(prev.allTime1RM, unit: unit))", accent: false)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.surface2Color.opacity(isDark ? 0.72 : 0.85), in: .rect(cornerRadius: 10))
                }

                // Gold-Standard 5-Column Set Table Headers: SET | PREV | LBS | REPS | ✓
                HStack(spacing: 6) {
                    Text("SET").frame(width: 40, alignment: .center)
                    Text("PREV").frame(width: 60, alignment: .center)
                    Text(unit.rawValue.uppercased()).frame(maxWidth: .infinity)
                    Text("REPS").frame(maxWidth: .infinity)
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 44, alignment: .center)
                        .accessibilityLabel("Done")
                }
                .font(TrackHitTypography.ui(size: 10, weight: .bold))
                .kerning(0.6)
                .foregroundStyle(palette.textSubtleColor)
                .padding(.top, 2)

                // Set Rows
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { si, set in
                    let prevSet = si < prevSets.count ? prevSets[si] : nil
                    ActiveSetRowView(
                        ei: ei,
                        si: si,
                        set: set,
                        previousSet: prevSet,
                        isPlaying: playingSetIndex == si,
                        isWeightFocused: focusedDial?.setIndex == si && focusedDial?.field == .weight,
                        isRepsFocused: focusedDial?.setIndex == si && focusedDial?.field == .reps,
                        unit: unit,
                        palette: palette,
                        isDark: isDark,
                        onOpenDial: onOpenDial,
                        onSetTypeChange: onSetTypeChange,
                        onStartSet: onStartSet,
                        onRemoveSet: onRemoveSet,
                        onToggleComplete: onToggleComplete
                    )
                    .id("set.\(exercise.id).\(si)")
                }

                // Single Clean Add Set Action
                Button(action: onAddSet) {
                    Label("Add Set", systemImage: "plus")
                        .font(TrackHitTypography.ui(size: 13, weight: .bold))
                        .foregroundStyle(palette.accentColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(palette.accentSoftFillColor, in: .rect(cornerRadius: 12))
                        .contentShape(.rect)
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.98))
                .accessibilityIdentifier("activeWorkout.addSet.\(ei)")
                .padding(.top, 2)
            }
        }
        .padding(16)
        .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 22)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workout.exercise.\(ei)")
    }

    private func compactPrevToken(_ label: String, _ value: String, accent: Bool) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(TrackHitTypography.ui(size: 9, weight: .bold))
                .kerning(0.5)
                .foregroundStyle(palette.textSubtleColor)
            Text(value)
                .font(TrackHitTypography.ui(size: 11.5, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(accent ? palette.accentColor : palette.textColor)
        }
    }
}

private struct ActiveSetRowView: View {
    let ei: Int
    let si: Int
    let set: ActiveSet
    let previousSet: WorkoutSet?
    let isPlaying: Bool
    let isWeightFocused: Bool
    let isRepsFocused: Bool
    let unit: WeightUnit
    let palette: ResolvedPalette
    let isDark: Bool

    let onOpenDial: (Int, DialField) -> Void
    let onSetTypeChange: (Int, String) -> Void
    let onStartSet: (Int) -> Void
    let onRemoveSet: (Int) -> Void
    let onToggleComplete: (Int, Bool) -> Void

    private let completedEmerald = Color(red: 0.13, green: 0.72, blue: 0.42)

    var body: some View {
        let badge = setTypeBadge
        let prevText: String = {
            guard let ps = previousSet, (ps.weight > 0 || ps.reps > 0) else { return "—" }
            let rStr = Calculations.formatReps(ps.reps)
            if ps.weight <= 0 {
                return "BW×\(rStr)"
            }
            let wStr = Calculations.formatWeight(ps.weight, unit: unit)
            return "\(wStr)×\(rStr)"
        }()
        let isBodyweightSet = set.weightText.isEmpty || set.weightValue <= 0

        HStack(spacing: 6) {
            // Tappable Set Type Badge (1 / W / D / F)
            Menu {
                ForEach(SetType.allCases, id: \.self) { t in
                    Button {
                        onSetTypeChange(si, t.rawValue)
                    } label: {
                        if set.type == t.rawValue {
                            Label(t.rawValue, systemImage: "checkmark")
                        } else {
                            Text(t.rawValue)
                        }
                    }
                }
                if !set.isCompleted {
                    Divider()
                    Button {
                        onStartSet(si)
                    } label: {
                        Label("Start Set Timer", systemImage: "play.fill")
                    }
                }
                Divider()
                Button(role: .destructive) {
                    onRemoveSet(si)
                } label: {
                    Label("Delete Set", systemImage: "trash")
                }
            } label: {
                Text(badge.label)
                    .font(TrackHitTypography.ui(size: 13, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(badge.foreground)
                    .frame(width: 30, height: 30)
                    .background(badge.background, in: .rect(cornerRadius: 9))
                    .frame(width: 40, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Set \(si + 1) type \(set.type)")

            // Inline PREV Column
            Text(prevText)
                .font(TrackHitTypography.ui(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(palette.textSubtleColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: 60, alignment: .center)

            // Weight Cell
            Button {
                onOpenDial(si, .weight)
            } label: {
                Text(isBodyweightSet ? "BW" : set.weightText)
                    .font(TrackHitTypography.ui(size: isBodyweightSet ? 13 : 16, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(isBodyweightSet ? palette.textSubtleColor : palette.textColor)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        isWeightFocused ? palette.accentColor.opacity(isDark ? 0.18 : 0.15) : palette.surface2Color,
                        in: .rect(cornerRadius: 11)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                isWeightFocused ? palette.accentColor : palette.borderColor.opacity(isDark ? 0.35 : 0.78),
                                lineWidth: isWeightFocused ? 1.6 : (isDark ? 0.5 : 0.85)
                            )
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workout.set.weight.\(ei).\(si)")
            .accessibilityLabel(isBodyweightSet ? "Set \(si + 1) weight, bodyweight" : "Set \(si + 1) weight, \(set.weightText) \(unit.rawValue)")

            // Reps Cell
            Button {
                onOpenDial(si, .reps)
            } label: {
                Text(set.repsText.isEmpty ? "0" : set.repsText)
                    .font(TrackHitTypography.ui(size: 16, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(set.repsText.isEmpty ? palette.textSubtleColor : palette.textColor)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        isRepsFocused ? palette.accentColor.opacity(isDark ? 0.18 : 0.15) : palette.surface2Color,
                        in: .rect(cornerRadius: 11)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                isRepsFocused ? palette.accentColor : palette.borderColor.opacity(isDark ? 0.35 : 0.78),
                                lineWidth: isRepsFocused ? 1.6 : (isDark ? 0.5 : 0.85)
                            )
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workout.set.reps.\(ei).\(si)")
            .accessibilityLabel("Set \(si + 1) reps, \(set.repsText.isEmpty ? "0" : set.repsText)")

            // Complete Toggle
            Button {
                onToggleComplete(si, set.isCompleted)
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(
                        set.isCompleted
                            ? Color.white
                            : (set.hasReps ? palette.textMutedColor : palette.textSubtleColor.opacity(0.55))
                    )
                    .symbolEffect(.bounce, value: set.isCompleted)
                    .frame(width: 40, height: 36)
                    .background(
                        set.isCompleted
                            ? completedEmerald
                            : (isDark ? Color.white.opacity(0.05) : palette.surface2Color.opacity(0.92)),
                        in: .rect(cornerRadius: 11)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                set.isCompleted
                                    ? Color.clear
                                    : (set.hasReps ? palette.borderStrongColor.opacity(isDark ? 0.8 : 0.95) : palette.borderColor.opacity(isDark ? 0.45 : 0.75)),
                                lineWidth: 1.0
                            )
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle(scale: 0.90))
            .disabled(!set.isCompleted && !set.hasReps)
            .accessibilityIdentifier("workout.set.complete.\(ei).\(si)")
            .accessibilityLabel(set.isCompleted ? "Undo completed set \(si + 1)" : "Complete set \(si + 1)")
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(
            set.isCompleted
                ? completedEmerald.opacity(isDark ? 0.12 : 0.15)
                : (isPlaying ? Color(hex: "#FF453A").opacity(0.12) : Color.clear),
            in: .rect(cornerRadius: 12)
        )
        .contextMenu {
            Button(role: .destructive) {
                onRemoveSet(si)
            } label: {
                Label("Delete Set", systemImage: "trash")
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: set.isCompleted)
        .accessibilityElement(children: .contain)
    }

    private var setTypeBadge: (label: String, foreground: Color, background: Color) {
        switch set.type {
        case SetType.warmup.rawValue:
            return ("W", Color(hex: "#E5A032"), Color(hex: "#E5A032").opacity(0.16))
        case SetType.drop.rawValue:
            return ("D", Color(hex: "#A87CE0"), Color(hex: "#A87CE0").opacity(0.16))
        case SetType.failure.rawValue:
            return ("F", palette.dangerColor, palette.dangerColor.opacity(0.16))
        default:
            return (
                "\(si + 1)",
                set.isCompleted ? completedEmerald : palette.textMutedColor,
                set.isCompleted ? completedEmerald.opacity(0.16) : palette.surface2Color
            )
        }
    }
}
