import Foundation

public enum MockDataGenerator {
    private struct TemplateSpec {
        let name: String
        let groups: [String]
    }

    private static let templates: [TemplateSpec] = [
        TemplateSpec(name: "Push Day", groups: ["chest", "shoulders", "arms"]),
        TemplateSpec(name: "Pull Day", groups: ["back", "arms"]),
        TemplateSpec(name: "Leg Day", groups: ["legs", "core"]),
    ]

    private static func byGroup(_ group: String) -> [ExerciseTemplate] {
        ExerciseCatalog.all.filter { $0.muscleGroup == group }
    }

    private static func setsFor(index: Int, dayOffset: Int = 0, unit: WeightUnit, completedAt: Double?) -> [WorkoutSet] {
        let base: Double = unit == .kgs ? 35 : 75
        let step: Double = unit == .kgs ? 2.5 : 5
        // Gradual upward progression over 130 days with small session-to-session variation.
        let progressionSteps = floor(Double(max(0, 130 - dayOffset)) / 14.0)
        let variance = Double((index % 3) - 1)
        let w = max(step * 4, base + (progressionSteps + variance + Double(index % 4)) * step)
        return [
            WorkoutSet(type: SetType.working.rawValue, reps: 10, weight: w, completedAt: completedAt),
            WorkoutSet(type: SetType.working.rawValue, reps: 8, weight: w + step, completedAt: completedAt),
            WorkoutSet(type: SetType.working.rawValue, reps: 6, weight: w + step * 2, completedAt: completedAt),
        ]
    }

    public static func buildMockSnapshot(
        unit: WeightUnit = .lbs,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> PersistedAppData {
        let today = calendar.startOfDay(for: now)
        let nowMs = now.timeIntervalSince1970 * 1000.0

        let customExercises: [ExerciseTemplate] = [
            ExerciseTemplate(
                id: "mock_c_hex",
                name: "Hex Bar Deadlift",
                muscleGroup: "back",
                unitSaved: unit,
                defaultSets: setsFor(index: 3, dayOffset: 0, unit: unit, completedAt: nowMs)
            ),
            ExerciseTemplate(
                id: "mock_c_cable",
                name: "Cable Lateral Raise",
                muscleGroup: "shoulders",
                unitSaved: unit,
                defaultSets: setsFor(index: 1, dayOffset: 0, unit: unit, completedAt: nowMs)
            ),
            ExerciseTemplate(
                id: "mock_c_split",
                name: "Front Foot Elevated Split Squat",
                muscleGroup: "legs",
                unitSaved: unit,
                defaultSets: setsFor(index: 2, dayOffset: 0, unit: unit, completedAt: nowMs)
            ),
        ]

        let routines: [Routine] = templates.enumerated().map { ri, tpl in
            var exercises: [ExerciseTemplate] = []
            for (gi, g) in tpl.groups.enumerated() {
                let slice = byGroup(g).prefix(3)
                for (ei, ex) in slice.enumerated() {
                    exercises.append(
                        ExerciseTemplate(
                            id: ex.id,
                            name: ex.name,
                            muscleGroup: ex.muscleGroup,
                            gifUrl: ex.gifUrl,
                            unitSaved: unit,
                            defaultSets: setsFor(index: ri + gi + ei, dayOffset: 0, unit: unit, completedAt: nil)
                        )
                    )
                }
            }
            return Routine(id: "mock_r_\(ri)", name: tpl.name, exercises: exercises)
        }

        var workouts: [WorkoutSession] = []
        for d in 0..<130 {
            guard let date = calendar.date(byAdding: .day, value: -d, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: date) // Sun=1, Sat=7
            if weekday == 1 {
                if ((d / 7) % 2) == 0 {
                    let iso = DateParsing.isoString(from: date)
                    workouts.append(
                        WorkoutSession(
                            id: "mock_w_rest_\(d)",
                            timestamp: iso,
                            startTime: iso,
                            duration: 0,
                            unitSaved: unit,
                            routineName: "Rest Day",
                            exercises: []
                        )
                    )
                }
                continue
            }
            if weekday == 7 && d % 2 == 1 { continue }
            if d % 9 == 4 { continue }

            let tpl = templates[d % 3]
            // Interleave exercises round-robin across every group in the template
            // so Strength Radar covers Chest, Back, Legs, Shoulders, Core, and Arms evenly.
            let groupedPools = tpl.groups.map { byGroup($0) }
            var pool: [ExerciseTemplate] = []
            for round in 0..<2 {
                for (gi, groupList) in groupedPools.enumerated() where !groupList.isEmpty {
                    let idx = (round + (d / 21) * 0 + gi * 0) % groupList.count
                    // Keep primary exercise IDs stable over time so Progression charts show rich histories.
                    let ex = groupList[(round + (round == 0 ? 0 : (d / 35) % min(2, groupList.count))) % groupList.count]
                    if !pool.contains(where: { $0.id == ex.id }) {
                        pool.append(ex)
                    } else if idx + 1 < groupList.count {
                        pool.append(groupList[idx + 1])
                    }
                }
            }
            let takeCount = min(pool.count, max(tpl.groups.count, 4 + (d % 2)))
            let exercises: [WorkoutExercise] = pool.prefix(takeCount).enumerated().map { ei, ex in
                WorkoutExercise(
                    id: ex.id,
                    name: ex.name,
                    muscleGroup: ex.muscleGroup,
                    gifUrl: ex.gifUrl,
                    unitSaved: unit,
                    sets: setsFor(index: d + ei, dayOffset: d, unit: unit, completedAt: nowMs)
                )
            }

            let startDate = date.addingTimeInterval(18 * 3600)
            workouts.append(
                WorkoutSession(
                    id: "mock_w_\(d)",
                    timestamp: DateParsing.isoString(from: date),
                    startTime: DateParsing.isoString(from: startDate),
                    duration: 2400 + (d % 5) * 420,
                    unitSaved: unit,
                    routineId: "mock_r_\(d % 3)",
                    routineName: tpl.name,
                    exercises: exercises
                )
            )
        }

        return PersistedAppData(workouts: workouts, routines: routines, customExercises: customExercises)
    }
}
