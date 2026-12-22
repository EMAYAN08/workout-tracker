import Foundation
import TrackHitCore
import WidgetKit

@MainActor
enum WidgetSyncService {
    private static var lastWrittenJSON: String?

    static func sync(
        workoutHistory: [WorkoutSession],
        palette: ResolvedPalette,
        force: Bool = false
    ) {
        let snapshot = WidgetSnapshotBuilder.buildWidgetSnapshot(
            workoutHistory: workoutHistory,
            palette: palette
        )
        guard let data = try? JSONEncoder().encode(snapshot),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        if !force && json == lastWrittenJSON {
            return
        }
        guard let defaults = UserDefaults(suiteName: WidgetSnapshotBuilder.appGroupId) else {
            return
        }
        defaults.set(json, forKey: WidgetSnapshotBuilder.storageKey)
        lastWrittenJSON = json
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshotBuilder.widgetKind)
    }

    static func resetCache() {
        lastWrittenJSON = nil
    }
}
