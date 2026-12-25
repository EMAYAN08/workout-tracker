import Foundation

public struct NextIncompleteSet: Sendable, Equatable {
    public let exerciseIndex: Int
    public let setIndex: Int
    public let name: String
    public let setNumber: Int
    public let setLabel: String

    public init(exerciseIndex: Int, setIndex: Int, name: String, setNumber: Int, setLabel: String) {
        self.exerciseIndex = exerciseIndex
        self.setIndex = setIndex
        self.name = name
        self.setNumber = setNumber
        self.setLabel = setLabel
    }
}

public struct LiveActivityTarget: Sendable, Equatable {
    public let exerciseName: String
    public let detail: String
    public let setNumber: Int
    public let setCount: Int
    public let exerciseId: String
    public let exerciseIndex: Int
    public let setIndex: Int
    public let canComplete: Bool

    public init(
        exerciseName: String,
        detail: String,
        setNumber: Int,
        setCount: Int,
        exerciseId: String,
        exerciseIndex: Int,
        setIndex: Int,
        canComplete: Bool
    ) {
        self.exerciseName = exerciseName
        self.detail = detail
        self.setNumber = setNumber
        self.setCount = setCount
        self.exerciseId = exerciseId
        self.exerciseIndex = exerciseIndex
        self.setIndex = setIndex
        self.canComplete = canComplete
    }
}

/// Mirrors `TrackHitWorkoutAttributes.ContentState` field-for-field.
public struct LiveActivityStatePayload: Codable, Sendable, Equatable {
    public var workoutStart: Double
    public var restStart: Double?
    public var restEnd: Double?
    public var restOver: Bool
    public var setStart: Double?
    public var restTargetSec: Double

    public var hasTarget: Bool
    public var canComplete: Bool
    public var exerciseName: String
    public var detail: String
    public var setNumber: Int
    public var setCount: Int
    public var targetExerciseId: String
    public var targetExerciseIndex: Int
    public var targetSetIndex: Int

    public var hasNext: Bool
    public var nextCanComplete: Bool
    public var nextExerciseName: String
    public var nextDetail: String
    public var nextSetNumber: Int
    public var nextSetCount: Int
    public var nextExerciseId: String
    public var nextExerciseIndex: Int
    public var nextSetIndex: Int

    public init(
        workoutStart: Double,
        restStart: Double? = nil,
        restEnd: Double? = nil,
        restOver: Bool = false,
        setStart: Double? = nil,
        restTargetSec: Double,
        hasTarget: Bool,
        canComplete: Bool,
        exerciseName: String,
        detail: String,
        setNumber: Int,
        setCount: Int,
        targetExerciseId: String,
        targetExerciseIndex: Int,
        targetSetIndex: Int,
        hasNext: Bool,
        nextCanComplete: Bool,
        nextExerciseName: String,
        nextDetail: String,
        nextSetNumber: Int,
        nextSetCount: Int,
        nextExerciseId: String,
        nextExerciseIndex: Int,
        nextSetIndex: Int
    ) {
        self.workoutStart = workoutStart
        self.restStart = restStart
        self.restEnd = restEnd
        self.restOver = restOver
        self.setStart = setStart
        self.restTargetSec = restTargetSec
        self.hasTarget = hasTarget
        self.canComplete = canComplete
        self.exerciseName = exerciseName
        self.detail = detail
        self.setNumber = setNumber
        self.setCount = setCount
        self.targetExerciseId = targetExerciseId
        self.targetExerciseIndex = targetExerciseIndex
        self.targetSetIndex = targetSetIndex
        self.hasNext = hasNext
        self.nextCanComplete = nextCanComplete
        self.nextExerciseName = nextExerciseName
        self.nextDetail = nextDetail
        self.nextSetNumber = nextSetNumber
        self.nextSetCount = nextSetCount
        self.nextExerciseId = nextExerciseId
        self.nextExerciseIndex = nextExerciseIndex
        self.nextSetIndex = nextSetIndex
    }
}

public struct LiveActivityPayload: Codable, Sendable, Equatable {
    public let workoutId: String
    public let workoutName: String
    public let state: LiveActivityStatePayload
    public let staleAtMs: Double

    public init(workoutId: String, workoutName: String, state: LiveActivityStatePayload, staleAtMs: Double) {
        self.workoutId = workoutId
        self.workoutName = workoutName
        self.state = state
        self.staleAtMs = staleAtMs
    }
}

public enum LiveActivityActionType: String, Codable, Sendable, Equatable {
    case start
    case complete
    case skipRest
    case cancelSet
}

public struct LiveActivityActionRecord: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let type: LiveActivityActionType
    public let workoutId: String
    public let exerciseId: String
    public let exerciseIndex: Int
    public let setIndex: Int
    public let at: Double

    public init(
        id: String,
        type: LiveActivityActionType,
        workoutId: String,
        exerciseId: String = "",
        exerciseIndex: Int = -1,
        setIndex: Int = -1,
        at: Double = 0
    ) {
        self.id = id
        self.type = type
        self.workoutId = workoutId
        self.exerciseId = exerciseId
        self.exerciseIndex = exerciseIndex
        self.setIndex = setIndex
        self.at = at
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case type
        case workoutId
        case exerciseId
        case exerciseIndex
        case setIndex
        case at
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.type = try container.decode(LiveActivityActionType.self, forKey: .type)
        self.workoutId = (try? container.decodeIfPresent(String.self, forKey: .workoutId)) ?? ""
        self.exerciseId = (try? container.decodeIfPresent(String.self, forKey: .exerciseId)) ?? ""
        self.exerciseIndex = FlexibleDecode.int(from: container, forKey: .exerciseIndex, default: -1)
        self.setIndex = FlexibleDecode.int(from: container, forKey: .setIndex, default: -1)
        self.at = FlexibleDecode.double(from: container, forKey: .at, default: 0)
    }
}

public enum LiveActivityActionPlan: Sendable, Equatable {
    case start(exerciseIndex: Int, setIndex: Int)
    case complete(exerciseIndex: Int, setIndex: Int)
    case skipRest
    case cancelSet(exerciseIndex: Int, setIndex: Int)
    case skip(reason: String)
}

public struct MiniWorkoutCopy: Sendable, Equatable {
    public let heading: String
    public let detail: String

    public init(heading: String, detail: String) {
        self.heading = heading
        self.detail = detail
    }
}

public enum LiveActivityLogic {
    public static let maxWorkoutAgeMs: Double = 12 * 60 * 60 * 1000
    public static let autoFinishSeconds: Int = 9000 // 2.5 hours
    public static let actionMaxAgeMs: Double = 6 * 60 * 60 * 1000

    private static func fmtNum(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let n = Double(trimmed), n.isFinite else { return nil }
        let rounded = floor(n * 100.0 + 0.5) / 100.0
        return FlexibleDecode.formatRawNumericText(rounded)
    }

    private static func describeSet(_ set: ActiveSet, unit: WeightUnit) -> String {
        let w = fmtNum(set.weightText)
        let r = fmtNum(set.repsText)
        let hasWeight = set.weightValue > 0
        if hasWeight, let w = w, let r = r {
            return "\(w) \(unit.rawValue) × \(r)"
        }
        if let r = r {
            return "BW × \(r)"
        }
        if hasWeight, let w = w {
            return "\(w) \(unit.rawValue)"
        }
        return ""
    }

    private static func setRef(exercises: [ActiveExercise], ei: Int, si: Int, unit: WeightUnit) -> LiveActivityTarget? {
        guard ei >= 0, ei < exercises.count else { return nil }
        let ex = exercises[ei]
        guard si >= 0, si < ex.sets.count else { return nil }
        let set = ex.sets[si]
        let desc = describeSet(set, unit: unit)
        return LiveActivityTarget(
            exerciseName: ex.name.isEmpty ? "Exercise" : ex.name,
            detail: desc.isEmpty ? "Set \(si + 1)" : desc,
            setNumber: si + 1,
            setCount: ex.sets.count,
            exerciseId: ex.id,
            exerciseIndex: ei,
            setIndex: si,
            canComplete: set.hasReps
        )
    }

    /// Follows the exercise holding the most recently completed set, NOT list order;
    /// falls back to the first incomplete set in list order if that exercise is finished.
    public static func findNextIncompleteSet(in workout: ActiveWorkoutState?) -> NextIncompleteSet? {
        guard let exercises = workout?.exercises, !exercises.isEmpty else { return nil }

        var focus = -1
        var latest = -Double.infinity
        for (ei, ex) in exercises.enumerated() {
            for s in ex.sets {
                if let t = s.completedAt, t != 0, t.isFinite, t >= latest {
                    latest = t
                    focus = ei
                }
            }
        }

        if focus >= 0 {
            let ex = exercises[focus]
            if let si = ex.sets.firstIndex(where: { !$0.isCompleted }) {
                return NextIncompleteSet(
                    exerciseIndex: focus,
                    setIndex: si,
                    name: ex.name.isEmpty ? "Exercise" : ex.name,
                    setNumber: si + 1,
                    setLabel: "Set \(si + 1)"
                )
            }
        }

        for (ei, ex) in exercises.enumerated() {
            if let si = ex.sets.firstIndex(where: { !$0.isCompleted }) {
                return NextIncompleteSet(
                    exerciseIndex: ei,
                    setIndex: si,
                    name: ex.name.isEmpty ? "Exercise" : ex.name,
                    setNumber: si + 1,
                    setLabel: "Set \(si + 1)"
                )
            }
        }

        return nil
    }

    public static func resolveTarget(
        activeWorkout: ActiveWorkoutState?,
        playingSet: PlayingSetState?,
        unit: WeightUnit = .lbs
    ) -> LiveActivityTarget? {
        guard let exercises = activeWorkout?.exercises else { return nil }
        if let playingSet = playingSet,
           let ref = setRef(exercises: exercises, ei: playingSet.exerciseIndex, si: playingSet.setIndex, unit: unit) {
            return ref
        }
        guard let next = findNextIncompleteSet(in: activeWorkout) else { return nil }
        return setRef(exercises: exercises, ei: next.exerciseIndex, si: next.setIndex, unit: unit)
    }

    public static func buildLiveActivityPayload(
        activeWorkout: ActiveWorkoutState?,
        lastSetCompletedAtMs: Double?,
        restTargetSec: Int,
        playingSet: PlayingSetState?,
        unit: WeightUnit = .lbs,
        nowMs: Double = Date().timeIntervalSince1970 * 1000.0
    ) -> LiveActivityPayload? {
        guard let activeWorkout = activeWorkout, activeWorkout.startTimeMs > 0 else { return nil }
        guard nowMs - activeWorkout.startTimeMs <= maxWorkoutAgeMs else { return nil }

        let exercises = activeWorkout.exercises
        let restSec = max(1.0, Double(restTargetSec))
        let target = resolveTarget(activeWorkout: activeWorkout, playingSet: playingSet, unit: unit)

        var next: LiveActivityTarget? = nil
        if let target = target {
            var cloned = activeWorkout
            if target.exerciseIndex < cloned.exercises.count,
               target.setIndex < cloned.exercises[target.exerciseIndex].sets.count {
                cloned.exercises[target.exerciseIndex].sets[target.setIndex].completedAt = nowMs
            }
            next = resolveTarget(activeWorkout: cloned, playingSet: nil, unit: unit)
        }

        let exerciseName: String
        let detail: String
        if let target = target {
            exerciseName = target.exerciseName
            detail = target.detail
        } else if exercises.isEmpty {
            exerciseName = "No exercises yet"
            detail = "Add an exercise to begin"
        } else {
            let lastName = exercises.last?.name ?? ""
            exerciseName = lastName.isEmpty ? "Workout" : lastName
            detail = "All sets done"
        }

        var state = LiveActivityStatePayload(
            workoutStart: activeWorkout.startTimeMs / 1000.0,
            restStart: nil,
            restEnd: nil,
            restOver: false,
            setStart: nil,
            restTargetSec: restSec,
            hasTarget: target != nil,
            canComplete: target?.canComplete ?? false,
            exerciseName: exerciseName,
            detail: detail,
            setNumber: target?.setNumber ?? 0,
            setCount: target?.setCount ?? 0,
            targetExerciseId: target?.exerciseId ?? "",
            targetExerciseIndex: target?.exerciseIndex ?? -1,
            targetSetIndex: target?.setIndex ?? -1,
            hasNext: next != nil,
            nextCanComplete: next?.canComplete ?? false,
            nextExerciseName: next?.exerciseName ?? "",
            nextDetail: next?.detail ?? "",
            nextSetNumber: next?.setNumber ?? 0,
            nextSetCount: next?.setCount ?? 0,
            nextExerciseId: next?.exerciseId ?? "",
            nextExerciseIndex: next?.exerciseIndex ?? -1,
            nextSetIndex: next?.setIndex ?? -1
        )

        var staleAtMs: Double = 0
        if let playingSet = playingSet, target != nil {
            let startMs = playingSet.startTimeMs > 0 ? playingSet.startTimeMs : nowMs
            state.setStart = startMs / 1000.0
        } else if let lastSetCompletedAtMs = lastSetCompletedAtMs, lastSetCompletedAtMs > 0 {
            let restEndMs = lastSetCompletedAtMs + restSec * 1000.0
            state.restStart = lastSetCompletedAtMs / 1000.0
            state.restEnd = restEndMs / 1000.0
            state.restOver = nowMs >= restEndMs
            if !state.restOver {
                staleAtMs = restEndMs
            }
        }

        let workoutId = activeWorkout.id.isEmpty ? "wk_\(Int(activeWorkout.startTimeMs))" : activeWorkout.id
        let trimmedName = activeWorkout.routineName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let workoutName = trimmedName.isEmpty ? "Workout" : trimmedName

        return LiveActivityPayload(
            workoutId: workoutId,
            workoutName: workoutName,
            state: state,
            staleAtMs: staleAtMs
        )
    }

    public static func msUntilRestEnd(
        payload: LiveActivityPayload?,
        nowMs: Double = Date().timeIntervalSince1970 * 1000.0
    ) -> Double? {
        guard let state = payload?.state,
              let restEnd = state.restEnd,
              !state.restOver else {
            return nil
        }
        return max(0, restEnd * 1000.0 - nowMs)
    }

    public static func parsePendingActions(
        jsonStrings: [String],
        seenIds: inout Set<String>
    ) -> [LiveActivityActionRecord] {
        let decoder = JSONDecoder()
        var out: [LiveActivityActionRecord] = []

        for raw in jsonStrings {
            guard let data = raw.data(using: .utf8),
                  let record = try? decoder.decode(LiveActivityActionRecord.self, from: data),
                  !record.id.isEmpty else {
                continue
            }
            if seenIds.contains(record.id) { continue }
            seenIds.insert(record.id)
            out.append(record)
        }

        if seenIds.count > 500 {
            var keep = Set(out.map(\.id))
            for id in seenIds where keep.count < 200 {
                keep.insert(id)
            }
            seenIds = keep
        }

        return out.sorted { $0.at < $1.at }
    }

    public static func parsePendingActions(
        rawJSON: String,
        seenIds: inout Set<String>
    ) -> [LiveActivityActionRecord] {
        guard let data = rawJSON.data(using: .utf8),
              let rawArray = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else {
            return []
        }

        let decoder = JSONDecoder()
        var out: [LiveActivityActionRecord] = []
        for item in rawArray {
            guard JSONSerialization.isValidJSONObject(item),
                  let itemData = try? JSONSerialization.data(withJSONObject: item),
                  let record = try? decoder.decode(LiveActivityActionRecord.self, from: itemData),
                  !record.id.isEmpty else {
                continue
            }
            if seenIds.contains(record.id) { continue }
            seenIds.insert(record.id)
            out.append(record)
        }

        if seenIds.count > 500 {
            var keep = Set(out.map(\.id))
            for id in seenIds where keep.count < 200 {
                keep.insert(id)
            }
            seenIds = keep
        }

        return out.sorted { $0.at < $1.at }
    }

    public static func parsePendingActions(rawJSON: String) -> [LiveActivityActionRecord] {
        var seen = Set<String>()
        return parsePendingActions(rawJSON: rawJSON, seenIds: &seen)
    }

    private static func resolveExerciseIndex(in exercises: [ActiveExercise], for action: LiveActivityActionRecord) -> Int {
        let ei = action.exerciseIndex
        let si = action.setIndex
        if ei >= 0, ei < exercises.count, exercises[ei].id == action.exerciseId {
            return ei
        }
        let candidates = exercises.enumerated().filter { _, ex in
            ex.id == action.exerciseId && si >= 0 && si < ex.sets.count
        }
        if let open = candidates.first(where: { !$0.element.sets[si].isCompleted }) {
            return open.offset
        }
        return candidates.first?.offset ?? -1
    }

    public static func planLiveAction(
        _ action: LiveActivityActionRecord,
        activeWorkout: ActiveWorkoutState?,
        playingSet: PlayingSetState?,
        lastSetCompletedAtMs: Double?,
        nowMs: Double = Date().timeIntervalSince1970 * 1000.0
    ) -> LiveActivityActionPlan {
        guard let activeWorkout = activeWorkout else { return .skip(reason: "no-workout") }
        let expectedId = activeWorkout.id.isEmpty ? "wk_\(Int(activeWorkout.startTimeMs))" : activeWorkout.id
        guard expectedId == action.workoutId else { return .skip(reason: "other-workout") }
        if action.at > 0, nowMs - action.at > actionMaxAgeMs {
            return .skip(reason: "expired")
        }

        if action.type == .skipRest {
            if lastSetCompletedAtMs == nil || lastSetCompletedAtMs == 0 || playingSet != nil {
                return .skip(reason: "not-resting")
            }
            return .skipRest
        }

        let exercises = activeWorkout.exercises
        let ei = resolveExerciseIndex(in: exercises, for: action)
        let si = action.setIndex
        guard ei >= 0, ei < exercises.count, si >= 0, si < exercises[ei].sets.count else {
            return .skip(reason: "set-missing")
        }
        let set = exercises[ei].sets[si]
        let isPlaying = playingSet?.exerciseIndex == ei && playingSet?.setIndex == si

        switch action.type {
        case .start:
            if set.isCompleted { return .skip(reason: "already-completed") }
            if isPlaying { return .skip(reason: "already-started") }
            if playingSet != nil { return .skip(reason: "other-set-in-progress") }
            return .start(exerciseIndex: ei, setIndex: si)
        case .complete:
            if set.isCompleted { return .skip(reason: "already-completed") }
            if !isPlaying { return .skip(reason: "not-in-progress") }
            if !set.hasReps { return .skip(reason: "no-reps") }
            return .complete(exerciseIndex: ei, setIndex: si)
        case .cancelSet:
            if !isPlaying { return .skip(reason: "not-in-progress") }
            return .cancelSet(exerciseIndex: ei, setIndex: si)
        case .skipRest:
            return .skip(reason: "invalid")
        }
    }

    public static func miniWorkoutCopy(
        workout: ActiveWorkoutState?,
        playingSet: PlayingSetState?
    ) -> MiniWorkoutCopy {
        let trimmed = workout?.routineName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let heading = trimmed.isEmpty ? "Workout" : trimmed
        let exercises = workout?.exercises ?? []

        if let playingSet = playingSet,
           playingSet.exerciseIndex >= 0,
           playingSet.exerciseIndex < exercises.count {
            let ex = exercises[playingSet.exerciseIndex]
            let name = ex.name.isEmpty ? "Exercise" : ex.name
            return MiniWorkoutCopy(heading: heading, detail: "\(name) · Set \(playingSet.setIndex + 1)")
        }

        if let next = findNextIncompleteSet(in: workout) {
            return MiniWorkoutCopy(heading: heading, detail: "\(next.name) · \(next.setLabel)")
        }

        if !exercises.isEmpty {
            return MiniWorkoutCopy(heading: heading, detail: "All sets logged")
        }

        return MiniWorkoutCopy(heading: heading, detail: "Rest day")
    }

    public static func formatRestClock(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }
}
