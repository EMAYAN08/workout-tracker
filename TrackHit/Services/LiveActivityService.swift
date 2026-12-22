import ActivityKit
import Foundation
import TrackHitCore

@MainActor
final class LiveActivityService {
    static let shared = LiveActivityService()

    private var lastPayloadKey: String?
    private var seenActionIds = Set<String>()

    private init() {}

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func resetCache() {
        lastPayloadKey = nil
    }

    func sync(
        activeWorkout: ActiveWorkoutState?,
        lastSetCompletedAtMs: Double?,
        restTargetSec: Int,
        playingSet: PlayingSetState?,
        unit: WeightUnit,
        force: Bool = false
    ) async {
        guard let payload = LiveActivityLogic.buildLiveActivityPayload(
            activeWorkout: activeWorkout,
            lastSetCompletedAtMs: lastSetCompletedAtMs,
            restTargetSec: restTargetSec,
            playingSet: playingSet,
            unit: unit
        ) else {
            await endAll(force: force)
            return
        }

        guard let encoded = try? JSONEncoder().encode(payload),
              let key = String(data: encoded, encoding: .utf8) else {
            return
        }
        if !force && key == lastPayloadKey {
            return
        }
        lastPayloadKey = key

        let state = Self.makeContentState(from: payload.state)
        let staleDate = payload.staleAtMs > 0 ? Date(timeIntervalSince1970: payload.staleAtMs / 1000.0) : nil
        let content = ActivityContent(state: state, staleDate: staleDate)

        if let existing = Activity<TrackHitWorkoutAttributes>.activities.first(where: {
            $0.attributes.workoutId == payload.workoutId
        }) {
            await existing.update(content)
            return
        }

        // End stale activities from other workouts before starting a new one.
        for other in Activity<TrackHitWorkoutAttributes>.activities {
            await other.end(nil, dismissalPolicy: .immediate)
        }

        guard areActivitiesEnabled else {
            lastPayloadKey = nil
            return
        }

        let attributes = TrackHitWorkoutAttributes(
            workoutId: payload.workoutId,
            workoutName: payload.workoutName
        )
        do {
            _ = try Activity<TrackHitWorkoutAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
        } catch {
            lastPayloadKey = nil
        }
    }

    func endAll(force: Bool = false) async {
        if !force && lastPayloadKey == "none" {
            return
        }
        lastPayloadKey = "none"
        for activity in Activity<TrackHitWorkoutAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    func consumePendingActions() -> [LiveActivityActionRecord] {
        guard let defaults = UserDefaults(suiteName: trackHitAppGroupId) else {
            return []
        }
        let dict = defaults.dictionaryRepresentation()
        var jsonStrings: [String] = []
        var keysToRemove: [String] = []

        for (key, value) in dict where key.hasPrefix(trackHitActionKeyPrefix) {
            keysToRemove.append(key)
            if let str = value as? String {
                jsonStrings.append(str)
            }
        }

        for key in keysToRemove {
            defaults.removeObject(forKey: key)
        }

        guard !jsonStrings.isEmpty else { return [] }
        return LiveActivityLogic.parsePendingActions(jsonStrings: jsonStrings, seenIds: &seenActionIds)
    }

    private static func makeContentState(from s: LiveActivityStatePayload) -> TrackHitWorkoutAttributes.ContentState {
        TrackHitWorkoutAttributes.ContentState(
            workoutStart: s.workoutStart,
            restStart: s.restStart,
            restEnd: s.restEnd,
            restOver: s.restOver,
            setStart: s.setStart,
            restTargetSec: s.restTargetSec,
            hasTarget: s.hasTarget,
            canComplete: s.canComplete,
            exerciseName: s.exerciseName,
            detail: s.detail,
            setNumber: s.setNumber,
            setCount: s.setCount,
            targetExerciseId: s.targetExerciseId,
            targetExerciseIndex: s.targetExerciseIndex,
            targetSetIndex: s.targetSetIndex,
            hasNext: s.hasNext,
            nextCanComplete: s.nextCanComplete,
            nextExerciseName: s.nextExerciseName,
            nextDetail: s.nextDetail,
            nextSetNumber: s.nextSetNumber,
            nextSetCount: s.nextSetCount,
            nextExerciseId: s.nextExerciseId,
            nextExerciseIndex: s.nextExerciseIndex,
            nextSetIndex: s.nextSetIndex
        )
    }
}
