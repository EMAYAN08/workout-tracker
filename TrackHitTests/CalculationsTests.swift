import XCTest
import TrackHitCore

final class CalculationsTests: XCTestCase {

    // MARK: - convertWeight

    func testConvertWeightLbsToKgsAndBack() {
        XCTAssertEqual(Calculations.convertWeight(100, from: .lbs, to: .kgs), 45.36, accuracy: 0.001)
        XCTAssertEqual(Calculations.convertWeight(225, from: .lbs, to: .kgs), 102.06, accuracy: 0.001)
        XCTAssertEqual(Calculations.convertWeight(100, from: .kgs, to: .lbs), 220.5, accuracy: 0.001)
        XCTAssertEqual(Calculations.convertWeight(45.36, from: .kgs, to: .lbs), 100.0, accuracy: 0.001)
        XCTAssertEqual(Calculations.convertWeight(0, from: .lbs, to: .kgs), 0)
    }

    func testConvertWeightSameUnitRoundingAndNonFinite() {
        XCTAssertEqual(Calculations.convertWeight(12.345, from: .kgs, to: .kgs), 12.35, accuracy: 0.0001)
        XCTAssertEqual(Calculations.convertWeight(12.344, from: .kgs, to: .kgs), 12.34, accuracy: 0.0001)
        XCTAssertEqual(Calculations.convertWeight(12.35, from: .lbs, to: .lbs), 12.4, accuracy: 0.0001)
        XCTAssertEqual(Calculations.convertWeight(12.34, from: .lbs, to: .lbs), 12.3, accuracy: 0.0001)
        XCTAssertEqual(Calculations.convertWeight(.nan, from: .lbs, to: .kgs), 0)
        XCTAssertEqual(Calculations.convertWeight(.infinity, from: .kgs, to: .lbs), 0)
    }

    // MARK: - calculate1RM

    func testCalculate1RMGuardsAndSingleRep() {
        XCTAssertEqual(Calculations.calculate1RM(weight: 0, reps: 5), 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: -100, reps: 5), 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: 100, reps: 0), 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: 100, reps: -3), 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: .nan, reps: 5), 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: 100, reps: .infinity), 0)
        XCTAssertEqual(Calculations.calculate1RM(weight: 225, reps: 1), 225)
        XCTAssertEqual(Calculations.calculate1RM(weight: 102.5, reps: 1), 102.5)
    }

    func testCalculate1RMBrzyckiAndEpleyFallback() {
        // Brzycki: 100 / (1.0278 - 0.0278 * 10) = 133.3688... -> 133
        XCTAssertEqual(Calculations.calculate1RM(weight: 100, reps: 10), 133)
        // Brzycki: 225 / (1.0278 - 0.0278 * 5) = 253.1503... -> 253
        XCTAssertEqual(Calculations.calculate1RM(weight: 225, reps: 5), 253)
        // High boundary still positive in Brzycki: reps = 36 -> denom = 0.027
        let at36 = Calculations.calculate1RM(weight: 100, reps: 36)
        XCTAssertTrue(at36.isFinite && at36 > 0)
        XCTAssertEqual(at36, 3704)

        // Epley fallback at reps >= 37 (no negative or NaN!)
        let at37 = Calculations.calculate1RM(weight: 100, reps: 37)
        XCTAssertTrue(at37.isFinite && at37 > 0)
        XCTAssertEqual(at37, 223)

        let at50 = Calculations.calculate1RM(weight: 100, reps: 50)
        XCTAssertTrue(at50.isFinite && at50 > 0)
        XCTAssertEqual(at50, 267)
    }

    // MARK: - getBest1RM

    func testGetBest1RMEmptyAndInvalidSets() {
        XCTAssertEqual(Calculations.getBest1RM(sets: []), 0)
        let invalidSets = [
            WorkoutSet(reps: 0, weight: 100),
            WorkoutSet(reps: 10, weight: 0),
            WorkoutSet(reps: -5, weight: 200),
            WorkoutSet(reps: 8, weight: -50),
            WorkoutSet(reps: .nan, weight: 135),
        ]
        XCTAssertEqual(Calculations.getBest1RM(sets: invalidSets), 0)
    }

    func testGetBest1RMPicksHighestValidSet() {
        let sets = [
            WorkoutSet(reps: 0, weight: 500),
            WorkoutSet(reps: 10, weight: 100), // 133
            WorkoutSet(reps: 5, weight: 225),  // 253
            WorkoutSet(reps: 1, weight: 240),  // 240
        ]
        XCTAssertEqual(Calculations.getBest1RM(sets: sets), 253)
    }

    // MARK: - calculateVolume

    func testCalculateVolumeWorkoutAndActiveSets() {
        let sets = [
            WorkoutSet(reps: 10, weight: 135),
            WorkoutSet(reps: 8, weight: 155),
            WorkoutSet(reps: .nan, weight: 100),
        ]
        XCTAssertEqual(Calculations.calculateVolume(sets: sets), 1350 + 1240, accuracy: 0.001)

        let activeSets = [
            ActiveSet(weightText: "100", repsText: "10", completedAt: 1000),
            ActiveSet(weightText: "150", repsText: "5", completedAt: nil),
            ActiveSet(weightText: "200", repsText: "3", completedAt: 0),
        ]
        XCTAssertEqual(Calculations.calculateVolume(activeSets: activeSets, completedOnly: false), 2350, accuracy: 0.001)
        XCTAssertEqual(Calculations.calculateVolume(activeSets: activeSets, completedOnly: true), 1000, accuracy: 0.001)
    }

    // MARK: - getPreviousPerformance

    func testGetPreviousPerformanceUnitConversionAndChronology() {
        XCTAssertNil(Calculations.getPreviousPerformance(exerciseId: "bench", history: [], currentUnit: .lbs))

        let olderHeavy = WorkoutSession(
            id: "w_old",
            timestamp: "2026-01-01T12:00:00.000Z",
            duration: 3600,
            unitSaved: .kgs,
            exercises: [
                WorkoutExercise(
                    id: "bench",
                    name: "Bench Press",
                    muscleGroup: "chest",
                    unitSaved: .kgs,
                    sets: [
                        WorkoutSet(reps: 5, weight: 100), // 220.5 lbs, e1RM ~248
                    ]
                )
            ]
        )
        let newerLighter = WorkoutSession(
            id: "w_new",
            timestamp: "2026-02-01T12:00:00.000Z",
            duration: 3200,
            unitSaved: .lbs,
            exercises: [
                WorkoutExercise(
                    id: "bench",
                    name: "Bench Press",
                    muscleGroup: "chest",
                    unitSaved: .lbs,
                    sets: [
                        WorkoutSet(reps: 8, weight: 185), // e1RM ~230
                        WorkoutSet(reps: 10, weight: 165),
                    ]
                )
            ]
        )

        // Pass unsorted history to verify date sorting
        let perf = Calculations.getPreviousPerformance(
            exerciseId: "bench",
            history: [olderHeavy, newerLighter],
            currentUnit: .lbs
        )
        XCTAssertNotNil(perf)
        XCTAssertEqual(perf?.lastSessionHeaviest ?? 0, 185, accuracy: 0.1)
        XCTAssertEqual(perf?.allTimePR ?? 0, 220.5, accuracy: 0.1)
        XCTAssertEqual(perf?.allTime1RM ?? 0, Calculations.calculate1RM(weight: 220.5, reps: 5), accuracy: 0.1)

        // Missing exercise returns nil
        XCTAssertNil(Calculations.getPreviousPerformance(exerciseId: "squat", history: [olderHeavy], currentUnit: .lbs))
    }

    // MARK: - getPreviousSets, lastDoneDate & relativeDaysLabel

    func testGetPreviousSetsSelectionConversionAndEmpty() {
        XCTAssertTrue(Calculations.getPreviousSets(exerciseId: "bench", history: [], currentUnit: .lbs).isEmpty)

        let oldest = WorkoutSession(
            id: "w_oldest",
            timestamp: "2026-01-01T12:00:00.000Z",
            duration: 2400,
            unitSaved: .lbs,
            exercises: [
                WorkoutExercise(
                    id: "bench",
                    name: "Bench",
                    muscleGroup: "chest",
                    sets: [WorkoutSet(type: "Working", reps: 10, weight: 135)]
                )
            ]
        )
        let recent = WorkoutSession(
            id: "w_recent",
            timestamp: "2026-02-10T12:00:00.000Z",
            duration: 3000,
            unitSaved: .kgs,
            exercises: [
                WorkoutExercise(
                    id: "bench",
                    name: "Bench",
                    muscleGroup: "chest",
                    sets: [
                        WorkoutSet(type: "Warmup", reps: 10, weight: 40, completedAt: 1000, restTimeTaken: 60),
                        WorkoutSet(type: "Working", reps: 5, weight: 100, completedAt: 2000, restTimeTaken: 120),
                    ]
                )
            ]
        )
        let newestEmptySets = WorkoutSession(
            id: "w_empty",
            timestamp: "2026-03-01T12:00:00.000Z",
            duration: 1200,
            unitSaved: .lbs,
            exercises: [WorkoutExercise(id: "bench", name: "Bench", muscleGroup: "chest", sets: [])]
        )

        let sets = Calculations.getPreviousSets(
            exerciseId: "bench",
            history: [oldest, newestEmptySets, recent],
            currentUnit: .lbs
        )
        XCTAssertEqual(sets.count, 2)
        XCTAssertEqual(sets[0].type, "Warmup")
        XCTAssertEqual(sets[0].reps, 10)
        XCTAssertEqual(sets[0].weight, 88.2, accuracy: 0.1)
        XCTAssertEqual(sets[0].restTimeTaken, 60)
        XCTAssertEqual(sets[1].type, "Working")
        XCTAssertEqual(sets[1].reps, 5)
        XCTAssertEqual(sets[1].weight, 220.5, accuracy: 0.1)
        XCTAssertEqual(sets[1].completedAt, 2000)

        XCTAssertTrue(Calculations.getPreviousSets(exerciseId: "deadlift", history: [recent], currentUnit: .kgs).isEmpty)
    }

    func testLastDoneDateAndRelativeDaysLabel() {
        let cal = nyCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let routine = Routine(id: "rt_push", name: "Push Day", exercises: [])

        XCTAssertNil(Calculations.lastDoneDate(forRoutine: routine, history: []))

        let olderIdMatch = makeSession(id: "old", year: 2026, month: 6, day: 1, calendar: cal)
        var older = olderIdMatch
        older.routineId = "rt_push"

        let newerNameMatch = makeSession(id: "new", year: 2026, month: 6, day: 12, calendar: cal)
        var newer = newerNameMatch
        newer.routineId = nil
        newer.routineName = "  push   day  "

        let other = WorkoutSession(id: "other", timestamp: "2026-06-14T12:00:00.000Z", routineId: "rt_pull", routineName: "Pull Day")
        let badDate = WorkoutSession(id: "bad", timestamp: "not-a-date", routineId: "rt_push")

        let found = Calculations.lastDoneDate(forRoutine: routine, history: [older, other, badDate, newer])
        XCTAssertEqual(found, newer.resolvedDate)
        XCTAssertNil(Calculations.lastDoneDate(forRoutine: Routine(id: "rt_legs", name: "Leg Day"), history: [older, newer, other]))

        let sameDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 7))!
        let yesterday = cal.date(from: DateComponents(year: 2026, month: 6, day: 14, hour: 23))!
        let threeDays = cal.date(from: DateComponents(year: 2026, month: 6, day: 12, hour: 12))!
        let thirteenDays = cal.date(from: DateComponents(year: 2026, month: 6, day: 2, hour: 12))!
        let fourteenDays = cal.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 12))!
        let ninetyDays = cal.date(byAdding: .day, value: -90, to: now)!
        let futureDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 16, hour: 12))!

        XCTAssertEqual(Calculations.relativeDaysLabel(since: sameDay, now: now, calendar: cal), "Today")
        XCTAssertEqual(Calculations.relativeDaysLabel(since: futureDay, now: now, calendar: cal), "Today")
        XCTAssertEqual(Calculations.relativeDaysLabel(since: yesterday, now: now, calendar: cal), "Yesterday")
        XCTAssertEqual(Calculations.relativeDaysLabel(since: threeDays, now: now, calendar: cal), "3d ago")
        XCTAssertEqual(Calculations.relativeDaysLabel(since: thirteenDays, now: now, calendar: cal), "13d ago")
        XCTAssertEqual(Calculations.relativeDaysLabel(since: fourteenDays, now: now, calendar: cal), "2w ago")
        XCTAssertEqual(Calculations.relativeDaysLabel(since: ninetyDays, now: now, calendar: cal), "3mo ago")
    }

    // MARK: - detectPersonalRecord

    func testDetectPersonalRecordWeightAndE1RMVariants() {
        let history = [
            WorkoutSession(
                id: "w1",
                timestamp: "2026-01-10T12:00:00.000Z",
                duration: 2400,
                unitSaved: .lbs,
                exercises: [
                    WorkoutExercise(
                        id: "bench",
                        name: "Barbell Bench Press",
                        muscleGroup: "chest",
                        sets: [WorkoutSet(reps: 10, weight: 100)] // maxW 100, e1RM 133
                    )
                ]
            )
        ]

        // Weight PR only (heavier single, lower e1RM)
        let weightOnlySet = WorkoutSet(reps: 1, weight: 110)
        let exWeight = WorkoutExercise(id: "bench", name: "Barbell Bench Press", muscleGroup: "chest", sets: [weightOnlySet])
        let weightPR = Calculations.detectPersonalRecord(
            exercise: exWeight,
            set: weightOnlySet,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: history,
            currentExercises: [exWeight],
            unit: .lbs
        )
        XCTAssertEqual(weightPR?.weightPr, true)
        XCTAssertEqual(weightPR?.rmPr, false)
        XCTAssertEqual(weightPR?.previousWeight, 100)
        XCTAssertEqual(weightPR?.previousE1rm, 133)

        // e1RM PR only (lighter weight, higher estimated 1RM)
        let rmOnlySet = WorkoutSet(reps: 15, weight: 95) // e1RM 95 / 0.6108 = 156
        let exRm = WorkoutExercise(id: "bench", name: "Barbell Bench Press", muscleGroup: "chest", sets: [rmOnlySet])
        let rmPR = Calculations.detectPersonalRecord(
            exercise: exRm,
            set: rmOnlySet,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: history,
            currentExercises: [exRm],
            unit: .lbs
        )
        XCTAssertEqual(rmPR?.weightPr, false)
        XCTAssertEqual(rmPR?.rmPr, true)

        // Beaten / tied returns nil
        let tiedSet = WorkoutSet(reps: 10, weight: 100)
        let exTied = WorkoutExercise(id: "bench", name: "Barbell Bench Press", muscleGroup: "chest", sets: [tiedSet])
        XCTAssertNil(Calculations.detectPersonalRecord(
            exercise: exTied,
            set: tiedSet,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: history,
            currentExercises: [exTied],
            unit: .lbs
        ))

        // Invalid reps/weight returns nil
        let invalidSet = WorkoutSet(reps: 0, weight: 300)
        XCTAssertNil(Calculations.detectPersonalRecord(
            exercise: exTied,
            set: invalidSet,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: history,
            currentExercises: [exTied],
            unit: .lbs
        ))
    }

    func testDetectPersonalRecordActiveSetIntraWorkoutAndIgnoresUncompleted() {
        let earlierCompleted = ActiveSet(weightText: "200", repsText: "5", completedAt: 1000) // e1RM 225
        let earlierUncompleted = ActiveSet(weightText: "300", repsText: "5", completedAt: nil)
        let candidateBeats = ActiveSet(weightText: "205", repsText: "5", completedAt: nil) // beats 200x5, ignores uncompleted 300x5
        let candidateLoses = ActiveSet(weightText: "190", repsText: "5", completedAt: nil)

        let ex1 = ActiveExercise(
            id: "squat",
            name: "Squat",
            muscleGroup: "legs",
            sets: [earlierCompleted, earlierUncompleted, candidateBeats]
        )
        let pr = Calculations.detectPersonalRecord(
            exercise: ex1,
            set: candidateBeats,
            setIndex: 2,
            currentExerciseIndex: 0,
            history: [],
            currentExercises: [ex1],
            unit: .lbs
        )
        XCTAssertEqual(pr?.weightPr, true)
        XCTAssertEqual(pr?.rmPr, true)
        XCTAssertEqual(pr?.previousWeight, 200)

        let ex2 = ActiveExercise(
            id: "squat",
            name: "Squat",
            muscleGroup: "legs",
            sets: [earlierCompleted, candidateLoses]
        )
        XCTAssertNil(Calculations.detectPersonalRecord(
            exercise: ex2,
            set: candidateLoses,
            setIndex: 1,
            currentExerciseIndex: 0,
            history: [],
            currentExercises: [ex2],
            unit: .lbs
        ))

        // Checking an already-completed set ignores itself
        let selfCheck = Calculations.detectPersonalRecord(
            exercise: ex1,
            set: earlierCompleted,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: [],
            currentExercises: [ex1],
            unit: .lbs
        )
        XCTAssertEqual(selfCheck?.weightPr, true)
        XCTAssertEqual(selfCheck?.previousWeight, 0)
    }

    func testBodyweightTrackingAndTransitionToWeighted() {
        // Phase 1: Pure bodyweight Pull-Ups (weight == 0)
        let bwSession1 = WorkoutSession(
            id: "bw_1",
            timestamp: "2026-01-05T12:00:00.000Z",
            duration: 1800,
            unitSaved: .lbs,
            exercises: [
                WorkoutExercise(
                    id: "pullup",
                    name: "Pull Up",
                    muscleGroup: "back",
                    sets: [
                        WorkoutSet(reps: 10, weight: 0),
                        WorkoutSet(reps: 8, weight: 0),
                        WorkoutSet(reps: 7, weight: 0),
                    ]
                )
            ]
        )
        let bwSession2 = WorkoutSession(
            id: "bw_2",
            timestamp: "2026-01-12T12:00:00.000Z",
            duration: 1800,
            unitSaved: .lbs,
            exercises: [
                WorkoutExercise(
                    id: "pullup",
                    name: "Pull Up",
                    muscleGroup: "back",
                    sets: [
                        WorkoutSet(reps: 12, weight: 0),
                        WorkoutSet(reps: 10, weight: 0),
                        WorkoutSet(reps: 9, weight: 0),
                    ]
                )
            ]
        )

        let bwPerf = Calculations.getPreviousPerformance(
            exerciseId: "pullup",
            history: [bwSession1, bwSession2],
            currentUnit: .lbs
        )
        XCTAssertNotNil(bwPerf)
        XCTAssertEqual(bwPerf?.isBodyweightOnly, true)
        XCTAssertEqual(bwPerf?.allTimePR, 0)
        XCTAssertEqual(bwPerf?.allTimeBestReps, 12)
        XCTAssertEqual(bwPerf?.lastSessionBestReps, 12)
        XCTAssertEqual(bwPerf?.lastSessionTotalReps, 31)
        XCTAssertEqual(bwPerf?.allTimeBestSessionReps, 31)

        // Parity with buildExerciseHistoryIndex
        let bwIndex = Calculations.buildExerciseHistoryIndex(history: [bwSession1, bwSession2], currentUnit: .lbs)
        XCTAssertEqual(bwIndex["pullup"]?.performance, bwPerf)

        // Bodyweight Rep PR: 14 reps beats prior 12 reps
        let set14 = ActiveSet(weightText: "", repsText: "14")
        let pullupActive = ActiveExercise(id: "pullup", name: "Pull Up", muscleGroup: "back", sets: [set14])
        let repPR = Calculations.detectPersonalRecord(
            exercise: pullupActive,
            set: set14,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: [bwSession1, bwSession2],
            currentExercises: [pullupActive],
            unit: .lbs
        )
        XCTAssertNotNil(repPR)
        XCTAssertEqual(repPR?.isBodyweightRepPR, true)
        XCTAssertEqual(repPR?.repPr, true)
        XCTAssertEqual(repPR?.weightPr, false)
        XCTAssertEqual(repPR?.rmPr, false)
        XCTAssertEqual(repPR?.reps, 14)
        XCTAssertEqual(repPR?.previousReps, 12)

        // Tied bodyweight set (12 reps) returns nil
        let set12 = ActiveSet(weightText: "0", repsText: "12")
        let pullupTied = ActiveExercise(id: "pullup", name: "Pull Up", muscleGroup: "back", sets: [set12])
        XCTAssertNil(Calculations.detectPersonalRecord(
            exercise: pullupTied,
            set: set12,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: [bwSession1, bwSession2],
            currentExercises: [pullupTied],
            unit: .lbs
        ))

        // Phase 2: User later adds weight (+25 lbs x 8 weighted pull-ups!) -> immediately tracks weight & e1RM!
        let weightedSet = ActiveSet(weightText: "25", repsText: "8")
        let pullupWeighted = ActiveExercise(id: "pullup", name: "Pull Up", muscleGroup: "back", sets: [weightedSet])
        let transitionPR = Calculations.detectPersonalRecord(
            exercise: pullupWeighted,
            set: weightedSet,
            setIndex: 0,
            currentExerciseIndex: 0,
            history: [bwSession1, bwSession2],
            currentExercises: [pullupWeighted],
            unit: .lbs
        )
        XCTAssertNotNil(transitionPR)
        XCTAssertEqual(transitionPR?.isBodyweightRepPR, false)
        XCTAssertEqual(transitionPR?.weightPr, true)
        XCTAssertEqual(transitionPR?.rmPr, true)
        XCTAssertEqual(transitionPR?.weight, 25)
        XCTAssertEqual(transitionPR?.previousWeight, 0)

        // Once weighted session is saved, PreviousPerformance flips isBodyweightOnly -> false while preserving rep records
        let weightedSession = WorkoutSession(
            id: "bw_3",
            timestamp: "2026-01-19T12:00:00.000Z",
            duration: 1800,
            unitSaved: .lbs,
            exercises: [
                WorkoutExercise(
                    id: "pullup",
                    name: "Pull Up",
                    muscleGroup: "back",
                    sets: [
                        WorkoutSet(reps: 8, weight: 25),
                        WorkoutSet(reps: 8, weight: 25),
                    ]
                )
            ]
        )
        let mixedPerf = Calculations.getPreviousPerformance(
            exerciseId: "pullup",
            history: [bwSession1, bwSession2, weightedSession],
            currentUnit: .lbs
        )
        XCTAssertEqual(mixedPerf?.isBodyweightOnly, false)
        XCTAssertEqual(mixedPerf?.allTimePR, 25)
        XCTAssertEqual(mixedPerf?.lastSessionHeaviest, 25)
        XCTAssertEqual(mixedPerf?.allTimeBestReps, 12)
        XCTAssertEqual(mixedPerf?.lastSessionTotalReps, 16)
        XCTAssertEqual(Calculations.formatReps(12), "12")
        XCTAssertEqual(Calculations.formatReps(12.5), "12.5")
    }

    // MARK: - calculateStreaks

    private func nyCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        return cal
    }

    private func makeSession(id: String, year: Int, month: Int, day: Int, hour: Int = 18, calendar: Calendar) -> WorkoutSession {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
        return WorkoutSession(id: id, timestamp: DateParsing.isoString(from: date), duration: 1800)
    }

    func testCalculateStreaksLifecycleAndEmpty() {
        let cal = nyCalendar()
        let today = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!

        XCTAssertEqual(Calculations.calculateStreaks(history: [], now: today, calendar: cal), StreakStats(current: 0, best: 0))

        let badOnly = [WorkoutSession(id: "bad", timestamp: "not-a-date", duration: 100)]
        XCTAssertEqual(Calculations.calculateStreaks(history: badOnly, now: today, calendar: cal), StreakStats(current: 0, best: 0))

        // Ending today (with duplicate workout on same day)
        let endingToday = [
            makeSession(id: "1", year: 2026, month: 6, day: 15, hour: 9, calendar: cal),
            makeSession(id: "1b", year: 2026, month: 6, day: 15, hour: 19, calendar: cal),
            makeSession(id: "2", year: 2026, month: 6, day: 14, calendar: cal),
            makeSession(id: "3", year: 2026, month: 6, day: 13, calendar: cal),
        ]
        XCTAssertEqual(Calculations.calculateStreaks(history: endingToday, now: today, calendar: cal), StreakStats(current: 3, best: 3))

        // Ending yesterday keeps current streak alive
        let endingYesterday = [
            makeSession(id: "1", year: 2026, month: 6, day: 14, calendar: cal),
            makeSession(id: "2", year: 2026, month: 6, day: 13, calendar: cal),
        ]
        XCTAssertEqual(Calculations.calculateStreaks(history: endingYesterday, now: today, calendar: cal), StreakStats(current: 2, best: 2))

        // Broken current streak, best > current
        let broken = [
            makeSession(id: "1", year: 2026, month: 6, day: 12, calendar: cal),
            makeSession(id: "2", year: 2026, month: 6, day: 11, calendar: cal),
            makeSession(id: "3", year: 2026, month: 6, day: 10, calendar: cal),
            makeSession(id: "4", year: 2026, month: 6, day: 9, calendar: cal),
        ]
        XCTAssertEqual(Calculations.calculateStreaks(history: broken, now: today, calendar: cal), StreakStats(current: 0, best: 4))

        // Best > current with active tail
        let bestGtCurrent = [
            makeSession(id: "c1", year: 2026, month: 6, day: 15, calendar: cal),
            makeSession(id: "c2", year: 2026, month: 6, day: 14, calendar: cal),
            makeSession(id: "b1", year: 2026, month: 6, day: 5, calendar: cal),
            makeSession(id: "b2", year: 2026, month: 6, day: 4, calendar: cal),
            makeSession(id: "b3", year: 2026, month: 6, day: 3, calendar: cal),
            makeSession(id: "b4", year: 2026, month: 6, day: 2, calendar: cal),
            makeSession(id: "b5", year: 2026, month: 6, day: 1, calendar: cal),
        ]
        XCTAssertEqual(Calculations.calculateStreaks(history: bestGtCurrent, now: today, calendar: cal), StreakStats(current: 2, best: 5))
    }

    func testCalculateStreaksAcrossDSTSpringForwardAndFallBack() {
        let cal = nyCalendar()

        // US spring-forward 2026-03-08 (23-hour day in America/New_York)
        let springNow = cal.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 12))!
        let springSessions = [
            makeSession(id: "s1", year: 2026, month: 3, day: 7, hour: 20, calendar: cal),
            makeSession(id: "s2", year: 2026, month: 3, day: 8, hour: 20, calendar: cal),
            makeSession(id: "s3", year: 2026, month: 3, day: 9, hour: 8, calendar: cal),
        ]
        XCTAssertEqual(
            Calculations.calculateStreaks(history: springSessions, now: springNow, calendar: cal),
            StreakStats(current: 3, best: 3)
        )

        // US fall-back 2026-11-01 (25-hour day in America/New_York)
        let fallNow = cal.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 12))!
        let fallSessions = [
            makeSession(id: "f1", year: 2026, month: 10, day: 31, hour: 22, calendar: cal),
            makeSession(id: "f2", year: 2026, month: 11, day: 1, hour: 1, calendar: cal),
            makeSession(id: "f3", year: 2026, month: 11, day: 2, hour: 7, calendar: cal),
        ]
        XCTAssertEqual(
            Calculations.calculateStreaks(history: fallSessions, now: fallNow, calendar: cal),
            StreakStats(current: 3, best: 3)
        )
    }

    // MARK: - Formatting & Sorting

    func testFormatWeightAndFormatDuration() {
        XCTAssertEqual(Calculations.formatWeight(135, unit: .lbs), "135")
        XCTAssertEqual(Calculations.formatWeight(135.25, unit: .lbs), "135.3")
        XCTAssertEqual(Calculations.formatWeight(60.50, unit: .kgs), "60.5")
        XCTAssertEqual(Calculations.formatWeight(60.25, unit: .kgs), "60.25")
        XCTAssertEqual(Calculations.formatWeight(.nan, unit: .kgs), "0")

        XCTAssertEqual(Calculations.formatDuration(-5), "00:00")
        XCTAssertEqual(Calculations.formatDuration(0), "00:00")
        XCTAssertEqual(Calculations.formatDuration(65), "01:05")
        XCTAssertEqual(Calculations.formatDuration(3600), "1:00:00")
        XCTAssertEqual(Calculations.formatDuration(3725), "1:02:05")
    }

    func testSortWorkoutsDescendingByTimestamp() {
        let a = WorkoutSession(id: "a", timestamp: "2026-01-01T10:00:00.000Z")
        let b = WorkoutSession(id: "b", timestamp: "2026-03-01T10:00:00.000Z")
        let c = WorkoutSession(id: "c", timestamp: "2026-02-01T10:00:00.000Z")
        XCTAssertEqual(Calculations.sortWorkouts([a, b, c]).map(\.id), ["b", "c", "a"])
    }
}
