import Foundation
import TrackHitCore
import WidgetKit

/// Thread-safe background worker that debounces and offloads Home Screen widget snapshot
/// building, JSON encoding, and App Group UserDefaults writes off `@MainActor`.
private final class WidgetSyncWorker: @unchecked Sendable {
    static let shared = WidgetSyncWorker()

    private let queue = DispatchQueue(label: "com.trackhit.widgetSync", qos: .utility)
    private var pendingWorkItem: DispatchWorkItem?
    private var lastWrittenJSON: String?

    private init() {}

    func scheduleSync(
        workoutHistory: [WorkoutSession],
        palette: ResolvedPalette,
        immediate: Bool
    ) {
        queue.async { [weak self] in
            guard let self = self else { return }
            self.pendingWorkItem?.cancel()

            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                self.performSyncOnQueue(
                    workoutHistory: workoutHistory,
                    palette: palette,
                    force: immediate
                )
            }
            self.pendingWorkItem = work

            if immediate {
                work.perform()
                self.pendingWorkItem = nil
            } else {
                self.queue.asyncAfter(deadline: .now() + .milliseconds(200), execute: work)
            }
        }
    }

    func resetCache() {
        queue.async { [weak self] in
            self?.pendingWorkItem?.cancel()
            self?.pendingWorkItem = nil
            self?.lastWrittenJSON = nil
        }
    }

    private func performSyncOnQueue(
        workoutHistory: [WorkoutSession],
        palette: ResolvedPalette,
        force: Bool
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
}

@MainActor
enum WidgetSyncService {
    static func sync(
        workoutHistory: [WorkoutSession],
        palette: ResolvedPalette,
        force: Bool = false
    ) {
        WidgetSyncWorker.shared.scheduleSync(
            workoutHistory: workoutHistory,
            palette: palette,
            immediate: force
        )
    }

    static func resetCache() {
        WidgetSyncWorker.shared.resetCache()
    }
}
