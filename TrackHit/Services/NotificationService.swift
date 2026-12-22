import Foundation
import UserNotifications

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    nonisolated static let restDoneIdentifier = "trackitRestDone"
    nonisolated static let restDoneCategoryIdentifier = "TRACKHIT_REST_DONE"
    nonisolated static let actionStartNextSet = "TRACKHIT_START_NEXT_SET"
    nonisolated static let actionDismiss = "TRACKHIT_DISMISS"
    nonisolated static let startNextSetNotification = Notification.Name("TrackHitNotificationStartNextSet")

    private var donePresented = false
    private var doneScheduled = false
    private var configured = false

    private override init() {
        super.init()
    }

    func configure() {
        guard !configured else { return }
        configured = true
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let startAction = UNNotificationAction(
            identifier: Self.actionStartNextSet,
            title: "Start Next Set",
            options: [.foreground]
        )
        let dismissAction = UNNotificationAction(
            identifier: Self.actionDismiss,
            title: "Dismiss",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.restDoneCategoryIdentifier,
            actions: [startAction, dismissAction],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    func requestPermissionIfNeeded() async -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-UITesting") {
            return false
        }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    func scheduleRestDone(seconds: Int, exerciseName: String, setLabel: String) async {
        cancelRest()
        let wait = max(1, seconds)
        let granted = await requestPermissionIfNeeded()
        guard granted else { return }

        let content = UNMutableNotificationContent()
        content.title = "Rest is over"
        content.subtitle = exerciseName.isEmpty ? "TrackHit" : exerciseName
        content.body = "\(setLabel.isEmpty ? "Next set" : setLabel) · \(exerciseName.isEmpty ? "TrackHit" : exerciseName)"
        content.sound = .default
        content.categoryIdentifier = Self.restDoneCategoryIdentifier
        content.interruptionLevel = .active
        content.userInfo = ["kind": "restDone", "exerciseName": exerciseName, "setLabel": setLabel]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(wait), repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.restDoneIdentifier,
            content: content,
            trigger: trigger
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
            doneScheduled = true
        } catch {
            doneScheduled = false
        }
    }

    /// Presents an immediate fallback alert only when the OS did not already hold a scheduled alert.
    func presentRestDoneFallback(exerciseName: String, setLabel: String) async {
        guard !donePresented else { return }
        donePresented = true
        if doneScheduled {
            doneScheduled = false
            return
        }
        let granted = await requestPermissionIfNeeded()
        guard granted else { return }

        let content = UNMutableNotificationContent()
        content.title = "Rest is over"
        content.subtitle = exerciseName.isEmpty ? "TrackHit" : exerciseName
        content.body = "\(setLabel.isEmpty ? "Next set" : setLabel) · \(exerciseName.isEmpty ? "TrackHit" : exerciseName)"
        content.sound = .default
        content.categoryIdentifier = Self.restDoneCategoryIdentifier
        content.interruptionLevel = .active
        content.userInfo = ["kind": "restDone"]

        let request = UNNotificationRequest(
            identifier: Self.restDoneIdentifier,
            content: content,
            trigger: nil
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    func cancelRest() {
        donePresented = false
        doneScheduled = false
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.restDoneIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [Self.restDoneIdentifier])
    }

    // MARK: - UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let isDone = notification.request.identifier == Self.restDoneIdentifier
            || (notification.request.content.userInfo["kind"] as? String) == "restDone"
        if isDone {
            await MainActor.run {
                self.donePresented = true
            }
            return [.banner, .list, .sound]
        }
        return [.banner, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        if response.actionIdentifier == Self.actionStartNextSet {
            await MainActor.run {
                NotificationCenter.default.post(name: Self.startNextSetNotification, object: nil)
            }
        }
    }
}
