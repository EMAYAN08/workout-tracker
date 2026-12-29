import XCTest
import TrackHitCore
@testable import TrackHit

final class PerformanceAndEdgeCaseTests: XCTestCase {

    // MARK: - DateParsing Parity, Edge Cases & Performance

    func testDateParsingISO8601OffsetsFractionalAndLocalFormats() throws {
        // UTC with Z and varied fractional precision
        let base = try XCTUnwrap(DateParsing.parseDate("2026-06-15T12:30:45Z"))
        let frac1 = try XCTUnwrap(DateParsing.parseDate("2026-06-15T12:30:45.5Z"))
        let frac3 = try XCTUnwrap(DateParsing.parseDate("2026-06-15T12:30:45.250Z"))
        let frac6 = try XCTUnwrap(DateParsing.parseDate("2026-06-15T12:30:45.125000Z"))
        XCTAssertEqual(frac1.timeIntervalSince(base), 0.5, accuracy: 0.001)
        XCTAssertEqual(frac3.timeIntervalSince(base), 0.25, accuracy: 0.001)
        XCTAssertEqual(frac6.timeIntervalSince(base), 0.125, accuracy: 0.001)

        // Positive & negative timezone offsets (+05:30, -08:00, -0800) represent the exact same instant
        let plus530 = try XCTUnwrap(DateParsing.parseDate("2026-06-15T18:00:45+05:30"))
        let minus800Colon = try XCTUnwrap(DateParsing.parseDate("2026-06-15T04:30:45-08:00"))
        let minus800Compact = try XCTUnwrap(DateParsing.parseDate("2026-06-15T04:30:45-0800"))
        XCTAssertEqual(plus530.timeIntervalSince1970, base.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(minus800Colon.timeIntervalSince1970, base.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(minus800Compact.timeIntervalSince1970, base.timeIntervalSince1970, accuracy: 0.001)

        // Naive local datetime & date-only in Calendar.current
        let naive = try XCTUnwrap(DateParsing.parseDate("2026-06-15T09:15:30"))
        let naiveComps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: naive)
        XCTAssertEqual(naiveComps.year, 2026)
        XCTAssertEqual(naiveComps.month, 6)
        XCTAssertEqual(naiveComps.day, 15)
        XCTAssertEqual(naiveComps.hour, 9)
        XCTAssertEqual(naiveComps.minute, 15)
        XCTAssertEqual(naiveComps.second, 30)

        let dateOnly = try XCTUnwrap(DateParsing.parseDate("2026-06-15"))
        let dateComps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: dateOnly)
        XCTAssertEqual(dateComps.year, 2026)
        XCTAssertEqual(dateComps.month, 6)
        XCTAssertEqual(dateComps.day, 15)
        XCTAssertEqual(dateComps.hour, 0)
        XCTAssertEqual(dateComps.minute, 0)

        // Leap day handling
        XCTAssertNotNil(DateParsing.parseDate("2024-02-29T12:00:00Z"))
        XCTAssertNil(DateParsing.parseDate("2025-02-29T12:00:00Z"))

        // Invalid calendar dates, empty, whitespace, garbage
        let invalidInputs: [String?] = [
            nil,
            "",
            "   \t\n  ",
            "not-a-date",
            "2026-02-30",
            "2026-13-01",
            "2026-04-31T10:00:00Z",
            "2026-06-15T25:00:00Z",
            "2026-06-15T10:00:00.Z",
            "2026-06-15T10:00:00+99:00",
        ]
        for input in invalidInputs {
            XCTAssertNil(DateParsing.parseDate(input), "Expected nil for invalid date: \(String(describing: input))")
        }

        // Round-trip isoString(from:) -> parseDate(_:) within 1ms
        let original = Date(timeIntervalSince1970: 1_781_526_645.347)
        let iso = DateParsing.isoString(from: original)
        let roundTripped = try XCTUnwrap(DateParsing.parseDate(iso))
        XCTAssertEqual(roundTripped.timeIntervalSince1970, original.timeIntervalSince1970, accuracy: 0.001)
    }

    func testDateParsingPerformance10kCalls() {
        let samples = [
            "2026-06-15T12:30:45.123Z",
            "2026-05-01T08:00:00Z",
            "2026-04-12T18:45:10-07:00",
            "2026-03-08T10:15:00+05:30",
            "2026-02-20",
        ]
        var parsedCount = 0
        let start = CFAbsoluteTimeGetCurrent()
        for i in 0..<10_000 {
            if DateParsing.parseDate(samples[i % samples.count]) != nil {
                parsedCount += 1
            }
        }
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        XCTAssertEqual(parsedCount, 10_000)
        XCTAssertLessThan(elapsed, 0.50, "Expected 10k DateParsing.parseDate calls < 0.50s, got \(elapsed)s")
    }

    // MARK: - buildExerciseHistoryIndex Parity & Performance

    func testBuildExerciseHistoryIndexParityWithIndividualLookups() {
        let history: [WorkoutSession] = [
            // Rest day (0 exercises)
            WorkoutSession(id: "rest_1", timestamp: "2026-06-14T10:00:00.000Z", duration: 0, unitSaved: .lbs, exercises: []),
            // Newest bench session has empty sets (must be skipped)
            WorkoutSession(
                id: "w_empty_sets",
                timestamp: "2026-06-13T10:00:00.000Z",
                duration: 1800,
                unitSaved: .lbs,
                exercises: [WorkoutExercise(id: "bench", name: "Bench", muscleGroup: "chest", sets: [])]
            ),
            // Old heavy bench session in kgs (sets PR & 1RM)
            WorkoutSession(
                id: "w_old_heavy",
                timestamp: "2026-01-10T10:00:00.000Z",
                duration: 3600,
                unitSaved: .kgs,
                exercises: [
                    WorkoutExercise(
                        id: "bench",
                        name: "Bench",
                        muscleGroup: "chest",
                        unitSaved: .kgs,
                        sets: [WorkoutSet(type: "Working", reps: 5, weight: 100, completedAt: 1000, restTimeTaken: 120)]
                    ),
                    WorkoutExercise(
                        id: "squat",
                        name: "Squat",
                        muscleGroup: "legs",
                        unitSaved: .kgs,
                        sets: [WorkoutSet(type: "Working", reps: 5, weight: 120)]
                    ),
                ]
            ),
            // Recent lighter bench session in lbs (sets lastSessionHeaviest & previousSets)
            WorkoutSession(
                id: "w_recent_bench",
                timestamp: "2026-06-10T10:00:00.000Z",
                duration: 3000,
                unitSaved: .lbs,
                exercises: [
                    WorkoutExercise(
                        id: "bench",
                        name: "Bench",
                        muscleGroup: "chest",
                        unitSaved: .lbs,
                        sets: [
                            WorkoutSet(type: "Warmup", reps: 10, weight: 95, completedAt: 2000, restTimeTaken: 60),
                            WorkoutSet(type: "Working", reps: 8, weight: 185, completedAt: 3000, restTimeTaken: 90),
                        ]
                    ),
                ]
            ),
            // Recent pull-up session with bodyweight 0 lb sets
            WorkoutSession(
                id: "w_bw",
                timestamp: "2026-06-12T10:00:00.000Z",
                duration: 2100,
                unitSaved: .lbs,
                exercises: [
                    WorkoutExercise(
                        id: "pullup",
                        name: "Pull Up",
                        muscleGroup: "back",
                        sets: [WorkoutSet(type: "Working", reps: 12, weight: 0)]
                    )
                ]
            ),
        ]

        for unit in [WeightUnit.lbs, WeightUnit.kgs] {
            let index = Calculations.buildExerciseHistoryIndex(history: history, currentUnit: unit)
            XCTAssertEqual(Set(index.keys), Set(["bench", "squat", "pullup"]))

            for exId in ["bench", "squat", "pullup"] {
                let expectedPerf = Calculations.getPreviousPerformance(exerciseId: exId, history: history, currentUnit: unit)
                let expectedSets = Calculations.getPreviousSets(exerciseId: exId, history: history, currentUnit: unit)
                let snapshot = index[exId]
                XCTAssertNotNil(snapshot, "Missing index entry for \(exId) (\(unit.rawValue))")
                XCTAssertEqual(snapshot?.performance, expectedPerf)
                XCTAssertEqual(snapshot?.previousSets, expectedSets)
            }
        }

        XCTAssertTrue(Calculations.buildExerciseHistoryIndex(history: [], currentUnit: .lbs).isEmpty)
    }

    func testBuildExerciseHistoryIndexPerformance200Workouts() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let anchor = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!

        let workouts: [WorkoutSession] = (0..<200).map { d in
            let date = cal.date(byAdding: .day, value: -d, to: anchor)!
            let unit: WeightUnit = (d % 2 == 0) ? .lbs : .kgs
            let exercises: [WorkoutExercise] = (0..<8).map { e in
                let base = Double(50 + e * 10 + (d % 12))
                return WorkoutExercise(
                    id: "ex_\(e)",
                    name: "Exercise \(e)",
                    muscleGroup: "chest",
                    unitSaved: unit,
                    sets: [
                        WorkoutSet(type: "Working", reps: 10, weight: base),
                        WorkoutSet(type: "Working", reps: 8, weight: base + 5),
                        WorkoutSet(type: "Working", reps: 6, weight: base + 10),
                    ]
                )
            }
            return WorkoutSession(
                id: "perf_w_\(d)",
                timestamp: DateParsing.isoString(from: date),
                duration: 3000,
                unitSaved: unit,
                exercises: exercises
            )
        }

        let start = CFAbsoluteTimeGetCurrent()
        let index = Calculations.buildExerciseHistoryIndex(history: workouts, currentUnit: .lbs)
        let elapsed = CFAbsoluteTimeGetCurrent() - start

        XCTAssertEqual(index.count, 8)
        XCTAssertLessThan(elapsed, 0.25, "Expected 200-workout index build < 0.25s, got \(elapsed)s")
    }

    // MARK: - Core Edge Cases (sortWorkouts, bodyweight 0lb, rest day, playingSet reorder/delete)

    func testSortWorkoutsEqualInvalidAndEmpty() {
        XCTAssertTrue(Calculations.sortWorkouts([]).isEmpty)

        let sameA = WorkoutSession(id: "a", timestamp: "2026-05-01T12:00:00Z")
        let sameB = WorkoutSession(id: "b", timestamp: "2026-05-01T12:00:00.000Z")
        let invalid1 = WorkoutSession(id: "inv1", timestamp: "zzz-bad")
        let invalid2 = WorkoutSession(id: "inv2", timestamp: "aaa-bad")
        let newest = WorkoutSession(id: "new", timestamp: "2026-06-01T12:00:00.000Z")

        let sorted = Calculations.sortWorkouts([invalid2, sameA, newest, invalid1, sameB])
        XCTAssertEqual(sorted.first?.id, "new")
        // Equal valid dates tie-break by timestamp descending; invalid dates sink to the end (.distantPast)
        XCTAssertEqual(Array(sorted.prefix(3)).map(\.id), ["new", "a", "b"])
        XCTAssertEqual(Array(sorted.suffix(2)).map(\.id), ["inv1", "inv2"])
    }

    func testBodyweightRestDayAndPlayingSetDeleteOrReorderEdgeCases() {
        // Bodyweight 0 lb set: 1RM / volume remain 0, ActiveSet.hasReps allows completion, and PR tracks by reps!
        let bwWorkoutSet = WorkoutSet(type: "Working", reps: 15, weight: 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: 0, reps: 15), 0)
        XCTAssertEqual(Calculations.calculateVolume(sets: [bwWorkoutSet]), 0)
        let bwEx = WorkoutExercise(id: "pushup", name: "Push Up", muscleGroup: "chest", sets: [bwWorkoutSet])
        let bwPR = Calculations.detectPersonalRecord(
            exercise: bwEx,
            set: bwWorkoutSet,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: [],
            currentExercises: [bwEx],
            unit: .lbs
        )
        XCTAssertNotNil(bwPR)
        XCTAssertEqual(bwPR?.isBodyweightRepPR, true)
        XCTAssertEqual(bwPR?.repPr, true)
        XCTAssertEqual(bwPR?.weightPr, false)
        XCTAssertEqual(bwPR?.rmPr, false)
        XCTAssertEqual(bwPR?.reps, 15)

        let bwActiveSet = ActiveSet(weightText: "0", repsText: "15")
        XCTAssertTrue(bwActiveSet.hasReps)

        // 0-exercise rest day properties
        let restSession = WorkoutSession(id: "rest_0", timestamp: "2026-06-15T12:00:00.000Z", duration: 0, exercises: [])
        XCTAssertTrue(restSession.isRestDay)
        XCTAssertEqual(RoutineColors.routineKey(for: restSession), RoutineColors.restKey)
        let restActive = ActiveWorkoutState(id: "wk_rest", startTimeMs: 1_000_000, routineName: "")
        XCTAssertEqual(
            LiveActivityLogic.miniWorkoutCopy(workout: restActive, playingSet: nil),
            MiniWorkoutCopy(heading: "Workout", detail: "Rest day")
        )

        // Playing set delete & reorder edge cases in LiveActivityLogic.planLiveAction
        let nowMs: Double = 1_700_000_000_000
        let bwActiveWorkout = ActiveWorkoutState(
            id: "wk_bw",
            startTimeMs: nowMs - 30_000,
            exercises: [
                ActiveExercise(id: "pushup", name: "Push Up", muscleGroup: "chest", sets: [bwActiveSet]),
                ActiveExercise(id: "dip", name: "Dip", muscleGroup: "chest", sets: [ActiveSet(weightText: "0", repsText: "12")]),
            ]
        )
        let completeBW = LiveActivityActionRecord(
            id: "act_bw",
            type: .complete,
            workoutId: "wk_bw",
            exerciseId: "pushup",
            exerciseIndex: 0,
            setIndex: 0,
            at: nowMs - 1000
        )
        // Playing bodyweight set completes cleanly even with 0 lb weight
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(
                completeBW,
                activeWorkout: bwActiveWorkout,
                playingSet: PlayingSetState(exerciseIndex: 0, setIndex: 0, startTimeMs: nowMs - 5000),
                lastSetCompletedAtMs: nil,
                nowMs: nowMs
            ),
            .complete(exerciseIndex: 0, setIndex: 0)
        )

        // If the exercise holding playingSet was deleted while action was queued -> set-missing
        let deletedExWorkout = ActiveWorkoutState(
            id: "wk_bw",
            startTimeMs: nowMs - 30_000,
            exercises: [
                ActiveExercise(id: "dip", name: "Dip", muscleGroup: "chest", sets: [ActiveSet(weightText: "0", repsText: "12")]),
            ]
        )
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(
                completeBW,
                activeWorkout: deletedExWorkout,
                playingSet: PlayingSetState(exerciseIndex: 0, setIndex: 0, startTimeMs: nowMs - 5000),
                lastSetCompletedAtMs: nil,
                nowMs: nowMs
            ),
            .skip(reason: "set-missing")
        )

        // If exercises were reordered while playingSet index was still stale (0), lookup resolves index 1 -> not-in-progress
        let reorderedWorkout = ActiveWorkoutState(
            id: "wk_bw",
            startTimeMs: nowMs - 30_000,
            exercises: [
                ActiveExercise(id: "dip", name: "Dip", muscleGroup: "chest", sets: [ActiveSet(weightText: "0", repsText: "12")]),
                ActiveExercise(id: "pushup", name: "Push Up", muscleGroup: "chest", sets: [bwActiveSet]),
            ]
        )
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(
                completeBW,
                activeWorkout: reorderedWorkout,
                playingSet: PlayingSetState(exerciseIndex: 0, setIndex: 0, startTimeMs: nowMs - 5000),
                lastSetCompletedAtMs: nil,
                nowMs: nowMs
            ),
            .skip(reason: "not-in-progress")
        )
        // Once playingSet follows the reordered index (1), completing succeeds at index 1
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(
                completeBW,
                activeWorkout: reorderedWorkout,
                playingSet: PlayingSetState(exerciseIndex: 1, setIndex: 0, startTimeMs: nowMs - 5000),
                lastSetCompletedAtMs: nil,
                nowMs: nowMs
            ),
            .complete(exerciseIndex: 1, setIndex: 0)
        )
    }

    @MainActor
    func testRemoveSetRestTimerAndGhostExerciseHandling() async {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TrackHitTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let persistence = PersistenceStore(baseDirectory: tempDir)
        let persistenceActor = PersistenceActor(store: persistence)
        let theme = ThemeStore(persistence: persistence, persistenceActor: persistenceActor)
        let store = WorkoutStore(themeStore: theme, persistence: persistence, persistenceActor: persistenceActor)
        store.plateSoundEnabled = false
        store.hapticsEnabled = false
        PlateAudioEngine.shared.isEnabled = false
        HapticEngine.isEnabled = false

        let bench = ExerciseTemplate(
            id: "bench",
            name: "Bench Press",
            muscleGroup: "chest",
            unitSaved: .lbs,
            defaultSets: [
                WorkoutSet(type: SetType.working.rawValue, reps: 10, weight: 135),
                WorkoutSet(type: SetType.working.rawValue, reps: 8, weight: 155),
                WorkoutSet(type: SetType.working.rawValue, reps: 6, weight: 175),
            ]
        )
        let curl = ExerciseTemplate(
            id: "curl",
            name: "Barbell Curl",
            muscleGroup: "arms",
            unitSaved: .lbs,
            defaultSets: [
                WorkoutSet(type: SetType.working.rawValue, reps: 12, weight: 65),
            ]
        )
        let routine = Routine(id: "r_test", name: "Push Test", exercises: [bench, curl])
        store.startWorkoutFromRoutine(routine)

        // Complete Set 0, then complete Set 1 (Set 1 starts the active rest timer)
        store.completeSet(exerciseIndex: 0, setIndex: 0)
        // Ensure Set 1 has a strictly newer completedAt timestamp than Set 0
        if var active = store.activeWorkout {
            active.exercises[0].sets[0].completedAt = (active.exercises[0].sets[0].completedAt ?? 1000) - 60_000
            store.activeWorkout = active
        }
        store.completeSet(exerciseIndex: 0, setIndex: 1)
        let activeRestAnchor = store.lastSetCompletedAtMs
        XCTAssertNotNil(activeRestAnchor)
        store.restTimer = 25

        // 1. Deleting OLDER completed Set 0 MUST preserve active rest timer & lastSetCompletedAtMs!
        store.removeSet(exerciseIndex: 0, setIndex: 0)
        XCTAssertEqual(store.lastSetCompletedAtMs, activeRestAnchor)
        XCTAssertEqual(store.restTimer, 25)
        XCTAssertEqual(store.clock.restTimer, 25)

        // 2. Deleting the MOST RECENT completed set (now at index 0) MUST cancel the active rest timer!
        store.removeSet(exerciseIndex: 0, setIndex: 0)
        XCTAssertNil(store.lastSetCompletedAtMs)
        XCTAssertEqual(store.restTimer, 0)
        XCTAssertEqual(store.clock.restTimer, 0)

        // 3. Delete the only set from Barbell Curl (exerciseIndex 1), then finish workout:
        //    finished session must NOT persist the 0-set ghost exercise!
        store.removeSet(exerciseIndex: 1, setIndex: 0)
        XCTAssertEqual(store.activeWorkout?.exercises[1].sets.count, 0)

        store.finishWorkout(auto: false)
        let saved = store.completedWorkout
        XCTAssertNotNil(saved)
        XCTAssertEqual(saved?.exercises.map(\.id), ["bench"])
        XCTAssertEqual(saved?.exercises.first?.sets.count, 1)
        XCTAssertFalse(saved?.isRestDay ?? true)

        await store.flushPersistence()
        try? FileManager.default.removeItem(at: tempDir)
    }
}
