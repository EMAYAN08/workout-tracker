import XCTest
import TrackHitCore

final class RoutineColorsAndChartTests: XCTestCase {

    // MARK: - RoutineColors

    func testRoutineColorsPaletteAndOrderAssignment() {
        XCTAssertEqual(RoutineColors.palette.count, 12)

        let routines = (0..<14).map { Routine(id: "r\($0)", name: "Routine  \($0)", exercises: []) }
        let resolver = RoutineColorResolver(routines: routines, restColor: "#111111", customColor: "#222222")

        XCTAssertEqual(resolver.color(forKey: "id:r0"), RoutineColors.palette[0])
        XCTAssertEqual(resolver.color(forKey: "id:r5"), RoutineColors.palette[5])
        XCTAssertEqual(resolver.color(forKey: "id:r12"), RoutineColors.palette[0]) // wraparound
        XCTAssertEqual(resolver.color(forKey: "name:routine 3"), RoutineColors.palette[3])
        XCTAssertEqual(resolver.color(forKey: RoutineColors.restKey), "#111111")
        XCTAssertEqual(resolver.color(forKey: RoutineColors.customKey), "#222222")
        XCTAssertEqual(resolver.color(forKey: ""), "#222222")
    }

    func testDeletedRoutineHashFallbackPrefersUnusedSlot() {
        let routines = [
            Routine(id: "r0", name: "Push", exercises: []),
            Routine(id: "r1", name: "Pull", exercises: []),
            Routine(id: "r2", name: "Legs", exercises: []),
        ]
        let resolver = RoutineColorResolver(routines: routines)
        let usedColors = Set(RoutineColors.palette.prefix(3))

        // Try multiple deleted routine IDs; each must land on an unused slot
        for i in 0..<20 {
            let color = resolver.color(forKey: "id:deleted_\(i)")
            XCTAssertTrue(RoutineColors.palette.contains(color))
            XCTAssertFalse(usedColors.contains(color), "Expected unused slot for deleted_\(i)")
        }
        // Determinism
        XCTAssertEqual(
            resolver.color(forKey: "id:deleted_42"),
            resolver.color(forKey: "id:deleted_42")
        )
    }

    func testDayRoutineEntriesAndLegendRanking() {
        let ex = [WorkoutExercise(id: "bench", name: "Bench", muscleGroup: "chest")]
        let routines = [
            Routine(id: "push", name: "Push Day", exercises: []),
            Routine(id: "pull", name: "Pull Day", exercises: []),
            Routine(id: "legs", name: "Leg Day", exercises: []),
            Routine(id: "arms", name: "Arm Day", exercises: []),
        ]
        let resolver = RoutineColorResolver(routines: routines)

        let dayWorkouts = [
            WorkoutSession(id: "1", timestamp: "2026-05-01T08:00:00.000Z", routineId: "push", routineName: "Push Day", exercises: ex),
            WorkoutSession(id: "2", timestamp: "2026-05-01T09:00:00.000Z", routineId: "push", routineName: "Push Day", exercises: ex), // dup
            WorkoutSession(id: "3", timestamp: "2026-05-01T10:00:00.000Z", routineId: "pull", routineName: "Pull Day", exercises: ex),
            WorkoutSession(id: "4", timestamp: "2026-05-01T11:00:00.000Z", routineId: "legs", routineName: "Leg Day", exercises: ex),
            WorkoutSession(id: "5", timestamp: "2026-05-01T12:00:00.000Z", routineId: "arms", routineName: "Arm Day", exercises: ex),
        ]
        let entries = RoutineColors.dayRoutineEntries(for: dayWorkouts, resolver: resolver)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries.map(\.key), ["id:push", "id:pull", "id:legs"])

        let allWorkouts = [
            WorkoutSession(id: "r1", timestamp: "2026-05-01T10:00:00.000Z", routineName: "Rest", exercises: []),
            WorkoutSession(id: "r2", timestamp: "2026-05-02T10:00:00.000Z", routineName: "Rest", exercises: []),
            WorkoutSession(id: "r3", timestamp: "2026-05-03T10:00:00.000Z", routineName: "Rest", exercises: []),
            WorkoutSession(id: "c1", timestamp: "2026-05-04T10:00:00.000Z", exercises: ex),
            WorkoutSession(id: "c2", timestamp: "2026-05-05T10:00:00.000Z", exercises: ex),
            WorkoutSession(id: "p1", timestamp: "2026-05-06T10:00:00.000Z", routineId: "pull", routineName: "Pull Day", exercises: ex),
            WorkoutSession(id: "s1", timestamp: "2026-05-07T10:00:00.000Z", routineId: "push", routineName: "Push Day", exercises: ex),
            WorkoutSession(id: "s2", timestamp: "2026-05-08T10:00:00.000Z", routineId: "push", routineName: "Push Day", exercises: ex),
        ]
        let legend = RoutineColors.legendEntries(for: allWorkouts, resolver: resolver)
        // Routines (by count desc) > Custom > Rest
        XCTAssertEqual(legend.map(\.key), ["id:push", "id:pull", RoutineColors.customKey, RoutineColors.restKey])
        XCTAssertEqual(legend.map(\.count), [2, 1, 2, 3])
    }

    // MARK: - ChartRangeUtils

    private func utcMondayCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        cal.firstWeekday = 2
        return cal
    }

    func testChartGranularityAndRangeCutoff() {
        let cal = utcMondayCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!

        XCTAssertEqual(ChartRangeUtils.barGranularity(for: .m1), .day)
        XCTAssertEqual(ChartRangeUtils.barGranularity(for: .m3), .week)
        XCTAssertEqual(ChartRangeUtils.barGranularity(for: .m6), .week)
        XCTAssertEqual(ChartRangeUtils.barGranularity(for: .y1), .month)

        let cutoff1m = ChartRangeUtils.rangeCutoff(.m1, now: now, calendar: cal)
        XCTAssertTrue(ChartRangeUtils.inChartRange(cutoff1m, range: .m1, now: now, calendar: cal))
        XCTAssertFalse(ChartRangeUtils.inChartRange(cutoff1m.addingTimeInterval(-1), range: .m1, now: now, calendar: cal))
        XCTAssertNil(DateParsing.parseDate("not-a-valid-date"))
    }

    func testSeriesFromWorkoutsReductionsAndNonFiniteGuard() {
        let cal = utcMondayCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let day1 = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 9))!
        let day1Later = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 18))!
        let tooOld = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!

        let points = [
            ChartPoint(date: tooOld, value: 999),
            ChartPoint(date: day1, value: 100.24),
            ChartPoint(date: day1Later, value: 150.56),
            ChartPoint(date: day1Later, value: .nan),
            ChartPoint(date: day1Later, value: .infinity),
        ]

        let summed = ChartRangeUtils.seriesFromWorkouts(points: points, range: .m1, reduce: .sum, now: now, calendar: cal)
        XCTAssertEqual(summed.count, 1)
        XCTAssertEqual(summed[0].value, 250.8, accuracy: 0.001)

        let maxed = ChartRangeUtils.seriesFromWorkouts(points: points, range: .m1, reduce: .max, now: now, calendar: cal)
        XCTAssertEqual(maxed[0].value, 150.6, accuracy: 0.001)

        let lasted = ChartRangeUtils.seriesFromWorkouts(
            points: [ChartPoint(date: day1, value: 100), ChartPoint(date: day1Later, value: 85)],
            range: .m1,
            reduce: .last,
            now: now,
            calendar: cal
        )
        XCTAssertEqual(lasted[0].value, 85, accuracy: 0.001)
    }

    func testFilledBarSeriesAndAverageSessionDuration() {
        let cal = utcMondayCalendar()
        let now = cal.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let recentDay = cal.date(from: DateComponents(year: 2026, month: 6, day: 14, hour: 10))!

        let filled1m = ChartRangeUtils.filledBarSeries(
            points: [ChartPoint(date: recentDay, value: 42)],
            range: .m1,
            reduce: .sum,
            now: now,
            calendar: cal
        )
        XCTAssertEqual(filled1m.count, 31) // 30 days back through today inclusive
        XCTAssertEqual(filled1m.filter { $0.value > 0 }.count, 1)
        XCTAssertEqual(filled1m.first(where: { $0.key == "2026-06-14" })?.value, 42)

        let filled1y = ChartRangeUtils.filledBarSeries(points: [], range: .y1, now: now, calendar: cal)
        XCTAssertEqual(filled1y.count, 13) // 12 months back through current month

        let workouts = [
            WorkoutSession(id: "w1", timestamp: "2026-06-10T12:00:00.000Z", duration: 3000),
            WorkoutSession(id: "w2", timestamp: "2026-06-12T12:00:00.000Z", duration: 3600),
            WorkoutSession(id: "rest", timestamp: "2026-06-13T12:00:00.000Z", duration: 0),
            WorkoutSession(id: "old", timestamp: "2025-01-01T12:00:00.000Z", duration: 5000),
            WorkoutSession(id: "bad", timestamp: "invalid-date", duration: 4000),
        ]
        let avg = ChartRangeUtils.averageSessionDuration(workouts: workouts, range: .m1, now: now, calendar: cal)
        XCTAssertEqual(avg.sessionCount, 2)
        XCTAssertEqual(avg.averageSeconds, 3300, accuracy: 0.001)
    }
}
