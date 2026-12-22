import ActivityKit
import AppIntents
import Foundation

let trackHitAppGroupId = "group.com.trackhit.app"
let trackHitActionKeyPrefix = "trackhit.action."
let trackHitActionNotification = Notification.Name("TrackHitLiveActivityAction")

/// Lock Screen / Dynamic Island interactive button intent.
/// Runs inside the app process (waking it in background if needed), queues
/// the action into the shared App Group, updates ActivityKit optimistically,
/// and notifies `WorkoutStore` if the app is active.
@available(iOS 17.0, *)
struct TrackHitSetActionIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Workout set action"
    static let isDiscoverable: Bool = false

    @Parameter(title: "Action") var action: String
    @Parameter(title: "Workout") var workoutId: String
    @Parameter(title: "Exercise") var exerciseId: String
    @Parameter(title: "Exercise index") var exerciseIndex: Int
    @Parameter(title: "Set index") var setIndex: Int

    init() {}

    init(action: String, workoutId: String, exerciseId: String, exerciseIndex: Int, setIndex: Int) {
        self.action = action
        self.workoutId = workoutId
        self.exerciseId = exerciseId
        self.exerciseIndex = exerciseIndex
        self.setIndex = setIndex
    }

    func perform() async throws -> some IntentResult {
        let id = UUID().uuidString
        let payload: [String: Any] = [
            "id": id,
            "type": action,
            "workoutId": workoutId,
            "exerciseId": exerciseId,
            "exerciseIndex": exerciseIndex,
            "setIndex": setIndex,
            "at": Date().timeIntervalSince1970 * 1000.0,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let json = String(data: data, encoding: .utf8) {
            let defaults = UserDefaults(suiteName: trackHitAppGroupId) ?? UserDefaults.standard
            defaults.set(json, forKey: trackHitActionKeyPrefix + id)
        }
        await TrackHitLiveActivityFeedback.apply(
            action: action,
            workoutId: workoutId,
            exerciseId: exerciseId,
            setIndex: setIndex
        )
        NotificationCenter.default.post(name: trackHitActionNotification, object: nil)
        return .result()
    }
}

@available(iOS 17.0, *)
enum TrackHitLiveActivityFeedback {
    static func apply(action: String, workoutId: String, exerciseId: String, setIndex: Int) async {
        guard let activity = Activity<TrackHitWorkoutAttributes>.activities.first(where: {
            $0.attributes.workoutId == workoutId
        }) else { return }

        var state = activity.content.state
        let now = Date().timeIntervalSince1970
        let matches = state.hasTarget && state.targetExerciseId == exerciseId && state.targetSetIndex == setIndex
        var stale: Date? = nil

        switch action {
        case "start":
            guard matches, state.setStart == nil else { return }
            state.setStart = now
            state.restStart = nil
            state.restEnd = nil
            state.restOver = false
        case "complete":
            guard matches, state.canComplete else { return }
            let end = now + max(1, state.restTargetSec)
            state.setStart = nil
            state.restStart = now
            state.restEnd = end
            state.restOver = false
            stale = Date(timeIntervalSince1970: end)
            if state.hasNext {
                state.hasTarget = true
                state.canComplete = state.nextCanComplete
                state.exerciseName = state.nextExerciseName
                state.detail = state.nextDetail
                state.setNumber = state.nextSetNumber
                state.setCount = state.nextSetCount
                state.targetExerciseId = state.nextExerciseId
                state.targetExerciseIndex = state.nextExerciseIndex
                state.targetSetIndex = state.nextSetIndex
            } else {
                state.hasTarget = false
                state.canComplete = false
                state.detail = "All sets done"
                state.setNumber = 0
                state.setCount = 0
            }
            state.hasNext = false
        case "skipRest":
            guard state.setStart == nil, state.restEnd != nil else { return }
            state.restStart = nil
            state.restEnd = nil
            state.restOver = false
        case "cancelSet":
            guard matches, state.setStart != nil else { return }
            state.setStart = nil
        default:
            return
        }

        await activity.update(ActivityContent(state: state, staleDate: stale))
    }
}
