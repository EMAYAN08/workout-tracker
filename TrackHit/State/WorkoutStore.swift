import Foundation
import Observation
import TrackHitCore

enum SetEditField {
    case weight
    case reps
    case type
}

enum BackupImportMode {
    case merge
    case replace
}

@MainActor
@Observable
final class WorkoutClockState {
    var workoutDuration: Int = 0
    var restTimer: Int = 0
    var setTimer: Int = 0
}

@MainActor
@Observable
final class WorkoutStore {
    // MARK: - Persisted & Live State

    var hydrated = false
    var unit: WeightUnit = .lbs
    var restTargetSec: Int = 90
    var useMock = false
    var plateSoundEnabled = true
    var hapticsEnabled = true

    var workoutHistory: [WorkoutSession] = []
    var customExercises: [ExerciseTemplate] = []
    var routines: [Routine] = []

    var activeWorkout: ActiveWorkoutState?
    var completedWorkout: WorkoutSession?
    var lastSetCompletedAtMs: Double?
    var restOverrideTargetSec: Int?
    var playingSet: PlayingSetState?

    /// Isolated 1Hz ticking state so timer ticks only invalidate clock observers (HUD / Mini-Bar),
    /// never the entire ActiveWorkoutView exercise list.
    let clock = WorkoutClockState()

    var workoutDuration: Int {
        get { clock.workoutDuration }
        set { clock.workoutDuration = newValue }
    }

    var restTimer: Int {
        get { clock.restTimer }
        set { clock.restTimer = newValue }
    }

    var setTimer: Int {
        get { clock.setTimer }
        set { clock.setTimer = newValue }
    }

    struct DashboardSummary: Equatable {
        let workouts: Int
        let volume: Double
        let streaks: StreakStats
    }

    /// Precomputed O(1) per-exercise history lookup (PR, Last, Est 1RM, and per-set PREV).
    /// Rebuilt ONLY when `workoutHistory`, `useMock`, or `unit` changes.
    private(set) var exerciseHistoryIndex: [String: ExerciseHistorySnapshot] = [:]
    private(set) var historyRevision: Int = 0
    private(set) var dashboardSummary = DashboardSummary(
        workouts: 0,
        volume: 0,
        streaks: StreakStats(current: 0, best: 0)
    )

    var workoutDocked = false
    var prEvent: PersonalRecordEvent?
    var isDemoLaunch = false

    // MARK: - Bindable View Adapters

    var isActiveWorkoutPresented: Bool {
        get { activeWorkout != nil && !workoutDocked }
        set {
            if !newValue && activeWorkout != nil {
                workoutDocked = true
            }
        }
    }

    var plateSoundSetting: Bool {
        get { plateSoundEnabled }
        set { setPlateSoundEnabled(newValue) }
    }

    var hapticsSetting: Bool {
        get { hapticsEnabled }
        set { setHapticsEnabled(newValue) }
    }

    var useMockSetting: Bool {
        get { useMock }
        set {
            HapticEngine.selection()
            toggleMock(newValue)
        }
    }

    // MARK: - Private Infrastructure

    @ObservationIgnored let persistence: PersistenceStore
    @ObservationIgnored private let persistenceActor: PersistenceActor
    @ObservationIgnored private let themeStore: ThemeStore
    private var mockCache: PersistedAppData?
    @ObservationIgnored private var tickerTask: Task<Void, Never>?
    @ObservationIgnored private var midnightTask: Task<Void, Never>?
    @ObservationIgnored private var actionObserverTask: Task<Void, Never>?
    @ObservationIgnored private var restNotifObserverTask: Task<Void, Never>?
    @ObservationIgnored private var saveSessionTask: Task<Void, Never>?
    @ObservationIgnored private var liveActivityTask: Task<Void, Never>?
    @ObservationIgnored private var restNotificationTask: Task<Void, Never>?
    @ObservationIgnored private var restDoneFallbackTriggered = false

    init(
        themeStore: ThemeStore,
        persistence: PersistenceStore = PersistenceStore(),
        persistenceActor: PersistenceActor? = nil
    ) {
        self.themeStore = themeStore
        self.persistence = persistence
        self.persistenceActor = persistenceActor ?? PersistenceActor(store: persistence)
    }

    deinit {
        tickerTask?.cancel()
        midnightTask?.cancel()
        actionObserverTask?.cancel()
        restNotifObserverTask?.cancel()
        saveSessionTask?.cancel()
        liveActivityTask?.cancel()
        restNotificationTask?.cancel()
    }

    func flushPersistence() async {
        await persistenceActor.flush()
    }

    // MARK: - Computed View Properties

    var shownHistory: [WorkoutSession] {
        useMock ? (mockCache?.workouts ?? []) : workoutHistory
    }

    var shownRoutines: [Routine] {
        useMock ? (mockCache?.routines ?? []) : routines
    }

    var shownExercises: [ExerciseTemplate] {
        useMock ? (mockCache?.customExercises ?? []) : customExercises
    }

    var isResting: Bool {
        lastSetCompletedAtMs != nil && playingSet == nil
    }

    var activeRestTargetSec: Int {
        restOverrideTargetSec ?? restTargetSec
    }

    var restRemaining: Int {
        guard isResting else { return 0 }
        return max(0, activeRestTargetSec - restTimer)
    }

    var isRestSession: Bool {
        activeWorkout?.exercises.isEmpty ?? false
    }

    var restProgress: Double {
        let target = activeRestTargetSec
        guard target > 0 else { return 0 }
        return min(1.0, max(0.0, Double(restTimer) / Double(target)))
    }

    // MARK: - Lifecycle & Hydration

    func hydrate(demoMode: Bool, forcedScheme: AppColorScheme? = nil, skipPermissions: Bool = false) async {
        let snapshot = await persistenceActor.loadOrMigrate()
        themeStore.applyLoaded(snapshot.settings.themeSettings, forcedScheme: forcedScheme)

        unit = snapshot.settings.unit
        restTargetSec = max(15, snapshot.settings.restTargetSec)
        isDemoLaunch = demoMode
        useMock = demoMode || snapshot.settings.useMock
        plateSoundEnabled = snapshot.settings.plateSoundEnabled
        hapticsEnabled = snapshot.settings.hapticsEnabled
        PlateAudioEngine.shared.isEnabled = plateSoundEnabled
        HapticEngine.isEnabled = hapticsEnabled

        workoutHistory = Calculations.sortWorkouts(snapshot.appData.workouts)
        routines = snapshot.appData.routines
        customExercises = snapshot.appData.customExercises

        if let savedActive = snapshot.session.activeWorkout {
            let nowMs = Date.now.timeIntervalSince1970 * 1000.0
            let ageMs = nowMs - savedActive.startTimeMs
            if ageMs > LiveActivityLogic.maxWorkoutAgeMs {
                activeWorkout = nil
                playingSet = nil
                lastSetCompletedAtMs = nil
                workoutDuration = 0
                clearSessionAsync()
            } else {
                activeWorkout = savedActive
                playingSet = snapshot.session.playingSet
                lastSetCompletedAtMs = snapshot.session.lastSetCompletedAtMs
                workoutDuration = max(0, Int((nowMs - savedActive.startTimeMs) / 1000.0))
                if let p = playingSet {
                    setTimer = max(0, Int((nowMs - p.startTimeMs) / 1000.0))
                }
                if let last = lastSetCompletedAtMs {
                    restTimer = max(0, Int((nowMs - last) / 1000.0))
                }
            }
        }

        if useMock {
            mockCache = MockDataGenerator.buildMockSnapshot(unit: unit)
        } else {
            mockCache = nil
        }

        rebuildHistoryIndex()
        hydrated = true
        installObservers()
        startTickerIfNeeded()
        syncWidget(force: true)
        scheduleMidnightWidgetRefresh()

        if !skipPermissions {
            NotificationService.shared.configure()
        }

        drainPendingLiveActions()
        pushLiveActivity(force: true)
    }

    func handleSceneDidBecomeActive() {
        LiveActivityService.shared.resetCache()
        WidgetSyncService.resetCache()
        drainPendingLiveActions()
        refreshTimersNow()
        pushLiveActivity(force: true)
        syncWidget(force: true)
        scheduleMidnightWidgetRefresh()
    }

    private func installObservers() {
        if actionObserverTask == nil {
            actionObserverTask = Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: trackHitActionNotification) {
                    guard !Task.isCancelled, let self else { break }
                    self.drainPendingLiveActions()
                }
            }
        }
        if restNotifObserverTask == nil {
            restNotifObserverTask = Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: NotificationService.startNextSetNotification) {
                    guard !Task.isCancelled, let self else { break }
                    if let next = LiveActivityLogic.findNextIncompleteSet(in: self.activeWorkout) {
                        self.workoutDocked = false
                        self.startSet(exerciseIndex: next.exerciseIndex, setIndex: next.setIndex)
                    }
                }
            }
        }
    }

    // MARK: - Settings

    func setUnit(_ next: WeightUnit) {
        guard unit != next else { return }
        unit = next
        if useMock {
            mockCache = MockDataGenerator.buildMockSnapshot(unit: next)
        }
        rebuildHistoryIndex()
        persistSettings()
        pushLiveActivity()
        syncWidget()
    }

    func toggleUnit() {
        setUnit(unit.toggled)
    }

    func setRestTargetSec(_ seconds: Int) {
        restTargetSec = max(15, seconds)
        restOverrideTargetSec = nil
        persistSettings()
        pushLiveActivity()
    }

    func setPlateSoundEnabled(_ enabled: Bool) {
        plateSoundEnabled = enabled
        PlateAudioEngine.shared.isEnabled = enabled
        persistSettings()
        if enabled {
            PlateAudioEngine.shared.playPlateClink(heavy: false)
        }
    }

    func setHapticsEnabled(_ enabled: Bool) {
        hapticsEnabled = enabled
        HapticEngine.isEnabled = enabled
        persistSettings()
        if enabled {
            HapticEngine.selection()
        }
    }

    func toggleMock(_ on: Bool) {
        useMock = on
        if on {
            mockCache = MockDataGenerator.buildMockSnapshot(unit: unit)
        } else {
            mockCache = nil
        }
        rebuildHistoryIndex()
        if !isDemoLaunch {
            persistSettings()
        }
        syncWidget(force: true)
    }

    private func rebuildHistoryIndex() {
        let history = shownHistory
        exerciseHistoryIndex = Calculations.buildExerciseHistoryIndex(
            history: history,
            currentUnit: unit
        )
        let nonRest = history.filter { !$0.isRestDay }
        let totalVol = nonRest.reduce(0.0) { acc, wk in
            let wkVol = wk.exercises.reduce(0.0) { $0 + Calculations.calculateVolume(sets: $1.sets) }
            return acc + Calculations.convertWeight(wkVol, from: wk.unitSaved, to: unit)
        }
        dashboardSummary = DashboardSummary(
            workouts: nonRest.count,
            volume: totalVol,
            streaks: Calculations.calculateStreaks(history: history)
        )
        historyRevision &+= 1
    }

    // MARK: - Workout Flow

    func startEmptyWorkout() {
        let nowMs = Date().timeIntervalSince1970 * 1000.0
        activeWorkout = ActiveWorkoutState(
            id: "wk_\(Int(nowMs))",
            startTimeMs: nowMs,
            routineId: nil,
            routineName: "Custom Workout",
            exercises: []
        )
        completedWorkout = nil
        workoutDocked = false
        workoutDuration = 0
        lastSetCompletedAtMs = nil
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false
        playingSet = nil
        setTimer = 0
        prEvent = nil
        cancelRestNotification()
        startTickerIfNeeded()
        persistSessionNow()
        pushLiveActivity(force: true)
    }

    /// Directly logs a Rest Day session for today and presents the Workout Summary celebration.
    func logRestDay() {
        let now = Date()
        let finished = WorkoutSession(
            id: "rest_\(Int(now.timeIntervalSince1970 * 1000.0))",
            timestamp: DateParsing.isoString(from: now),
            startTime: DateParsing.isoString(from: now),
            endTime: DateParsing.isoString(from: now),
            duration: 0,
            unitSaved: unit,
            routineId: nil,
            routineName: "Rest Day",
            autoFinished: nil,
            exercises: []
        )
        if !useMock {
            workoutHistory = Calculations.sortWorkouts([finished] + workoutHistory.filter { $0.id != finished.id })
            rebuildHistoryIndex()
            persistAppDataNow()
        }
        completedWorkout = finished
        syncWidget(force: true)
        HapticEngine.success()
    }

    func startWorkoutFromRoutine(_ routine: Routine) {
        let nowMs = Date().timeIntervalSince1970 * 1000.0
        let activeExercises: [ActiveExercise] = routine.exercises.map { ex in
            let sets: [ActiveSet] = ex.defaultSets.map { s in
                let convertedW = Calculations.convertWeight(s.weight, from: ex.unitSaved, to: unit)
                let wText = convertedW > 0 ? Calculations.formatWeight(convertedW, unit: unit) : ""
                let rText = s.reps > 0 ? (s.reps.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(s.reps)) : String(s.reps)) : ""
                return ActiveSet(
                    type: s.type,
                    weightText: wText,
                    repsText: rText,
                    completedAt: nil,
                    restTimeTaken: 0
                )
            }
            let resolvedSets = sets.isEmpty ? [ActiveSet(type: SetType.working.rawValue, weightText: "", repsText: "10")] : sets
            return ActiveExercise(
                id: ex.id,
                name: ex.name,
                muscleGroup: ex.muscleGroup,
                gifUrl: ex.gifUrl,
                sets: resolvedSets
            )
        }

        activeWorkout = ActiveWorkoutState(
            id: "wk_\(Int(nowMs))",
            startTimeMs: nowMs,
            routineId: routine.id,
            routineName: routine.name,
            exercises: activeExercises
        )
        completedWorkout = nil
        workoutDocked = false
        workoutDuration = 0
        lastSetCompletedAtMs = nil
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false
        playingSet = nil
        setTimer = 0
        prEvent = nil
        cancelRestNotification()
        startTickerIfNeeded()
        persistSessionNow()
        pushLiveActivity(force: true)
    }

    func finishWorkout(auto: Bool = false) {
        guard let active = activeWorkout else { return }
        let now = Date()
        let startDate = Date(timeIntervalSince1970: active.startTimeMs / 1000.0)
        let isRest = active.exercises.isEmpty
        let resolvedDuration = isRest ? 0 : (auto ? LiveActivityLogic.autoFinishSeconds : max(1, Int(now.timeIntervalSince(startDate))))

        // Skip exercises whose sets were all deleted so 0-set ghost cards are never saved.
        let exercises: [WorkoutExercise] = active.exercises
            .filter { !$0.sets.isEmpty }
            .map { $0.toWorkoutExercise(unit: unit) }
        let finished = WorkoutSession(
            id: active.id.isEmpty ? "wk_\(Int(now.timeIntervalSince1970 * 1000.0))" : active.id,
            timestamp: DateParsing.isoString(from: startDate),
            startTime: DateParsing.isoString(from: startDate),
            endTime: DateParsing.isoString(from: now),
            duration: resolvedDuration,
            unitSaved: unit,
            routineId: active.routineId,
            routineName: isRest ? "Rest Day" : (active.routineName ?? "Workout"),
            autoFinished: auto ? true : nil,
            exercises: exercises
        )

        if !useMock {
            workoutHistory = Calculations.sortWorkouts([finished] + workoutHistory.filter { $0.id != finished.id })
            rebuildHistoryIndex()
            persistAppDataNow()
        }

        activeWorkout = nil
        playingSet = nil
        lastSetCompletedAtMs = nil
        workoutDuration = 0
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false
        setTimer = 0
        workoutDocked = false
        prEvent = nil
        completedWorkout = finished

        stopTicker()
        cancelRestNotification()
        clearSessionAsync()
        liveActivityTask?.cancel()
        liveActivityTask = Task { await LiveActivityService.shared.endAll(force: true) }
        syncWidget(force: true)
        HapticEngine.success()
    }

    func cancelWorkout() {
        activeWorkout = nil
        playingSet = nil
        lastSetCompletedAtMs = nil
        workoutDuration = 0
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false
        setTimer = 0
        workoutDocked = false
        prEvent = nil
        stopTicker()
        cancelRestNotification()
        clearSessionAsync()
        liveActivityTask?.cancel()
        liveActivityTask = Task { await LiveActivityService.shared.endAll(force: true) }
    }

    func dismissSummary() {
        completedWorkout = nil
    }

    func addExerciseToActiveWorkout(_ template: ExerciseTemplate) {
        guard var active = activeWorkout else { return }
        let sets: [ActiveSet] = template.defaultSets.isEmpty
            ? [ActiveSet(type: SetType.working.rawValue, weightText: "", repsText: "10")]
            : template.defaultSets.map { s in
                let convertedW = Calculations.convertWeight(s.weight, from: template.unitSaved, to: unit)
                return ActiveSet(
                    type: s.type,
                    weightText: convertedW > 0 ? Calculations.formatWeight(convertedW, unit: unit) : "",
                    repsText: s.reps > 0 ? (s.reps.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(s.reps)) : String(s.reps)) : ""
                )
            }
        active.exercises.append(
            ActiveExercise(
                id: template.id,
                name: template.name,
                muscleGroup: template.muscleGroup,
                gifUrl: template.gifUrl,
                sets: sets
            )
        )
        activeWorkout = active
        persistSessionDebounced()
        pushLiveActivity()
    }

    func removeActiveExercise(at index: Int) {
        guard var active = activeWorkout, index >= 0, index < active.exercises.count else { return }
        active.exercises.remove(at: index)
        if let p = playingSet {
            if p.exerciseIndex == index {
                playingSet = nil
                setTimer = 0
            } else if p.exerciseIndex > index {
                playingSet = PlayingSetState(
                    exerciseIndex: p.exerciseIndex - 1,
                    setIndex: p.setIndex,
                    startTimeMs: p.startTimeMs
                )
            }
        }
        activeWorkout = active
        persistSessionDebounced()
        pushLiveActivity()
    }

    func moveExercise(from source: Int, to destination: Int) {
        guard var active = activeWorkout,
              source >= 0, source < active.exercises.count,
              destination >= 0, destination < active.exercises.count,
              source != destination else { return }
        let item = active.exercises.remove(at: source)
        active.exercises.insert(item, at: destination)

        if let p = playingSet {
            var newEI = p.exerciseIndex
            if p.exerciseIndex == source {
                newEI = destination
            } else if source < destination && p.exerciseIndex > source && p.exerciseIndex <= destination {
                newEI -= 1
            } else if destination < source && p.exerciseIndex >= destination && p.exerciseIndex < source {
                newEI += 1
            }
            playingSet = PlayingSetState(exerciseIndex: newEI, setIndex: p.setIndex, startTimeMs: p.startTimeMs)
        }
        activeWorkout = active
        persistSessionDebounced()
        pushLiveActivityDebounced()
    }

    /// Updates a set field. Editing Set 0 weight or reps propagates to all subsequent incomplete sets.
    func updateSet(exerciseIndex: Int, setIndex: Int, field: SetEditField, value: String) {
        guard var active = activeWorkout,
              exerciseIndex >= 0, exerciseIndex < active.exercises.count,
              setIndex >= 0, setIndex < active.exercises[exerciseIndex].sets.count else { return }

        switch field {
        case .weight:
            active.exercises[exerciseIndex].sets[setIndex].weightText = value
            if setIndex == 0 {
                for si in 1..<active.exercises[exerciseIndex].sets.count {
                    if !active.exercises[exerciseIndex].sets[si].isCompleted {
                        active.exercises[exerciseIndex].sets[si].weightText = value
                    }
                }
            }
        case .reps:
            active.exercises[exerciseIndex].sets[setIndex].repsText = value
            if setIndex == 0 {
                for si in 1..<active.exercises[exerciseIndex].sets.count {
                    if !active.exercises[exerciseIndex].sets[si].isCompleted {
                        active.exercises[exerciseIndex].sets[si].repsText = value
                    }
                }
            }
        case .type:
            active.exercises[exerciseIndex].sets[setIndex].type = value
        }

        activeWorkout = active
        persistSessionDebounced()
        pushLiveActivityDebounced()
    }

    func addSetToExercise(at exerciseIndex: Int) {
        guard var active = activeWorkout,
              exerciseIndex >= 0, exerciseIndex < active.exercises.count else { return }
        let existing = active.exercises[exerciseIndex].sets
        let last = existing.last
        let newSet = ActiveSet(
            type: last?.type ?? SetType.working.rawValue,
            weightText: last?.weightText ?? "",
            repsText: last?.repsText ?? ""
        )
        active.exercises[exerciseIndex].sets.append(newSet)
        activeWorkout = active
        persistSessionDebounced()
        pushLiveActivity()
    }

    func removeSet(exerciseIndex: Int, setIndex: Int) {
        guard var active = activeWorkout,
              exerciseIndex >= 0, exerciseIndex < active.exercises.count,
              setIndex >= 0, setIndex < active.exercises[exerciseIndex].sets.count else { return }
        let removed = active.exercises[exerciseIndex].sets[setIndex]
        active.exercises[exerciseIndex].sets.remove(at: setIndex)
        if let p = playingSet, p.exerciseIndex == exerciseIndex {
            if p.setIndex == setIndex {
                playingSet = nil
                setTimer = 0
            } else if p.setIndex > setIndex {
                playingSet = PlayingSetState(
                    exerciseIndex: p.exerciseIndex,
                    setIndex: p.setIndex - 1,
                    startTimeMs: p.startTimeMs
                )
            }
        }
        let hasRemainingCompletedSet = active.exercises.contains { $0.sets.contains(where: \.isCompleted) }
        if removed.isCompleted && (removed.completedAt == lastSetCompletedAtMs || !hasRemainingCompletedSet) {
            lastSetCompletedAtMs = nil
            restTimer = 0
            restOverrideTargetSec = nil
            restDoneFallbackTriggered = false
            cancelRestNotification()
        }
        activeWorkout = active
        persistSessionDebounced()
        pushLiveActivity()
    }

    func startSet(exerciseIndex: Int, setIndex: Int) {
        guard let active = activeWorkout,
              exerciseIndex >= 0, exerciseIndex < active.exercises.count,
              setIndex >= 0, setIndex < active.exercises[exerciseIndex].sets.count,
              !active.exercises[exerciseIndex].sets[setIndex].isCompleted else { return }

        let nowMs = Date().timeIntervalSince1970 * 1000.0
        playingSet = PlayingSetState(exerciseIndex: exerciseIndex, setIndex: setIndex, startTimeMs: nowMs)
        setTimer = 0
        lastSetCompletedAtMs = nil
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false
        cancelRestNotification()
        HapticEngine.medium()
        PlateAudioEngine.shared.playPlateClink(heavy: false)
        persistSessionNow()
        pushLiveActivity(force: true)
    }

    func cancelSet() {
        guard playingSet != nil else { return }
        playingSet = nil
        setTimer = 0
        HapticEngine.light()
        persistSessionNow()
        pushLiveActivity(force: true)
    }

    func completeSet(exerciseIndex: Int, setIndex: Int) {
        guard var active = activeWorkout,
              exerciseIndex >= 0, exerciseIndex < active.exercises.count,
              setIndex >= 0, setIndex < active.exercises[exerciseIndex].sets.count else { return }
        let targetSet = active.exercises[exerciseIndex].sets[setIndex]
        guard targetSet.hasReps else {
            HapticEngine.warning()
            return
        }

        let nowMs = Date().timeIntervalSince1970 * 1000.0
        let restTaken = lastSetCompletedAtMs.map { max(0, Int((nowMs - $0) / 1000.0)) } ?? 0

        // PR detection BEFORE marking complete so comparison excludes this set itself.
        let pr = Calculations.detectPersonalRecord(
            exercise: active.exercises[exerciseIndex],
            set: targetSet,
            setIndex: setIndex,
            currentExerciseIndex: exerciseIndex,
            history: shownHistory,
            currentExercises: active.exercises,
            unit: unit
        )

        active.exercises[exerciseIndex].sets[setIndex].completedAt = nowMs
        active.exercises[exerciseIndex].sets[setIndex].restTimeTaken = restTaken
        activeWorkout = active

        playingSet = nil
        setTimer = 0
        lastSetCompletedAtMs = nowMs
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false

        if let pr {
            prEvent = pr
            HapticEngine.prCelebration()
            PlateAudioEngine.shared.playPRChime()
        } else {
            HapticEngine.setLogged()
            PlateAudioEngine.shared.playPlateRack()
        }

        if let next = LiveActivityLogic.findNextIncompleteSet(in: active) {
            scheduleRestNotification(
                seconds: activeRestTargetSec,
                exerciseName: next.name,
                setLabel: next.setLabel
            )
        } else {
            cancelRestNotification()
        }

        persistSessionNow()
        pushLiveActivity(force: true)
    }

    func uncompleteSet(exerciseIndex: Int, setIndex: Int) {
        guard var active = activeWorkout,
              exerciseIndex >= 0, exerciseIndex < active.exercises.count,
              setIndex >= 0, setIndex < active.exercises[exerciseIndex].sets.count else { return }
        active.exercises[exerciseIndex].sets[setIndex].completedAt = nil
        active.exercises[exerciseIndex].sets[setIndex].restTimeTaken = 0
        activeWorkout = active
        HapticEngine.light()
        persistSessionDebounced()
        pushLiveActivity()
    }

    func adjustRestTimer(deltaSeconds: Int) {
        guard isResting else { return }
        let nextRemaining = max(0, min(600, restRemaining + deltaSeconds))
        restOverrideTargetSec = restTimer + nextRemaining
        if nextRemaining > 0 {
            restDoneFallbackTriggered = false
        }
        HapticEngine.selection()
        if nextRemaining > 0, let active = activeWorkout, let next = LiveActivityLogic.findNextIncompleteSet(in: active) {
            scheduleRestNotification(
                seconds: nextRemaining,
                exerciseName: next.name,
                setLabel: next.setLabel
            )
        } else {
            cancelRestNotification()
        }
        persistSessionNow()
        pushLiveActivity(force: true)
    }

    func stopRestTimer() {
        lastSetCompletedAtMs = nil
        restTimer = 0
        restOverrideTargetSec = nil
        restDoneFallbackTriggered = false
        cancelRestNotification()
        HapticEngine.light()
        persistSessionNow()
        pushLiveActivity(force: true)
    }

    private func scheduleRestNotification(seconds: Int, exerciseName: String, setLabel: String) {
        restNotificationTask?.cancel()
        restNotificationTask = Task {
            guard !Task.isCancelled else { return }
            await NotificationService.shared.scheduleRestDone(
                seconds: seconds,
                exerciseName: exerciseName,
                setLabel: setLabel
            )
        }
    }

    private func cancelRestNotification() {
        restNotificationTask?.cancel()
        restNotificationTask = nil
        NotificationService.shared.cancelRest()
    }

    func dismissPR() {
        prEvent = nil
    }

    // MARK: - Custom Exercises

    @discardableResult
    func createCustomExercise(name: String, muscleGroup: String, defaultSets: [WorkoutSet] = []) -> ExerciseTemplate {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let setsToSave = defaultSets.isEmpty ? [WorkoutSet(type: SetType.working.rawValue, reps: 10, weight: 0)] : defaultSets
        let newEx = ExerciseTemplate(
            id: "c_\(UUID().uuidString.prefix(9).lowercased())",
            name: trimmed.isEmpty ? "Exercise" : trimmed,
            muscleGroup: muscleGroup.lowercased(),
            unitSaved: unit,
            defaultSets: setsToSave
        )
        if useMock {
            var mock = ensureMockData()
            mock.customExercises.append(newEx)
            mockCache = mock
        } else {
            customExercises.append(newEx)
            persistAppDataNow()
        }
        return newEx
    }

    func updateCustomExercise(id: String, name: String, muscleGroup: String, defaultSets: [WorkoutSet]) {
        let updated = ExerciseTemplate(
            id: id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            muscleGroup: muscleGroup.lowercased(),
            unitSaved: unit,
            defaultSets: defaultSets.isEmpty ? [WorkoutSet(type: SetType.working.rawValue, reps: 10, weight: 0)] : defaultSets
        )
        if useMock {
            var mock = ensureMockData()
            if let idx = mock.customExercises.firstIndex(where: { $0.id == id }) {
                mock.customExercises[idx] = updated
            }
            for ri in mock.routines.indices {
                mock.routines[ri].exercises = mock.routines[ri].exercises.map { $0.id == id ? updated : $0 }
            }
            mockCache = mock
        } else {
            if let idx = customExercises.firstIndex(where: { $0.id == id }) {
                customExercises[idx] = updated
            }
            // Propagate edits into saved routines matching RN behavior.
            for ri in routines.indices {
                routines[ri].exercises = routines[ri].exercises.map { $0.id == id ? updated : $0 }
            }
            persistAppDataNow()
        }
    }

    func deleteCustomExercise(id: String) {
        if useMock {
            var mock = ensureMockData()
            mock.customExercises.removeAll { $0.id == id }
            for ri in mock.routines.indices {
                mock.routines[ri].exercises.removeAll { $0.id == id }
            }
            mockCache = mock
        } else {
            customExercises.removeAll { $0.id == id }
            for ri in routines.indices {
                routines[ri].exercises.removeAll { $0.id == id }
            }
            persistAppDataNow()
        }
    }

    // MARK: - Routines

    @discardableResult
    func createRoutine(name: String, exercises: [ExerciseTemplate]) -> Routine {
        let routine = Routine(
            id: "r_\(UUID().uuidString.prefix(9).lowercased())",
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Routine" : name.trimmingCharacters(in: .whitespacesAndNewlines),
            exercises: exercises
        )
        if useMock {
            var mock = ensureMockData()
            mock.routines.append(routine)
            mockCache = mock
        } else {
            routines.append(routine)
            persistAppDataNow()
        }
        return routine
    }

    func updateRoutine(_ routine: Routine) {
        if useMock {
            var mock = ensureMockData()
            if let idx = mock.routines.firstIndex(where: { $0.id == routine.id }) {
                mock.routines[idx] = routine
            }
            mockCache = mock
        } else {
            if let idx = routines.firstIndex(where: { $0.id == routine.id }) {
                routines[idx] = routine
            }
            persistAppDataNow()
        }
    }

    func deleteRoutine(id: String) {
        if useMock {
            var mock = ensureMockData()
            mock.routines.removeAll { $0.id == id }
            mockCache = mock
        } else {
            routines.removeAll { $0.id == id }
            persistAppDataNow()
        }
    }

    // MARK: - Queries & Backup

    func searchExercises(_ query: String) -> [ExerciseTemplate] {
        ExerciseCatalog.search(query: query, customExercises: shownExercises)
    }

    func getStreaks() -> StreakStats {
        Calculations.calculateStreaks(history: shownHistory)
    }

    func buildExportBackupData() throws -> Data {
        try BackupSchema.encodeBackupData(
            workouts: workoutHistory,
            routines: routines,
            customExercises: customExercises,
            unit: unit,
            restTargetSec: restTargetSec
        )
    }

    func importBackup(data: Data, mode: BackupImportMode) throws -> ParsedBackup {
        let parsed = try BackupSchema.parseBackup(data: data)
        switch mode {
        case .replace:
            workoutHistory = Calculations.sortWorkouts(parsed.workouts)
            routines = parsed.routines
            customExercises = parsed.customExercises
        case .merge:
            var wMap = Dictionary(workoutHistory.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b })
            for w in parsed.workouts { wMap[w.id] = w }
            workoutHistory = Calculations.sortWorkouts(Array(wMap.values))

            var rMap = Dictionary(routines.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b })
            for r in parsed.routines { rMap[r.id] = r }
            routines = Array(rMap.values)

            var cMap = Dictionary(customExercises.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b })
            for c in parsed.customExercises { cMap[c.id] = c }
            customExercises = Array(cMap.values)
        }
        if let u = parsed.unit { unit = u }
        if let r = parsed.restTargetSec, r > 0 { restTargetSec = r }
        if useMock {
            useMock = false
            mockCache = nil
        }
        rebuildHistoryIndex()
        persistAppDataNow()
        persistSettings()
        syncWidget(force: true)
        return parsed
    }

    func wipeAllData() {
        workoutHistory = []
        routines = []
        customExercises = []
        mockCache = nil
        useMock = false
        cancelWorkout()
        rebuildHistoryIndex()
        persistAppDataNow()
        persistSettings()
        syncWidget(force: true)
        HapticEngine.warning()
    }

    // MARK: - Live Activity Actions

    private func drainPendingLiveActions() {
        let actions = LiveActivityService.shared.consumePendingActions()
        guard !actions.isEmpty else { return }
        for action in actions {
            let plan = LiveActivityLogic.planLiveAction(
                action,
                activeWorkout: activeWorkout,
                playingSet: playingSet,
                lastSetCompletedAtMs: lastSetCompletedAtMs
            )
            switch plan {
            case .start(let ei, let si):
                startSet(exerciseIndex: ei, setIndex: si)
            case .complete(let ei, let si):
                completeSet(exerciseIndex: ei, setIndex: si)
            case .skipRest:
                stopRestTimer()
            case .cancelSet:
                cancelSet()
            case .skip:
                break
            }
        }
    }

    // MARK: - Timers & Sync

    private func startTickerIfNeeded() {
        guard tickerTask == nil, activeWorkout != nil else { return }
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                self.refreshTimersNow()
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }

    private func refreshTimersNow() {
        guard let active = activeWorkout else {
            stopTicker()
            return
        }
        let nowMs = Date.now.timeIntervalSince1970 * 1000.0
        let elapsedSec = max(0, Int((nowMs - active.startTimeMs) / 1000.0))
        workoutDuration = elapsedSec

        if !active.exercises.isEmpty && elapsedSec >= LiveActivityLogic.autoFinishSeconds {
            finishWorkout(auto: true)
            return
        }

        if let p = playingSet {
            setTimer = max(0, Int((nowMs - p.startTimeMs) / 1000.0))
        } else {
            setTimer = 0
        }

        if let last = lastSetCompletedAtMs, playingSet == nil {
            let elapsedRest = max(0, Int((nowMs - last) / 1000.0))
            restTimer = elapsedRest
            if elapsedRest >= activeRestTargetSec && !restDoneFallbackTriggered {
                restDoneFallbackTriggered = true
                HapticEngine.restComplete()
                PlateAudioEngine.shared.playRestComplete()
                if let next = LiveActivityLogic.findNextIncompleteSet(in: active) {
                    Task {
                        await NotificationService.shared.presentRestDoneFallback(
                            exerciseName: next.name,
                            setLabel: next.setLabel
                        )
                    }
                }
            }
        } else {
            restTimer = 0
        }
    }

    private func scheduleMidnightWidgetRefresh() {
        midnightTask?.cancel()
        let ms = WidgetSnapshotBuilder.msUntilNextMidnight()
        let delaySec = max(5.0, ms / 1000.0 + 1.0)
        midnightTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delaySec))
            guard !Task.isCancelled, let self else { return }
            self.syncWidget(force: true)
            self.scheduleMidnightWidgetRefresh()
        }
    }

    private func pushLiveActivity(force: Bool = false) {
        liveActivityTask?.cancel()
        let active = activeWorkout
        let last = lastSetCompletedAtMs
        let target = activeRestTargetSec
        let playing = playingSet
        let u = unit
        liveActivityTask = Task {
            guard !Task.isCancelled else { return }
            await LiveActivityService.shared.sync(
                activeWorkout: active,
                lastSetCompletedAtMs: last,
                restTargetSec: target,
                playingSet: playing,
                unit: u,
                force: force
            )
        }
    }

    private func pushLiveActivityDebounced() {
        liveActivityTask?.cancel()
        let active = activeWorkout
        let last = lastSetCompletedAtMs
        let target = activeRestTargetSec
        let playing = playingSet
        let u = unit
        liveActivityTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            await LiveActivityService.shared.sync(
                activeWorkout: active,
                lastSetCompletedAtMs: last,
                restTargetSec: target,
                playingSet: playing,
                unit: u,
                force: false
            )
        }
    }

    func syncWidget(force: Bool = false) {
        WidgetSyncService.sync(
            workoutHistory: shownHistory,
            palette: themeStore.palette,
            force: force
        )
    }

    private func ensureMockData() -> PersistedAppData {
        if let cached = mockCache {
            return cached
        }
        let generated = MockDataGenerator.buildMockSnapshot(unit: unit)
        mockCache = generated
        return generated
    }

    private func persistSettings() {
        let payload = PersistedSettings(
            themeSettings: themeStore.settings,
            unit: unit,
            restTargetSec: restTargetSec,
            useMock: isDemoLaunch ? false : useMock,
            plateSoundEnabled: plateSoundEnabled,
            hapticsEnabled: hapticsEnabled
        )
        persistenceActor.enqueue { store in
            try? store.saveSettings(payload)
        }
    }

    private func persistAppDataNow() {
        let data = PersistedAppData(
            workouts: workoutHistory,
            routines: routines,
            customExercises: customExercises
        )
        persistenceActor.enqueue { store in
            try? store.saveAppData(data)
        }
    }

    private func persistSessionNow() {
        saveSessionTask?.cancel()
        let session = PersistedSessionState(
            activeWorkout: activeWorkout,
            workoutDuration: workoutDuration,
            lastSetCompletedAtMs: lastSetCompletedAtMs,
            playingSet: playingSet
        )
        persistenceActor.enqueue { store in
            try? store.saveSession(session)
        }
    }

    private func clearSessionAsync() {
        saveSessionTask?.cancel()
        persistenceActor.enqueue { store in
            try? store.clearSession()
        }
    }

    private func persistSessionDebounced() {
        saveSessionTask?.cancel()
        let session = PersistedSessionState(
            activeWorkout: activeWorkout,
            workoutDuration: workoutDuration,
            lastSetCompletedAtMs: lastSetCompletedAtMs,
            playingSet: playingSet
        )
        let actor = persistenceActor
        saveSessionTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            actor.enqueue { store in
                try? store.saveSession(session)
            }
        }
    }
}
