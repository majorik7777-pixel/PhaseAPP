import Foundation
import WatchKit
import UserNotifications
import SwiftData
import PhaseShared
import Combine

/// Manages WKExtendedRuntimeSession for reliable alarm delivery on watchOS
/// Uses scheduled session start for reliable background wakeup
@MainActor
final class WatchAlarmSession: NSObject, ObservableObject {
    static let shared = WatchAlarmSession()

    // MARK: - Published State

    @Published var isAlarmActive = false
    @Published var currentAlarmId: UUID?

    // MARK: - Private

    /// Active alarm session (when alarm is ringing)
    private var alarmSession: WKExtendedRuntimeSession?

    /// Scheduled sessions waiting to start at alarm time
    private var scheduledSessions: [UUID: WKExtendedRuntimeSession] = [:]

    /// Mapping from session to alarm ID
    private var sessionToAlarmId: [ObjectIdentifier: UUID] = [:]

    private var hapticTimer: Timer?
    private var hapticCount = 0
    private var alarmStartTime: Date?

    private override init() {
        super.init()
        setupHardCheckObserver()
    }

    private func setupHardCheckObserver() {
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("HardCheckAlarmRestart"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                guard let self = self,
                      let userInfo = notification.userInfo,
                      let alarmId = userInfo["alarmId"] as? UUID else { return }

                print("🔔 WatchAlarmSession: Received HardCheckAlarmRestart notification")
                self.triggerAlarm(id: alarmId)
            }
        }
    }

    // MARK: - Schedule Alarm Session

    /// Schedule an alarm to fire at specific time
    /// Uses WKExtendedRuntimeSession.start(at:) for system-managed wakeup
    func scheduleAlarm(id: UUID, at fireDate: Date) {
        print("⏰ WatchAlarmSession: Scheduling alarm \(id) for \(fireDate.formatted(date: .omitted, time: .shortened))")

        // Cancel existing session for this alarm if any
        if let existingSession = scheduledSessions[id] {
            existingSession.invalidate()
            scheduledSessions.removeValue(forKey: id)
        }

        // Create new session
        let session = WKExtendedRuntimeSession()
        session.delegate = self

        // Store mapping
        scheduledSessions[id] = session
        sessionToAlarmId[ObjectIdentifier(session)] = id

        // КЛЮЧЕВОЙ МОМЕНТ: Планируем запуск сессии на время будильника
        // Система сама разбудит приложение в нужное время!
        session.start(at: fireDate)

        print("✅ WatchAlarmSession: Session scheduled to start at \(fireDate)")
    }

    /// Cancel a scheduled alarm
    func cancelAlarm(id: UUID) {
        print("🗑️ WatchAlarmSession: Cancelling alarm \(id)")

        // Cancel scheduled session
        if let session = scheduledSessions[id] {
            sessionToAlarmId.removeValue(forKey: ObjectIdentifier(session))
            session.invalidate()
            scheduledSessions.removeValue(forKey: id)
        }

        // Stop if currently ringing
        if currentAlarmId == id {
            stopAlarm()
        }
    }

    /// Cancel all scheduled alarms
    func cancelAllAlarms() {
        print("🗑️ WatchAlarmSession: Cancelling all alarms")

        for (_, session) in scheduledSessions {
            session.invalidate()
        }
        scheduledSessions.removeAll()
        sessionToAlarmId.removeAll()

        if isAlarmActive {
            stopAlarm()
        }
    }

    // MARK: - Trigger Alarm

    /// Trigger the alarm - start session and haptics
    func triggerAlarm(id: UUID) {
        guard !isAlarmActive else {
            print("⚠️ WatchAlarmSession: Alarm already active")
            return
        }

        print("🚨 WatchAlarmSession: Triggering alarm \(id)")

        currentAlarmId = id
        isAlarmActive = true
        alarmStartTime = Date()
        hapticCount = 0

        // Start extended runtime session for background execution
        startAlarmSession()

        // Notify the NotificationHandler to show UI
        NotificationHandler.shared.triggerAlarmFromSession(alarmId: id)
    }

    // MARK: - Extended Runtime Session

    private func startAlarmSession(existingSession: WKExtendedRuntimeSession? = nil) {
        print("🔔 WatchAlarmSession: Starting alarm (sound + haptics)")

        // Use existing session if provided, otherwise create new one
        if let session = existingSession {
            alarmSession = session
        } else {
            let session = WKExtendedRuntimeSession()
            session.delegate = self
            alarmSession = session
            session.start()
        }

        // 1. Запускаем НЕПРЕРЫВНЫЙ ЗВУК
        Task { @MainActor in
            WatchAlarmAudioPlayer.shared.startAlarmSound()
        }

        // 2. Запускаем вибрацию
        startHapticPattern()
    }

    /// Start the heartbeat-style haptic pattern
    private func startHapticPattern() {
        print("💓 WatchAlarmSession: Starting heartbeat haptic pattern")

        // Use the session's notifyUser for continuous haptics
        guard let session = alarmSession else {
            // Fallback to timer-based haptics
            startTimerBasedHaptics()
            return
        }

        // Capture start time for calculations
        let startTime = alarmStartTime ?? Date()

        // notifyUser provides reliable background haptics
        session.notifyUser(hapticType: .notification) { [weak self] _ in
            // Check if alarm is still active on main actor
            var shouldContinue = false
            let semaphore = DispatchSemaphore(value: 0)

            Task { @MainActor [weak self] in
                guard let self = self else {
                    semaphore.signal()
                    return
                }
                shouldContinue = self.isAlarmActive
                self.hapticCount += 1
                semaphore.signal()
            }

            _ = semaphore.wait(timeout: .now() + 0.1)

            guard shouldContinue else {
                return 0 // Stop
            }

            // Calculate timing based on elapsed time
            let elapsed = Date().timeIntervalSince(startTime)
            let delay = Self.calculateHeartbeatDelay(elapsed: elapsed)
            let haptic = Self.calculateEscalatingHaptic(elapsed: elapsed)
            let interval = Self.calculateHeartbeatInterval(elapsed: elapsed)
            let soundFreq = Self.calculateSoundFrequency(elapsed: elapsed)

            // Play second beat of heartbeat pattern
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                WKInterfaceDevice.current().play(haptic)
            }

            // Play sound periodically
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if self.hapticCount % soundFreq == 0 {
                    WKInterfaceDevice.current().play(.notification)
                }
            }

            // Return interval until next heartbeat
            return interval
        }

        // Play initial sound
        WKInterfaceDevice.current().play(.notification)
    }

    /// Fallback timer-based haptics if session doesn't support notifyUser
    private func startTimerBasedHaptics() {
        print("💓 WatchAlarmSession: Starting timer-based haptics (fallback)")

        let startTime = alarmStartTime ?? Date()

        hapticTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self = self else { return }

                guard self.isAlarmActive else {
                    self.hapticTimer?.invalidate()
                    self.hapticTimer = nil
                    return
                }

                self.hapticCount += 1

                let elapsed = Date().timeIntervalSince(startTime)
                let haptic = Self.calculateEscalatingHaptic(elapsed: elapsed)

                // Heartbeat pattern: lub-DUB
                WKInterfaceDevice.current().play(.click)

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    WKInterfaceDevice.current().play(haptic)
                }

                // Sound every few beats
                if self.hapticCount % 4 == 0 {
                    WKInterfaceDevice.current().play(.notification)
                }
            }
        }
    }

    // MARK: - Heartbeat Timing (Escalating) - Static methods for use in closures

    private static func calculateHeartbeatDelay(elapsed: TimeInterval) -> TimeInterval {
        switch elapsed {
        case 0..<10: return 0.15   // ~60 BPM
        case 10..<30: return 0.12  // ~80 BPM
        case 30..<60: return 0.10  // ~100 BPM
        default: return 0.08      // ~120 BPM
        }
    }

    private static func calculateHeartbeatInterval(elapsed: TimeInterval) -> TimeInterval {
        switch elapsed {
        case 0..<10: return 1.0    // Gentle
        case 10..<30: return 0.75  // Normal
        case 30..<60: return 0.6   // Urgent
        default: return 0.5       // Critical
        }
    }

    private static func calculateEscalatingHaptic(elapsed: TimeInterval) -> WKHapticType {
        switch elapsed {
        case 0..<10: return .click
        case 10..<30: return .notification
        case 30..<60: return .start
        default: return .stop  // Strongest
        }
    }

    private static func calculateSoundFrequency(elapsed: TimeInterval) -> Int {
        switch elapsed {
        case 0..<10: return 4
        case 10..<30: return 3
        case 30..<60: return 2
        default: return 1
        }
    }

    // MARK: - Stop Alarm

    func stopAlarm() {
        print("🛑 WatchAlarmSession: Stopping alarm")

        isAlarmActive = false
        currentAlarmId = nil
        alarmStartTime = nil
        hapticCount = 0

        // 1. Останавливаем ЗВУК
        Task { @MainActor in
            WatchAlarmAudioPlayer.shared.stopAlarmSound()
        }

        // 2. Stop haptic timer
        hapticTimer?.invalidate()
        hapticTimer = nil

        // 3. Invalidate session
        alarmSession?.invalidate()
        alarmSession = nil

        print("✅ WatchAlarmSession: Alarm stopped (sound + haptics)")
    }

    /// Snooze the current alarm
    func snoozeAlarm(minutes: Int) {
        guard let alarmId = currentAlarmId else { return }

        print("💤 WatchAlarmSession: Snoozing alarm for \(minutes) minutes")

        // Schedule new alarm
        let snoozeDate = Date().addingTimeInterval(TimeInterval(minutes * 60))
        scheduleAlarm(id: alarmId, at: snoozeDate)

        // Stop current alarm
        stopAlarm()
    }
}

// MARK: - WKExtendedRuntimeSessionDelegate

extension WatchAlarmSession: WKExtendedRuntimeSessionDelegate {

    /// Вызывается когда сессия СТАРТУЕТ
    /// Если это запланированная сессия - значит пришло время будильника!
    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        print("✅ WatchAlarmSession: Extended runtime session started")

        Task { @MainActor in
            // Проверяем, это запланированная сессия?
            let sessionId = ObjectIdentifier(extendedRuntimeSession)

            if let alarmId = self.sessionToAlarmId[sessionId] {
                // ЭТО ВРЕМЯ БУДИЛЬНИКА! Сессия стартовала по расписанию
                print("🔔 WatchAlarmSession: Scheduled session started - ALARM TIME!")

                // Убираем из scheduled
                self.scheduledSessions.removeValue(forKey: alarmId)
                self.sessionToAlarmId.removeValue(forKey: sessionId)

                // Запускаем будильник с уже запущенной сессией
                self.currentAlarmId = alarmId
                self.isAlarmActive = true
                self.alarmStartTime = Date()
                self.hapticCount = 0

                // Используем уже запущенную сессию
                self.startAlarmSession(existingSession: extendedRuntimeSession)

                // Показываем UI
                NotificationHandler.shared.triggerAlarmFromSession(alarmId: alarmId)
            } else {
                // Это сессия, запущенная вручную через triggerAlarm
                print("ℹ️ WatchAlarmSession: Manual session started")
            }
        }
    }

    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        print("⚠️ WatchAlarmSession: Extended runtime session will expire")

        Task { @MainActor in
            if self.isAlarmActive {
                // Пытаемся продлить - воспроизводим haptic
                WKInterfaceDevice.current().play(.notification)
            }
        }
    }

    nonisolated func extendedRuntimeSession(
        _ extendedRuntimeSession: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
        error: Error?
    ) {
        print("🔚 WatchAlarmSession: Session invalidated - reason: \(reason.rawValue), error: \(error?.localizedDescription ?? "none")")

        Task { @MainActor in
            // Убираем из tracking если была scheduled
            let sessionId = ObjectIdentifier(extendedRuntimeSession)
            if let alarmId = self.sessionToAlarmId[sessionId] {
                self.scheduledSessions.removeValue(forKey: alarmId)
                self.sessionToAlarmId.removeValue(forKey: sessionId)
            }

            if self.isAlarmActive {
                // Session ended unexpectedly while alarm was active
                print("⚠️ WatchAlarmSession: Session ended while alarm active - user may have ignored")
            }
        }
    }
}

// MARK: - NotificationHandler Extension

extension NotificationHandler {
    /// Called by WatchAlarmSession to show alarm UI
    func triggerAlarmFromSession(alarmId: UUID) {
        print("🔔 NotificationHandler: Triggered from WatchAlarmSession")

        guard let context = modelContext else {
            print("⚠️ modelContext is nil!")
            return
        }

        // Fetch alarm from SwiftData
        let descriptor = FetchDescriptor<Alarm>(
            predicate: #Predicate { $0.id == alarmId }
        )

        do {
            let alarms = try context.fetch(descriptor)
            if let alarm = alarms.first {
                currentAlarm = alarm
                showAlarmRinging = true
                print("✅ Showing alarm from session: \(alarm.label)")
            } else {
                print("⚠️ Alarm not found for session trigger")
            }
        } catch {
            print("❌ Error fetching alarm: \(error)")
        }
    }
}
