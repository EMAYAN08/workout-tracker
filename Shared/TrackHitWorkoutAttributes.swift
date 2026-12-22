import ActivityKit
import Foundation

// Shared across both TrackHit and TrackHitWidget targets.
// Keep field names and types identical to `TrackHitCore.LiveActivityStatePayload`
// and the legacy RN extension so upgrades preserve live activity continuity.
struct TrackHitWorkoutAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Times are seconds since 1970.
        var workoutStart: Double
        var restStart: Double?
        var restEnd: Double?
        var restOver: Bool
        var setStart: Double?
        var restTargetSec: Double

        // The set the primary button acts on (next set, or the set in progress).
        var hasTarget: Bool
        var canComplete: Bool
        var exerciseName: String
        var detail: String
        var setNumber: Int
        var setCount: Int
        var targetExerciseId: String
        var targetExerciseIndex: Int
        var targetSetIndex: Int

        // Preview of the next target once the current target completes
        // (allows instant optimistic feedback directly on Lock Screen / Island).
        var hasNext: Bool
        var nextCanComplete: Bool
        var nextExerciseName: String
        var nextDetail: String
        var nextSetNumber: Int
        var nextSetCount: Int
        var nextExerciseId: String
        var nextExerciseIndex: Int
        var nextSetIndex: Int
    }

    var workoutId: String
    var workoutName: String
}
