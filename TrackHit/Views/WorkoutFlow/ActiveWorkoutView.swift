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

    private var activeWorkout: ActiveWorkoutState? {
        workoutStore.activeWorkout
    }

    private var dialSetsBinding: Binding<[ActiveSet]> {
        Binding(
            get: {
                guard let exs = workoutStore.activeWorkout?.exercises,
                      dialExerciseIndex >= 0, dialExerciseIndex < exs.count else { return [] }
                return exs[dialExerciseIndex].sets
            },
            set: { _ in }
        )
    }

    private func sessionMetrics(for workout: ActiveWorkoutState) -> (completedSets: Int, totalSets: Int, volume: Double) {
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
            return String(format: "%.1fK", value / 1000.0)
        }
        let rounded = Int(value.rounded())
        return NumberFormatter.localizedString(from: NSNumber(value: rounded), number: .decimal)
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
                        .padding(.top, 10)
                        .padding(.bottom, showDial ? 360 : 120)
                    }
                    .safeAreaInset(edge: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            VStack(spacing: 8) {
                                topGlassBar(workout: workout, palette: palette, isDark: isDark)
                                stickyTelemetryHUD(workout: workout, palette: palette, isDark: isDark)
                                    .padding(.horizontal, 16)
                            }
                            .padding(.bottom, 8)
                            .background(
                                ZStack {
                                    Rectangle()
                                        .fill(.ultraThinMaterial)
                                    palette.backgroundColor.opacity(isDark ? 0.90 : 0.92)
                                }
                                .ignoresSafeArea(edges: .top)
                            )

                            LinearGradient(
                                colors: [
                                    palette.backgroundColor.opacity(isDark ? 0.90 : 0.92),
                                    palette.backgroundColor.opacity(0.0),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 14)
                            .allowsHitTesting(false)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if !showDial {
                            ScrollEdgeFadeOverlay(edge: .bottom, color: palette.backgroundColor, height: 42)
                                .ignoresSafeArea(edges: .bottom)
                        }
                    }
                }
            }

            if showDial,
               let exs = activeWorkout?.exercises,
               dialExerciseIndex < exs.count {
                let currentEx = exs[dialExerciseIndex]
                let prevSets = Calculations.getPreviousSets(
                    exerciseId: currentEx.id,
                    history: workoutStore.shownHistory,
                    currentUnit: workoutStore.unit
                )
                let matchedPrev: WorkoutSet? = dialSetIndex < prevSets.count ? prevSets[dialSetIndex] : prevSets.last

                TactilePlateDialSheet(
                    isPresented: $showDial,
                    sets: dialSetsBinding,
                    activeSetIndex: $dialSetIndex,
                    activeField: $dialField,
                    exerciseName: currentEx.name,
                    unit: workoutStore.unit,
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
                        if let count = workoutStore.activeWorkout?.exercises[dialExerciseIndex].sets.count,
                           dialSetIndex >= count {
                            dialSetIndex = max(0, count - 1)
                        }
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.dangerColor)
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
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
                    Text(workoutStore.isRestSession ? "Active Recovery" : "\(workout.exercises.count) \(workout.exercises.count == 1 ? "exercise" : "exercises")")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }

                Spacer(minLength: 4)

                Button {
                    HapticEngine.light()
                    workoutStore.workoutDocked = true
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.textColor)
                        .frame(width: 40, height: 40)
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
                .frame(minHeight: 40)
                .accessibilityIdentifier("activeWorkout.finish")
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
        }
    }

    // MARK: - Morphing Sticky Frosted Telemetry HUD

    private func stickyTelemetryHUD(workout: ActiveWorkoutState, palette: ResolvedPalette, isDark: Bool) -> some View {
        let inSet = workoutStore.playingSet != nil
        let resting = workoutStore.isResting
        let restOver = resting && workoutStore.restRemaining == 0
        let metrics = sessionMetrics(for: workout)
        let progressRatio: Double = metrics.totalSets > 0
            ? Double(metrics.completedSets) / Double(metrics.totalSets)
            : 0

        let phaseColor: Color = inSet
            ? Color(hex: "#FF453A")
            : (restOver ? Color(hex: "#32D74B") : (resting ? Color(hex: "#389EFF") : palette.accentColor))

        let nextIncomplete = LiveActivityLogic.findNextIncompleteSet(in: workout)

        return VStack(spacing: 0) {
            if inSet, let playing = workoutStore.playingSet {
                // LIVE IN-SET MODE
                HStack(spacing: 10) {
                    Circle()
                        .fill(phaseColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: phaseColor.opacity(0.75), radius: 5)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("IN SET · S\(playing.setIndex + 1)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .kerning(0.8)
                            .foregroundStyle(phaseColor)
                        AnimatedStatNumber(
                            text: Calculations.formatDuration(workoutStore.setTimer),
                            font: TrackHitTypography.timer(size: 19),
                            color: palette.textColor
                        )
                    }

                    Spacer(minLength: 6)

                    Button {
                        workoutStore.cancelSet()
                    } label: {
                        Text("Stop")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textMutedColor)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(Capsule().fill(palette.surface2Color.opacity(0.9)))
                            .frame(minHeight: 40)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("workout.hud.cancelSet")

                    Button {
                        workoutStore.completeSet(exerciseIndex: playing.exerciseIndex, setIndex: playing.setIndex)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                            Text("Complete")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 13)
                        .frame(height: 32)
                        .background(Capsule().fill(Color(red: 0.13, green: 0.72, blue: 0.42)))
                        .frame(minHeight: 40)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("workout.hud.completeSet")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            } else if resting {
                // LIVE REST MODE with -15s / +15s / Skip
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .stroke(phaseColor.opacity(0.24), lineWidth: 3)
                        Circle()
                            .trim(from: 0, to: restOver ? 1 : max(0.04, 1.0 - workoutStore.restProgress))
                            .stroke(phaseColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 0.4), value: workoutStore.restProgress)
                    }
                    .frame(width: 26, height: 26)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(restOver ? "GO" : "REST")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .kerning(0.8)
                            .foregroundStyle(phaseColor)
                        AnimatedStatNumber(
                            text: restOver ? "0:00" : LiveActivityLogic.formatRestClock(workoutStore.restRemaining),
                            font: TrackHitTypography.timer(size: 18),
                            color: palette.textColor
                        )
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 6) {
                        Button {
                            workoutStore.adjustRestTimer(deltaSeconds: -15)
                        } label: {
                            Text("-15s")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textColor)
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(Capsule().fill(Color.white.opacity(isDark ? 0.12 : 0.72)))
                                .frame(minHeight: 40)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("workout.rest.minus15")
                        .accessibilityLabel("Subtract 15 seconds from rest")

                        Button {
                            workoutStore.adjustRestTimer(deltaSeconds: 15)
                        } label: {
                            Text("+15s")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textColor)
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(Capsule().fill(Color.white.opacity(isDark ? 0.12 : 0.72)))
                                .frame(minHeight: 40)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("workout.rest.plus15")
                        .accessibilityLabel("Add 15 seconds to rest")

                        Button {
                            workoutStore.stopRestTimer()
                        } label: {
                            Text("Skip")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.accentFgColor)
                                .padding(.horizontal, 11)
                                .frame(height: 32)
                                .background(Capsule().fill(phaseColor))
                                .frame(minHeight: 40)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("workout.rest.skip")
                        .accessibilityLabel("Skip rest timer")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            } else {
                // ACTIVE SESSION TELEMETRY + START SET PILL
                HStack(spacing: 10) {
                    hudMetric(
                        label: "TIME",
                        value: Calculations.formatDuration(workoutStore.workoutDuration),
                        palette: palette
                    )

                    if !workoutStore.isRestSession {
                        Rectangle()
                            .fill(palette.borderColor.opacity(0.6))
                            .frame(width: 0.75, height: 24)

                        hudMetric(
                            label: "VOL",
                            value: formatCompactVolume(metrics.volume),
                            palette: palette
                        )

                        Rectangle()
                            .fill(palette.borderColor.opacity(0.6))
                            .frame(width: 0.75, height: 24)

                        hudMetric(
                            label: "SETS",
                            value: "\(metrics.completedSets)/\(metrics.totalSets)",
                            palette: palette
                        )
                    }

                    Spacer(minLength: 4)

                    if let next = nextIncomplete {
                        Button {
                            workoutStore.startSet(exerciseIndex: next.exerciseIndex, setIndex: next.setIndex)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Start")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(palette.accentFgColor)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .background(Capsule().fill(palette.accentColor))
                            .frame(minHeight: 40)
                            .contentShape(Capsule())
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("workout.hud.startSet")
                        .accessibilityLabel("Start \(next.setLabel)")
                    } else if workoutStore.isRestSession {
                        Text("RECOVERY")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .kerning(0.9)
                            .foregroundStyle(palette.accentColor)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }

            // Sleek hairline progress bar along HUD bottom edge
            if !workoutStore.isRestSession {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(palette.borderColor.opacity(0.35))
                        Rectangle()
                            .fill(resting ? phaseColor : palette.accentColor)
                            .frame(width: geo.size.width * (resting ? max(0.03, 1.0 - workoutStore.restProgress) : progressRatio))
                            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: metrics.completedSets)
                    }
                }
                .frame(height: 2.5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .trackHitGlass(
            in: RoundedRectangle(cornerRadius: 20, style: .continuous),
            tint: (inSet || resting) ? phaseColor.opacity(0.24) : nil
        )
        .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.08), radius: 14, x: 0, y: 6)
    }

    private func hudMetric(label: String, value: String, palette: ResolvedPalette) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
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

    // MARK: - Rest Day Card

    private func restDayCard(palette: ResolvedPalette, isDark: Bool) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 36))
                .foregroundStyle(palette.accentColor)
            Text("Rest Day Session")
                .font(TrackHitTypography.cardTitle(size: 22))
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
        let prevSets = Calculations.getPreviousSets(
            exerciseId: exercise.id,
            history: workoutStore.shownHistory,
            currentUnit: workoutStore.unit
        )

        return VStack(alignment: .leading, spacing: 11) {
            // Header
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(exercise.name)
                        .font(TrackHitTypography.cardTitle(size: 18))
                        .kerning(-0.2)
                        .foregroundStyle(palette.textColor)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        MuscleTagPill(group: exercise.muscleGroup, isDark: isDark)
                        let doneCount = exercise.sets.filter(\.isCompleted).count
                        Text("\(doneCount)/\(exercise.sets.count) sets")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(doneCount == exercise.sets.count && doneCount > 0 ? Color(hex: "#32D74B") : palette.textMutedColor)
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
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.textMutedColor)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }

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

            if isExpanded {
                // Compact Single-Line Previous Performance Ribbon (saves ~50pt per card)
                if let prev = prev {
                    HStack(spacing: 12) {
                        compactPrevToken("PR", "\(Calculations.formatWeight(prev.allTimePR, unit: workoutStore.unit)) \(workoutStore.unit.rawValue)", accent: true, palette: palette)
                        Text("·")
                            .foregroundStyle(palette.borderStrongColor)
                        compactPrevToken("LAST", "\(Calculations.formatWeight(prev.lastSessionHeaviest, unit: workoutStore.unit))", accent: false, palette: palette)
                        Text("·")
                            .foregroundStyle(palette.borderStrongColor)
                        compactPrevToken("1RM", "\(Calculations.formatWeight(prev.allTime1RM, unit: workoutStore.unit))", accent: false, palette: palette)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(palette.surface2Color.opacity(isDark ? 0.72 : 0.85))
                    )
                }

                // Clean Gold-Standard Set Table Headers: SET | PREV | LBS | REPS | ✓
                HStack(spacing: 6) {
                    Text("SET").frame(width: 34, alignment: .center)
                    Text("PREV").frame(width: 64, alignment: .center)
                    Text(workoutStore.unit.rawValue.uppercased()).frame(maxWidth: .infinity)
                    Text("REPS").frame(maxWidth: .infinity)
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 44, alignment: .center)
                }
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .kerning(0.6)
                .foregroundStyle(palette.textSubtleColor)
                .padding(.top, 2)

                // Set Rows
                ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { si, set in
                    let prevSet = si < prevSets.count ? prevSets[si] : nil
                    setRow(
                        exerciseId: exercise.id,
                        exerciseIndex: ei,
                        setIndex: si,
                        set: set,
                        previousSet: prevSet,
                        totalSets: exercise.sets.count,
                        proxy: proxy,
                        palette: palette,
                        isDark: isDark
                    )
                    .id("set.\(exercise.id).\(si)")
                }

                // Single Clean Add Set Action
                Button {
                    HapticEngine.light()
                    workoutStore.addSetToExercise(at: ei)
                } label: {
                    Label("Add Set", systemImage: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(palette.accentColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.accentSoftFillColor))
                        .contentShape(Rectangle())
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

    private func compactPrevToken(_ label: String, _ value: String, accent: Bool, palette: ResolvedPalette) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .kerning(0.5)
                .foregroundStyle(palette.textSubtleColor)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent ? palette.accentColor : palette.textColor)
        }
    }

    private func setRow(
        exerciseId: String,
        exerciseIndex ei: Int,
        setIndex si: Int,
        set: ActiveSet,
        previousSet: WorkoutSet?,
        totalSets: Int,
        proxy: ScrollViewProxy,
        palette: ResolvedPalette,
        isDark: Bool
    ) -> some View {
        let isPlaying = workoutStore.playingSet?.exerciseIndex == ei && workoutStore.playingSet?.setIndex == si
        let isWeightFocused = showDial && dialExerciseIndex == ei && dialSetIndex == si && dialField == .weight
        let isRepsFocused = showDial && dialExerciseIndex == ei && dialSetIndex == si && dialField == .reps

        let badge = setTypeBadge(set: set, index: si, palette: palette)
        let prevText: String = {
            guard let ps = previousSet, (ps.weight > 0 || ps.reps > 0) else { return "—" }
            let wStr = Calculations.formatWeight(ps.weight, unit: workoutStore.unit)
            let rStr = ps.reps.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(ps.reps))" : "\(ps.reps)"
            return "\(wStr)×\(rStr)"
        }()

        return HStack(spacing: 6) {
            // Tappable Set Type Badge (1 / W / D / F)
            Menu {
                ForEach(SetType.allCases, id: \.self) { t in
                    Button {
                        HapticEngine.selection()
                        workoutStore.updateSet(exerciseIndex: ei, setIndex: si, field: .type, value: t.rawValue)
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
                        workoutStore.startSet(exerciseIndex: ei, setIndex: si)
                    } label: {
                        Label("Start Set Timer", systemImage: "play.fill")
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
                Text(badge.label)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(badge.foreground)
                    .frame(width: 30, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(badge.background)
                    )
                    .frame(width: 34, height: 42)
                    .contentShape(Rectangle())
            }

            // Inline PREV Column
            Text(prevText)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.textSubtleColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: 64, alignment: .center)

            // Weight Cell
            Button {
                openDial(exerciseId: exerciseId, ei: ei, si: si, field: .weight, proxy: proxy)
            } label: {
                Text(set.weightText.isEmpty ? "0" : set.weightText)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(set.weightText.isEmpty ? palette.textSubtleColor : palette.textColor)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(isWeightFocused ? palette.accentColor.opacity(isDark ? 0.18 : 0.12) : palette.surface2Color)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                isWeightFocused ? palette.accentColor : palette.borderColor.opacity(isDark ? 0.35 : 0.45),
                                lineWidth: isWeightFocused ? 1.6 : 0.5
                            )
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workout.set.weight.\(ei).\(si)")

            // Reps Cell
            Button {
                openDial(exerciseId: exerciseId, ei: ei, si: si, field: .reps, proxy: proxy)
            } label: {
                Text(set.repsText.isEmpty ? "0" : set.repsText)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(set.repsText.isEmpty ? palette.textSubtleColor : palette.textColor)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(isRepsFocused ? palette.accentColor.opacity(isDark ? 0.18 : 0.12) : palette.surface2Color)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                isRepsFocused ? palette.accentColor : palette.borderColor.opacity(isDark ? 0.35 : 0.45),
                                lineWidth: isRepsFocused ? 1.6 : 0.5
                            )
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workout.set.reps.\(ei).\(si)")

            // Fixed Complete Toggle: Unlogged = subtle neutral outlined pill; Logged = crisp white checkmark on vibrant emerald!
            Button {
                if set.isCompleted {
                    workoutStore.uncompleteSet(exerciseIndex: ei, setIndex: si)
                } else {
                    workoutStore.completeSet(exerciseIndex: ei, setIndex: si)
                }
            } label: {
                let completedEmerald = Color(red: 0.13, green: 0.72, blue: 0.42)
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(
                        set.isCompleted
                            ? Color.white
                            : (set.hasReps ? palette.textMutedColor : palette.textSubtleColor.opacity(0.45))
                    )
                    .symbolEffect(.bounce, value: set.isCompleted)
                    .frame(width: 40, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                set.isCompleted
                                    ? completedEmerald
                                    : (isDark ? Color.white.opacity(0.05) : palette.surface2Color.opacity(0.7))
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(
                                set.isCompleted
                                    ? Color.clear
                                    : (set.hasReps ? palette.borderStrongColor.opacity(0.8) : palette.borderColor.opacity(0.45)),
                                lineWidth: 1.0
                            )
                    )
                    .frame(width: 44, height: 42)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle(scale: 0.90))
            .disabled(!set.isCompleted && !set.hasReps)
            .accessibilityIdentifier("workout.set.complete.\(ei).\(si)")
            .accessibilityLabel(set.isCompleted ? "Undo completed set \(si + 1)" : "Complete set \(si + 1)")
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    set.isCompleted
                        ? Color(red: 0.13, green: 0.72, blue: 0.42).opacity(isDark ? 0.12 : 0.10)
                        : (isPlaying ? Color(hex: "#FF453A").opacity(0.11) : Color.clear)
                )
        )
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: set.isCompleted)
        .accessibilityElement(children: .contain)
    }

    private func setTypeBadge(set: ActiveSet, index: Int, palette: ResolvedPalette) -> (label: String, foreground: Color, background: Color) {
        let completedEmerald = Color(red: 0.13, green: 0.72, blue: 0.42)
        switch set.type {
        case SetType.warmup.rawValue:
            return ("W", Color(hex: "#E5A032"), Color(hex: "#E5A032").opacity(0.16))
        case SetType.drop.rawValue:
            return ("D", Color(hex: "#A87CE0"), Color(hex: "#A87CE0").opacity(0.16))
        case SetType.failure.rawValue:
            return ("F", palette.dangerColor, palette.dangerColor.opacity(0.16))
        default:
            return (
                "\(index + 1)",
                set.isCompleted ? completedEmerald : palette.textMutedColor,
                set.isCompleted ? completedEmerald.opacity(0.16) : palette.surface2Color
            )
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
}
