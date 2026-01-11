import Foundation
import UserNotifications
import SwiftUI
import SwiftData
import PhaseShared
import Combine
import AudioToolbox

final class NotificationHandler: ObservableObject {
    static let shared = NotificationHandler()

    @Published var showAlarmRinging = false
    @Published var currentAlarm: Alarm?

    var modelContext: ModelContext?
    private var isHandlingAlarm = false // Prevent multiple simultaneous calls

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
        print("🔔 [iOS] handleAlarmNotification called")

        // Prevent multiple simultaneous calls
        guard !isHandlingAlarm else {
            print("⚠️ Already handling alarm, skipping")
            return
        }

        guard let alarmIdString = notification.request.content.userInfo["alarmId"] as? String,
              let alarmId = UUID(uuidString: alarmIdString) else {
            print("⚠️ Cannot get alarmId from notification")
            return
        }

        guard let context = modelContext else {
            print("⚠️ modelContext is nil!")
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
            print("   Found \(alarms.count) alarms in database")
            if let alarm = alarms.first {
                currentAlarm = alarm
                showAlarmRinging = true
                print("✅ Showing alarm: \(alarm.label), showAlarmRinging = \(showAlarmRinging)")
            } else {
                print("❌ Alarm not found in database with ID: \(alarmId)")
            }
        } catch {
            print("❌ Error fetching alarm: \(error)")
        }

        // Reset flag after a delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.isHandlingAlarm = false
        }
    }

    func dismissAlarm() {
        print("🔕 [iOS] dismissAlarm called")

        // Save alarm ID before clearing to cancel its cascade
        if let alarmId = currentAlarm?.id {
            print("   Cancelling cascade for alarm: \(alarmId)")
            AlarmScheduler.shared.cancelPendingCascade(for: alarmId)
        }

        // Clear state
        showAlarmRinging = false
        currentAlarm = nil
        isHandlingAlarm = false

        // Clear all delivered notifications
        AlarmScheduler.shared.clearDeliveredNotifications()

        // Also remove all pending notifications (safety measure)
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()

        print("🔕 Alarm dismissed - all notifications cleared")
    }

    // MARK: - Auto-Cleanup on App Open

    /// Checks for delivered alarm notifications when app becomes active
    /// If found, shows the alarm screen and cancels remaining cascade
    func checkForDeliveredAlarms() async {
        print("🔍 [iOS] Checking for delivered alarm notifications...")

        // Skip if already showing alarm
        guard !showAlarmRinging else {
            print("   Already showing alarm, skipping")
            return
        }

        guard let context = modelContext else {
            print("⚠️ modelContext is nil!")
            return
        }

        // Get delivered alarm notifications
        let deliveredAlarms = await AlarmScheduler.shared.getDeliveredAlarmNotifications()

        guard let firstDelivered = deliveredAlarms.first else {
            print("   No delivered alarm notifications found")
            return
        }

        print("📬 Found \(deliveredAlarms.count) delivered alarm notification(s)")

        // Extract alarm ID from the first delivered notification
        guard let alarmIdString = firstDelivered.request.content.userInfo["alarmId"] as? String,
              let alarmId = UUID(uuidString: alarmIdString) else {
            print("⚠️ Cannot get alarmId from delivered notification")
            return
        }

        // Fetch alarm from SwiftData
        let descriptor = FetchDescriptor<Alarm>(
            predicate: #Predicate { $0.id == alarmId }
        )

        do {
            let alarms = try context.fetch(descriptor)
            if let alarm = alarms.first {
                print("✅ Auto-showing alarm: \(alarm.label)")

                // Cancel pending cascade notifications (keep only delivered for now)
                AlarmScheduler.shared.cancelPendingCascade(for: alarmId)

                // Trigger vibration to get attention
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)

                await MainActor.run {
                    self.currentAlarm = alarm
                    self.showAlarmRinging = true
                }
            } else {
                print("⚠️ Alarm not found in database, clearing notifications")
                AlarmScheduler.shared.clearDeliveredNotifications()
            }
        } catch {
            print("❌ Error fetching alarm: \(error)")
        }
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
        print("📥 [iOS] willPresent notification called")
        print("   Title: \(notification.request.content.title)")
        print("   Body: \(notification.request.content.body)")
        print("   UserInfo: \(notification.request.content.userInfo)")

        // Trigger immediate vibration for attention
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)

        // Show alarm screen instead of notification banner
        await MainActor.run {
            handler?.handleAlarmNotification(notification)
        }

        // Return sound to play critical alert
        // Don't show banner - we use fullScreenCover
        print("   Returning presentation options: [.sound]")
        return [.sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        print("📥 [iOS] didReceive response called")
        print("   Action: \(response.actionIdentifier)")
        print("   Title: \(response.notification.request.content.title)")

        // Trigger vibration when user interacts with notification
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)

        await MainActor.run {
            handler?.handleAlarmNotification(response.notification)
        }
    }
}
