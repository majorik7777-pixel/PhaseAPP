import Foundation
import UserNotifications
import SwiftUI
import SwiftData
import PhaseShared
import Combine
import WatchKit

final class NotificationHandler: ObservableObject {
    static let shared = NotificationHandler()

    @Published var showAlarmRinging = false
    @Published var currentAlarm: Alarm?

    var modelContext: ModelContext?
    private var isHandlingAlarm = false

    init() {}

    func configure() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        NotificationDelegate.shared.handler = self
    }

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
    }

    // MARK: - Alarm Handling

    func handleAlarmNotification(_ notification: UNNotification) {
        print("🔔 [Watch] handleAlarmNotification called")

        guard !isHandlingAlarm else {
            print("⚠️ Already handling alarm, skipping")
            return
        }

        guard let alarmIdString = notification.request.content.userInfo["alarmId"] as? String,
              let alarmId = UUID(uuidString: alarmIdString),
              let context = modelContext else {
            print("⚠️ Cannot handle notification: missing alarm ID or context")
            return
        }

        isHandlingAlarm = true
        print("📋 Fetching alarm with ID: \(alarmId)")

        // Fetch alarm from SwiftData
        let descriptor = FetchDescriptor<Alarm>(
            predicate: #Predicate { $0.id == alarmId }
        )

        do {
            let alarms = try context.fetch(descriptor)
            if let alarm = alarms.first {
                currentAlarm = alarm
                showAlarmRinging = true

                // Trigger WatchAlarmSession for continuous haptics
                Task { @MainActor in
                    WatchAlarmSession.shared.triggerAlarm(id: alarmId)
                }

                print("✅ Showing alarm: \(alarm.label)")
            } else {
                print("⚠️ Alarm not found in database")
            }
        } catch {
            print("❌ Error fetching alarm: \(error)")
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.isHandlingAlarm = false
        }
    }

    func dismissAlarm() {
        print("🔕 [Watch] dismissAlarm called")

        // Stop the alarm session (stops haptics)
        Task { @MainActor in
            WatchAlarmSession.shared.stopAlarm()
            WatchConnectivityManager.shared.cancelSmartAlarmSession()
        }

        // Cancel ALL pending notifications for this alarm
        if let alarm = currentAlarm {
            cancelAllNotifications(for: alarm.id)

            // Notify iPhone to show post-sleep survey
            notifyiPhoneForSurvey(alarmId: alarm.id, alarmLabel: alarm.label)
        }

        showAlarmRinging = false
        currentAlarm = nil
        isHandlingAlarm = false
        print("✅ Alarm dismissed")
    }

    /// Notify iPhone to show post-sleep survey
    private func notifyiPhoneForSurvey(alarmId: UUID, alarmLabel: String) {
        let message: [String: Any] = [
            "type": "showPostSleepSurvey",
            "alarmId": alarmId.uuidString,
            "alarmLabel": alarmLabel,
            "timestamp": Date().timeIntervalSince1970
        ]

        WatchConnectivityManager.shared.sendMessage(message) { response in
            print("✅ iPhone acknowledged survey request")
        } errorHandler: { error in
            print("⚠️ Failed to notify iPhone for survey: \(error.localizedDescription)")
            // Schedule a local reminder to try again later
            self.scheduleReminderForSurvey()
        }

        print("📤 Sent showPostSleepSurvey message to iPhone")
    }

    /// Schedule a reminder notification if iPhone wasn't reachable
    private func scheduleReminderForSurvey() {
        // This will be handled on iPhone side with repeat logic
        print("📅 Survey reminder will be handled by iPhone")
    }

    /// Cancel all pending and delivered notifications for alarm
    private func cancelAllNotifications(for alarmId: UUID) {
        let idString = alarmId.uuidString
        var identifiers: [String] = []

        // Cascade notifications (5 of them)
        for i in 0..<5 {
            identifiers.append("watch_\(idString)_cascade_\(i)")
        }

        // Snooze notification
        identifiers.append("watch_\(idString)_snooze")

        // Standard alarm notification
        identifiers.append("alarm_\(idString)")
        identifiers.append("smartwake_\(idString)")

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)

        print("🧹 Cancelled \(identifiers.count) notification identifiers for alarm \(idString)")
    }

    /// Snooze current alarm
    func snoozeAlarm(minutes: Int) {
        print("💤 [Watch] snoozeAlarm called for \(minutes) minutes")

        Task { @MainActor in
            WatchAlarmSession.shared.snoozeAlarm(minutes: minutes)
        }

        showAlarmRinging = false
        currentAlarm = nil
        isHandlingAlarm = false
    }
}

// MARK: - NotificationDelegate

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    weak var handler: NotificationHandler?

    private override init() {
        super.init()
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        print("📥 willPresent notification - showing fullScreenCover")

        // Show alarm screen with custom UI
        await MainActor.run {
            handler?.handleAlarmNotification(notification)
        }

        // Return .sound to play critical alert sound
        // Don't show banner - we use fullScreenCover instead
        // Haptics are handled by WKExtendedRuntimeSession in AlarmRingingView
        return [.sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        print("📥 didReceive response - action: \(response.actionIdentifier)")

        // User tapped notification - show our custom UI
        await MainActor.run {
            handler?.handleAlarmNotification(response.notification)
        }

        print("✅ showAlarmRinging set to true")

        // Handle action responses
        switch response.actionIdentifier {
        case "SNOOZE_ACTION", "SMART_WAKE_SNOOZE":
            // Snooze will be handled by notification itself
            break
        case "STOP_ACTION", "SMART_WAKE_STOP":
            // Stop - dismiss notification
            break
        case UNNotificationDefaultActionIdentifier:
            // User tapped the notification - show our UI
            print("📱 User tapped notification - showing fullScreenCover")
            break
        default:
            break
        }
    }
}
