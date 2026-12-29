import Foundation
import TrackHitCore
import WidgetKit

// MARK: - Timeline

struct ConsistencyEntry: TimelineEntry {
    let date: Date
    let snapshot: ConsistencySnapshot?
}

struct ConsistencyProvider: TimelineProvider {
    func placeholder(in context: Context) -> ConsistencyEntry {
        ConsistencyEntry(date: .now, snapshot: Self.sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (ConsistencyEntry) -> Void) {
        let snap = ConsistencyStore.load()
        let resolved = (context.isPreview && !(snap?.hasData ?? false)) ? Self.sample() : snap
        completion(ConsistencyEntry(date: .now, snapshot: resolved))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ConsistencyEntry>) -> Void) {
        let now = Date.now
        let cal = ConsistencyStore.calendar
        let snap = ConsistencyStore.load()
        let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        let entries = [
            ConsistencyEntry(date: now, snapshot: snap),
            ConsistencyEntry(date: midnight, snapshot: snap),
        ]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }

    static func sample() -> ConsistencySnapshot {
        let cal = ConsistencyStore.calendar
        let today = cal.startOfDay(for: .now)
        let start = cal.date(byAdding: .day, value: -188, to: today) ?? today
        let pattern: [Character] = ["1", "0", "1", "1", "2", "1", "0"]
        let days = String((0...188).map { pattern[$0 % pattern.count] })
        let startStr = WidgetSnapshotBuilder.dayKey(for: start, calendar: cal)
        let todayStr = WidgetSnapshotBuilder.dayKey(for: today, calendar: cal)
        return ConsistencySnapshot(
            v: 1,
            startDate: startStr,
            endDate: todayStr,
            days: days,
            hasData: true,
            totalWorkouts: 100,
            score: 0,
            activeDays: 0,
            streak: 0,
            colors: .fallback
        )
    }
}
