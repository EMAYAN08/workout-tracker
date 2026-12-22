import XCTest
import TrackHitCore

final class LiveActivityAndWidgetTests: XCTestCase {

    private func sampleWorkout(startTimeMs: Double = 1_000_000) -> ActiveWorkoutState {
        ActiveWorkoutState(
            id: "wk_live_1",
            startTimeMs: startTimeMs,
            routineId: "rt_push",
            routineName: "Push Day",
            exercises: [
                ActiveExercise(
                    id: "ex_bench",
                    name: "Bench Press",
                    muscleGroup: "chest",
                    sets: [
                        ActiveSet(weightText: "135", repsText: "10", completedAt: 1_001_000),
                        ActiveSet(weightText: "155", repsText: "8", completedAt: nil),
                    ]
                ),
                ActiveExercise(
                    id: "ex_ohp",
                    name: "Overhead Press",
                    muscleGroup: "shoulders",
                    sets: [
                        ActiveSet(weightText: "95", repsText: "8", completedAt: 1_002_000),
                        ActiveSet(weightText: "105", repsText: "6", completedAt: nil),
                    ]
                ),
            ]
        )
    }

    // MARK: - findNextIncompleteSet

    func testFindNextIncompleteSetFollowsMostRecentlyCompletedExercise() {
        XCTAssertNil(LiveActivityLogic.findNextIncompleteSet(in: nil))

        // ex_ohp has completedAt=1_002_000 > ex_bench completedAt=1_001_000
        let next = LiveActivityLogic.findNextIncompleteSet(in: sampleWorkout())
        XCTAssertEqual(next?.exerciseIndex, 1)
        XCTAssertEqual(next?.setIndex, 1)
        XCTAssertEqual(next?.name, "Overhead Press")
        XCTAssertEqual(next?.setNumber, 2)
        XCTAssertEqual(next?.setLabel, "Set 2")

        // When ex_ohp finishes, falls back to list order (ex_bench set 2)
        var finishedOhp = sampleWorkout()
        finishedOhp.exercises[1].sets[1].completedAt = 1_003_000
        let fallback = LiveActivityLogic.findNextIncompleteSet(in: finishedOhp)
        XCTAssertEqual(fallback?.exerciseIndex, 0)
        XCTAssertEqual(fallback?.setIndex, 1)
        XCTAssertEqual(fallback?.name, "Bench Press")

        // When everything is done, returns nil
        var allDone = finishedOhp
        allDone.exercises[0].sets[1].completedAt = 1_004_000
        XCTAssertNil(LiveActivityLogic.findNextIncompleteSet(in: allDone))
    }

    // MARK: - buildLiveActivityPayload

    func testBuildLiveActivityPayloadStatesAndLookahead() {
        XCTAssertEqual(LiveActivityLogic.autoFinishSeconds, 9000)
        XCTAssertEqual(LiveActivityLogic.maxWorkoutAgeMs, 12 * 60 * 60 * 1000)

        let startMs: Double = 1_700_000_000_000
        let workout = sampleWorkout(startTimeMs: startMs)

        // Abandoned (>12h) returns nil
        XCTAssertNil(LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: workout,
            lastSetCompletedAtMs: nil,
            restTargetSec: 90,
            playingSet: nil,
            unit: .lbs,
            nowMs: startMs + LiveActivityLogic.maxWorkoutAgeMs + 1
        ))

        // Idle
        let idle = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: workout,
            lastSetCompletedAtMs: nil,
            restTargetSec: 90,
            playingSet: nil,
            unit: .lbs,
            nowMs: startMs + 60_000
        )
        XCTAssertNotNil(idle)
        XCTAssertNil(idle?.state.setStart)
        XCTAssertNil(idle?.state.restStart)
        XCTAssertNil(idle?.state.restEnd)
        XCTAssertEqual(idle?.state.restOver, false)
        XCTAssertEqual(idle?.staleAtMs, 0)
        XCTAssertEqual(idle?.state.exerciseName, "Overhead Press")
        XCTAssertEqual(idle?.state.detail, "105 lbs × 6")
        XCTAssertEqual(idle?.state.hasNext, true)
        XCTAssertEqual(idle?.state.nextExerciseName, "Bench Press")
        XCTAssertEqual(idle?.state.nextDetail, "155 lbs × 8")

        // In set
        let playing = PlayingSetState(exerciseIndex: 0, setIndex: 1, startTimeMs: startMs + 30_000)
        let inSet = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: workout,
            lastSetCompletedAtMs: startMs + 10_000,
            restTargetSec: 90,
            playingSet: playing,
            unit: .lbs,
            nowMs: startMs + 40_000
        )
        XCTAssertEqual(inSet?.state.setStart, (startMs + 30_000) / 1000.0)
        XCTAssertNil(inSet?.state.restStart)
        XCTAssertEqual(inSet?.state.exerciseName, "Bench Press")

        // Resting
        let lastDone = startMs + 50_000
        let resting = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: workout,
            lastSetCompletedAtMs: lastDone,
            restTargetSec: 90,
            playingSet: nil,
            unit: .lbs,
            nowMs: lastDone + 30_000
        )
        let expectedEnd = lastDone + 90_000
        XCTAssertEqual(resting?.state.restStart, lastDone / 1000.0)
        XCTAssertEqual(resting?.state.restEnd, expectedEnd / 1000.0)
        XCTAssertEqual(resting?.state.restOver, false)
        XCTAssertEqual(resting?.staleAtMs, expectedEnd)
        XCTAssertEqual(LiveActivityLogic.msUntilRestEnd(payload: resting, nowMs: lastDone + 30_000), 60_000)

        // Rest over
        let restOver = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: workout,
            lastSetCompletedAtMs: lastDone,
            restTargetSec: 90,
            playingSet: nil,
            unit: .lbs,
            nowMs: expectedEnd + 5_000
        )
        XCTAssertEqual(restOver?.state.restOver, true)
        XCTAssertEqual(restOver?.staleAtMs, 0)
        XCTAssertNil(LiveActivityLogic.msUntilRestEnd(payload: restOver, nowMs: expectedEnd + 5_000))

        // Empty exercises
        let emptyWorkout = ActiveWorkoutState(id: "wk_empty", startTimeMs: startMs, routineName: "Empty")
        let emptyPayload = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: emptyWorkout,
            lastSetCompletedAtMs: nil,
            restTargetSec: 90,
            playingSet: nil,
            nowMs: startMs + 1000
        )
        XCTAssertEqual(emptyPayload?.state.hasTarget, false)
        XCTAssertEqual(emptyPayload?.state.exerciseName, "No exercises yet")

        // All sets done
        var doneWorkout = sampleWorkout(startTimeMs: startMs)
        doneWorkout.exercises[0].sets[1].completedAt = startMs + 2000
        doneWorkout.exercises[1].sets[1].completedAt = startMs + 3000
        let donePayload = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: doneWorkout,
            lastSetCompletedAtMs: startMs + 3000,
            restTargetSec: 90,
            playingSet: nil,
            nowMs: startMs + 4000
        )
        XCTAssertEqual(donePayload?.state.hasTarget, false)
        XCTAssertEqual(donePayload?.state.detail, "All sets done")
    }

    // MARK: - parsePendingActions & planLiveAction

    func testParsePendingActionsDedupesSortsAndSkipsMalformed() {
        let raw = """
        [
          {"id":"a2","type":"complete","workoutId":"wk1","exerciseId":"e1","exerciseIndex":0,"setIndex":0,"at":200},
          {"id":"a1","type":"start","workoutId":"wk1","exerciseId":"e1","exerciseIndex":0,"setIndex":0,"at":100},
          {"id":"a1","type":"start","workoutId":"wk1","exerciseId":"e1","exerciseIndex":0,"setIndex":0,"at":150},
          {"bad":true},
          "not-an-object",
          {"id":"a3","type":"bogus","workoutId":"wk1","at":300}
        ]
        """
        var seen = Set<String>()
        let actions = LiveActivityLogic.parsePendingActions(rawJSON: raw, seenIds: &seen)
        XCTAssertEqual(actions.map(\.id), ["a1", "a2"])
        XCTAssertEqual(actions.map(\.type), [.start, .complete])

        // Second parse skips already-seen IDs
        let second = LiveActivityLogic.parsePendingActions(rawJSON: raw, seenIds: &seen)
        XCTAssertTrue(second.isEmpty)

        // String-array overload
        var seen2 = Set<String>()
        let arrActions = LiveActivityLogic.parsePendingActions(
            jsonStrings: [
                #"{"id":"s2","type":"skipRest","workoutId":"wk1","at":50}"#,
                "invalid",
                #"{"id":"s1","type":"cancelSet","workoutId":"wk1","at":10}"#,
            ],
            seenIds: &seen2
        )
        XCTAssertEqual(arrActions.map(\.id), ["s1", "s2"])
    }

    func testPlanLiveActionValidAndSkipCasesIncludingReorder() {
        let nowMs: Double = 1_700_000_000_000
        let workout = sampleWorkout(startTimeMs: nowMs - 60_000)

        // Reordered lookup: exerciseIndex says 0, but exerciseId is "ex_ohp" (now at index 1)
        let startReordered = LiveActivityActionRecord(
            id: "1",
            type: .start,
            workoutId: "wk_live_1",
            exerciseId: "ex_ohp",
            exerciseIndex: 0,
            setIndex: 1,
            at: nowMs - 1000
        )
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(startReordered, activeWorkout: workout, playingSet: nil, lastSetCompletedAtMs: nil, nowMs: nowMs),
            .start(exerciseIndex: 1, setIndex: 1)
        )

        // Complete valid
        let playing = PlayingSetState(exerciseIndex: 1, setIndex: 1, startTimeMs: nowMs - 5000)
        let complete = LiveActivityActionRecord(id: "2", type: .complete, workoutId: "wk_live_1", exerciseId: "ex_ohp", exerciseIndex: 1, setIndex: 1, at: nowMs - 1000)
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(complete, activeWorkout: workout, playingSet: playing, lastSetCompletedAtMs: nil, nowMs: nowMs),
            .complete(exerciseIndex: 1, setIndex: 1)
        )

        // Cancel valid
        let cancel = LiveActivityActionRecord(id: "3", type: .cancelSet, workoutId: "wk_live_1", exerciseId: "ex_ohp", exerciseIndex: 1, setIndex: 1, at: nowMs - 1000)
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(cancel, activeWorkout: workout, playingSet: playing, lastSetCompletedAtMs: nil, nowMs: nowMs),
            .cancelSet(exerciseIndex: 1, setIndex: 1)
        )

        // Skip rest valid
        let skipRest = LiveActivityActionRecord(id: "4", type: .skipRest, workoutId: "wk_live_1", at: nowMs - 1000)
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(skipRest, activeWorkout: workout, playingSet: nil, lastSetCompletedAtMs: nowMs - 10_000, nowMs: nowMs),
            .skipRest
        )

        // Skip reasons
        XCTAssertEqual(LiveActivityLogic.planLiveAction(skipRest, activeWorkout: nil, playingSet: nil, lastSetCompletedAtMs: nowMs - 10_000, nowMs: nowMs), .skip(reason: "no-workout"))
        let wrongWorkout = LiveActivityActionRecord(id: "5", type: .skipRest, workoutId: "other", at: nowMs - 1000)
        XCTAssertEqual(LiveActivityLogic.planLiveAction(wrongWorkout, activeWorkout: workout, playingSet: nil, lastSetCompletedAtMs: nowMs - 10_000, nowMs: nowMs), .skip(reason: "other-workout"))
        let expired = LiveActivityActionRecord(id: "6", type: .skipRest, workoutId: "wk_live_1", at: nowMs - LiveActivityLogic.actionMaxAgeMs - 1)
        XCTAssertEqual(LiveActivityLogic.planLiveAction(expired, activeWorkout: workout, playingSet: nil, lastSetCompletedAtMs: nowMs - 10_000, nowMs: nowMs), .skip(reason: "expired"))
        XCTAssertEqual(LiveActivityLogic.planLiveAction(skipRest, activeWorkout: workout, playingSet: nil, lastSetCompletedAtMs: nil, nowMs: nowMs), .skip(reason: "not-resting"))

        let doneSet = LiveActivityActionRecord(id: "7", type: .start, workoutId: "wk_live_1", exerciseId: "ex_bench", exerciseIndex: 0, setIndex: 0, at: nowMs - 1000)
        XCTAssertEqual(LiveActivityLogic.planLiveAction(doneSet, activeWorkout: workout, playingSet: nil, lastSetCompletedAtMs: nil, nowMs: nowMs), .skip(reason: "already-completed"))
        XCTAssertEqual(LiveActivityLogic.planLiveAction(startReordered, activeWorkout: workout, playingSet: playing, lastSetCompletedAtMs: nil, nowMs: nowMs), .skip(reason: "already-started"))

        let otherPlaying = PlayingSetState(exerciseIndex: 0, setIndex: 1, startTimeMs: nowMs - 5000)
        XCTAssertEqual(LiveActivityLogic.planLiveAction(startReordered, activeWorkout: workout, playingSet: otherPlaying, lastSetCompletedAtMs: nil, nowMs: nowMs), .skip(reason: "other-set-in-progress"))

        let noRepsWorkout = ActiveWorkoutState(
            id: "wk_noreps",
            startTimeMs: nowMs - 10_000,
            exercises: [ActiveExercise(id: "e1", name: "Plank", muscleGroup: "core", sets: [ActiveSet(weightText: "0", repsText: "")])]
        )
        let completeNoReps = LiveActivityActionRecord(id: "8", type: .complete, workoutId: "wk_noreps", exerciseId: "e1", exerciseIndex: 0, setIndex: 0, at: nowMs - 500)
        XCTAssertEqual(
            LiveActivityLogic.planLiveAction(
                completeNoReps,
                activeWorkout: noRepsWorkout,
                playingSet: PlayingSetState(exerciseIndex: 0, setIndex: 0, startTimeMs: nowMs - 2000),
                lastSetCompletedAtMs: nil,
                nowMs: nowMs
            ),
            .skip(reason: "no-reps")
        )
    }

    // MARK: - WidgetSnapshotBuilder

    private func utcMondayCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        cal.firstWeekday = 2
        return cal
    }

    func testWidgetSnapshotGridDayCodesStatsStreakAndMidnight() throws {
        let cal = utcMondayCalendar()
        // 2026-06-15 is a Monday; with 27 weeks, start is 26*7=182 days earlier -> length 183
        let today = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let ex = [WorkoutExercise(id: "bench", name: "Bench", muscleGroup: "chest")]

        let workouts = [
            // Today has both rest and work -> work ("1") wins!
            WorkoutSession(id: "r_today", timestamp: "2026-06-15T08:00:00.000Z", exercises: []),
            WorkoutSession(id: "w_today", timestamp: "2026-06-15T18:00:00.000Z", exercises: ex),
            // Yesterday is rest day -> preserves streak!
            WorkoutSession(id: "r_yday", timestamp: "2026-06-14T10:00:00.000Z", exercises: []),
            // Two days ago is work
            WorkoutSession(id: "w_2", timestamp: "2026-06-13T10:00:00.000Z", exercises: ex),
            // Three days ago is empty -> breaks streak at 2!
            WorkoutSession(id: "w_4", timestamp: "2026-06-11T10:00:00.000Z", exercises: ex),
        ]

        let palette = ThemeTokens.resolvePalette(scheme: .dark)
        let snap = WidgetSnapshotBuilder.buildWidgetSnapshot(
            workoutHistory: workouts,
            palette: palette,
            now: today,
            weeks: 27,
            calendar: cal
        )

        XCTAssertEqual(snap.v, 1)
        XCTAssertEqual(snap.days.count, 26 * 7 + 1)
        XCTAssertEqual(snap.startDate, "2025-12-15")
        XCTAssertEqual(snap.endDate, "2026-06-15")
        // Verify startDate is a Monday in the test calendar timezone
        let fmt = DateFormatter()
        fmt.calendar = cal
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = cal.timeZone
        fmt.dateFormat = "yyyy-MM-dd"
        let startDate = try XCTUnwrap(fmt.date(from: snap.startDate))
        XCTAssertEqual(cal.component(.weekday, from: startDate), 2)
        // Tail codes: ..., 06-11('1'), 06-12('0'), 06-13('1'), 06-14('2'), 06-15('1')
        XCTAssertTrue(snap.days.hasSuffix("10121"))
        XCTAssertTrue(snap.hasData)
        XCTAssertEqual(snap.totalWorkouts, 3)
        XCTAssertEqual(snap.streak, 2) // rest day preserves streak without adding workout count
        XCTAssertEqual(snap.activeDays, 3)
        XCTAssertGreaterThan(snap.score, 0)
        XCTAssertLessThanOrEqual(snap.score, 100)

        let noon = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12, minute: 0, second: 0))!
        XCTAssertEqual(WidgetSnapshotBuilder.msUntilNextMidnight(from: noon, calendar: cal), 12 * 3600 * 1000, accuracy: 1)
        let late = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 23, minute: 59, second: 30))!
        XCTAssertEqual(WidgetSnapshotBuilder.msUntilNextMidnight(from: late, calendar: cal), 30_000, accuracy: 1)
    }
}
