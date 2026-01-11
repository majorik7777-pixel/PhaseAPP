import SwiftUI
import PhaseShared
import WatchKit
import UserNotifications

struct AlarmRingingView: View {
    let alarm: Alarm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var notificationHandler: NotificationHandler

    @State private var pulseScale: CGFloat = 1.0
    @State private var heartbeatScale: CGFloat = 1.0
    @State private var wristRaiseCount: Int = 0
    @State private var lastWristRaise: Date?
    @State private var runtimeSession: WKExtendedRuntimeSession?
    @State private var hapticPulseCount: Int = 0
    @State private var alarmStartTime: Date = Date()
    @AppStorage("hapticIntensityRaw") private var hapticIntensityRaw = "medium"
    @AppStorage("useHeartbeatPattern") private var useHeartbeatPattern = true

    private var hapticIntensity: HapticIntensity {
        HapticIntensity(rawValue: hapticIntensityRaw) ?? .medium
    }

    var body: some View {
        ZStack {
            // Dark background with subtle gradient
            LinearGradient(
                colors: [Color.black, Color(red: 0.1, green: 0.05, blue: 0.15)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()

                // Heartbeat animation indicator
                ZStack {
                    // Pulsing heart background
                    Circle()
                        .fill(Color.red.opacity(0.2))
                        .frame(width: 60, height: 60)
                        .scaleEffect(heartbeatScale)

                    Image(systemName: "heart.fill")
                        .font(.system(size: 30))
                        .foregroundColor(.red)
                        .scaleEffect(heartbeatScale)
                }

                // Alarm info
                VStack(spacing: 6) {
                    Text(alarm.label.isEmpty ? "Будильник" : alarm.label)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)

                    Text(alarm.time, style: .time)
                        .font(.system(size: 42, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(.orange)
                }

                Spacer()

                // Snooze button - ЯРКИЙ ОРАНЖЕВЫЙ
                Button {
                    snooze()
                } label: {
                    HStack {
                        Image(systemName: "bell.slash.fill")
                        Text("Отложить")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .background(Color.orange)
                .foregroundColor(.white)
                .cornerRadius(12)

                // Stop button - SWIPE TO STOP
                WatchSwipeToStopButton {
                    stopAlarm()
                }

                Spacer()
            }
            .padding()
        }
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled()
        .onAppear {
            print("🎬 AlarmRingingView appeared")
            alarmStartTime = Date()
            startExtendedRuntimeSession()
            startHeartbeatAnimation()
            detectWristRaises()
        }
        .onDisappear {
            print("👋 AlarmRingingView disappeared")

            // Останавливаем ВСЁ: звук, вибрацию, сессию
            Task { @MainActor in
                WatchAlarmAudioPlayer.shared.stopAlarmSound()
            }
            stopExtendedRuntimeSession()
            WatchHapticManager.shared.stopHeartbeatAlarm()
            runtimeSession?.invalidate()
            runtimeSession = nil
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            print("🔄 ScenePhase changed: \(oldPhase) → \(newPhase)")
            if newPhase == .background || newPhase == .inactive {
                print("⚠️ App going to background/inactive - stopping all alarm output")

                // Останавливаем звук
                Task { @MainActor in
                    WatchAlarmAudioPlayer.shared.stopAlarmSound()
                }

                stopExtendedRuntimeSession()
                WatchHapticManager.shared.stopHeartbeatAlarm()
                runtimeSession?.invalidate()
                runtimeSession = nil
            }
        }
    }

    // MARK: - Actions

    private func snooze() {
        print("💤 [Watch] Snooze button pressed")

        // Play confirmation haptic
        WKInterfaceDevice.current().play(.success)

        // Останавливаем звук
        WatchAlarmAudioPlayer.shared.stopAlarmSound()

        // Stop local session and haptics
        stopExtendedRuntimeSession()
        WatchHapticManager.shared.stopHeartbeatAlarm()
        cancelPendingAlarmNotifications()

        // Use NotificationHandler which stops WatchAlarmSession
        notificationHandler.snoozeAlarm(minutes: alarm.snoozeInterval)

        // Schedule snooze notification
        Task {
            try? await AlarmScheduler.shared.snoozeAlarm(alarm, minutes: alarm.snoozeInterval)
        }

        dismiss()
    }

    private func stopAlarm() {
        print("🛑 [Watch] Stop button pressed (long press completed)")

        // Play strong confirmation haptic
        WKInterfaceDevice.current().play(.stop)

        // Останавливаем звук
        WatchAlarmAudioPlayer.shared.stopAlarmSound()

        // Stop local session and haptics
        stopExtendedRuntimeSession()
        WatchHapticManager.shared.stopHeartbeatAlarm()
        cancelPendingAlarmNotifications()

        // Dismiss alarm (this stops WatchAlarmSession)
        notificationHandler.dismissAlarm()

        // Start Hard Check to verify user is actually awake
        Task { @MainActor in
            HardCheckManager.shared.startHardCheck(for: alarm)
        }

        dismiss()
    }

    private func cancelPendingAlarmNotifications() {
        Task { @MainActor in
            WatchConnectivityManager.shared.cancelSmartAlarmSession()
        }

        var identifiers: [String] = []
        for i in 0..<5 {
            identifiers.append("watch_\(alarm.id.uuidString)_cascade_\(i)")
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiers)
        print("🧹 Cancelled remaining watch alarm notifications")
    }

    // MARK: - Extended Runtime Session with Heartbeat Haptics

    private func startExtendedRuntimeSession() {
        print("🔔 Starting extended runtime session with heartbeat pattern...")
        let session = WKExtendedRuntimeSession()
        runtimeSession = session

        session.start()
        print("✅ Session started")

        hapticPulseCount = 0

        // Start heartbeat pattern using WKExtendedRuntimeSession
        // This ensures haptics continue even when screen is off
        session.notifyUser(hapticType: .notification, repeatHandler: { [self] _ in
            hapticPulseCount += 1

            // Calculate elapsed time for escalation
            let elapsed = Date().timeIntervalSince(alarmStartTime)

            // Perform heartbeat pattern: lub-DUB
            // First beat (lub) - delivered by notifyUser
            // Second beat (DUB) - scheduled after short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + getHeartbeatDelay(elapsed: elapsed)) {
                WKInterfaceDevice.current().play(getEscalatingHapticType(elapsed: elapsed))
            }

            // Play notification sound periodically for audio reinforcement
            if hapticPulseCount % getSoundFrequency(elapsed: elapsed) == 0 {
                WKInterfaceDevice.current().play(.notification)
            }

            // Return interval until next heartbeat cycle
            return getHeartbeatInterval(elapsed: elapsed)
        })

        // Первый звук сразу
        WKInterfaceDevice.current().play(.notification)
        WKInterfaceDevice.current().play(hapticIntensity.watchHapticType)

        print("✅ Extended runtime session started with heartbeat pattern")
    }

    /// Get delay between lub and DUB based on urgency
    private func getHeartbeatDelay(elapsed: TimeInterval) -> TimeInterval {
        switch elapsed {
        case 0..<10:
            return 0.15  // Slow heartbeat
        case 10..<30:
            return 0.12  // Normal heartbeat
        case 30..<60:
            return 0.10  // Fast heartbeat
        default:
            return 0.08  // Rapid heartbeat
        }
    }

    /// Get interval between heartbeat cycles (BPM escalation)
    private func getHeartbeatInterval(elapsed: TimeInterval) -> TimeInterval {
        switch elapsed {
        case 0..<10:
            return 1.0   // ~60 BPM - gentle wake
        case 10..<30:
            return 0.75  // ~80 BPM - normal
        case 30..<60:
            return 0.6   // ~100 BPM - urgent
        default:
            return 0.5   // ~120 BPM - critical
        }
    }

    /// Get haptic type based on elapsed time (escalating)
    private func getEscalatingHapticType(elapsed: TimeInterval) -> WKHapticType {
        switch elapsed {
        case 0..<10:
            return .click           // Gentle
        case 10..<30:
            return .notification    // Normal
        case 30..<60:
            return .start           // Strong
        default:
            return .stop            // Maximum
        }
    }

    /// How often to play sound (more frequent as time passes)
    private func getSoundFrequency(elapsed: TimeInterval) -> Int {
        switch elapsed {
        case 0..<10:
            return 4    // Every 4th heartbeat
        case 10..<30:
            return 3    // Every 3rd heartbeat
        case 30..<60:
            return 2    // Every 2nd heartbeat
        default:
            return 1    // Every heartbeat
        }
    }

    private func stopExtendedRuntimeSession() {
        guard let session = runtimeSession else {
            print("⚠️ Runtime session already stopped (nil)")
            return
        }
        print("🛑 Stopping extended runtime session...")
        session.invalidate()
        runtimeSession = nil
        print("✅ Extended runtime session stopped")
    }

    // MARK: - Heartbeat Animation

    private func startHeartbeatAnimation() {
        // Pulsing animation that mimics heartbeat
        withAnimation(
            .easeInOut(duration: 0.15)
            .repeatForever(autoreverses: true)
            .speed(0.8)
        ) {
            heartbeatScale = 1.15
        }

        // Additional pulse effect
        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
            pulseScale = 1.1
        }
    }

    // MARK: - Wrist Raise Detection

    private func detectWristRaises() {
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("WKApplicationDidBecomeActiveNotification"),
            object: nil,
            queue: .main
        ) { _ in
            handleWristRaise()
        }
    }

    private func handleWristRaise() {
        let now = Date()

        if let lastRaise = lastWristRaise,
           now.timeIntervalSince(lastRaise) < 3.0 {
            wristRaiseCount += 1
            if wristRaiseCount >= 1 {
                print("👋 Wrist raise detected - snoozing alarm")
                snooze()
                wristRaiseCount = 0
            }
        } else {
            wristRaiseCount = 1
        }

        lastWristRaise = now
    }
}

// MARK: - Watch Swipe To Stop Button

struct WatchSwipeToStopButton: View {
    let onStop: () -> Void

    @GestureState private var dragOffset: CGFloat = 0
    @State private var completed = false

    private let buttonWidth: CGFloat = 150
    private let knobSize: CGFloat = 44
    private let threshold: CGFloat = 90

    private var progress: CGFloat {
        min(1.0, max(0, dragOffset) / threshold)
    }

    var body: some View {
        ZStack {
            // Background track
            Capsule()
                .fill(Color.red.opacity(0.3))
                .frame(width: buttonWidth, height: 52)

            // Progress fill
            HStack {
                Capsule()
                    .fill(Color.red.opacity(0.5))
                    .frame(width: knobSize + dragOffset, height: 52)
                Spacer()
            }
            .frame(width: buttonWidth)

            // Slide text (fades out as you drag)
            HStack {
                Spacer()
                Text("Свайп →")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.7 * (1 - progress)))
                Spacer()
            }
            .padding(.leading, knobSize)
            .frame(width: buttonWidth)

            // Draggable knob
            HStack {
                Circle()
                    .fill(Color.red)
                    .frame(width: knobSize, height: knobSize)
                    .overlay(
                        Image(systemName: "stop.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                    )
                    .offset(x: dragOffset)
                    .gesture(
                        DragGesture()
                            .updating($dragOffset) { value, state, _ in
                                state = max(0, min(value.translation.width, buttonWidth - knobSize - 8))
                            }
                            .onEnded { value in
                                if value.translation.width > threshold && !completed {
                                    completed = true
                                    WKInterfaceDevice.current().play(.success)
                                    onStop()
                                }
                            }
                    )
                Spacer()
            }
            .padding(.leading, 4)
            .frame(width: buttonWidth)
        }
        .frame(width: buttonWidth, height: 52)
    }
}

#Preview {
    let alarm = Alarm(
        time: Date(),
        label: "Утренний будильник",
        snoozeInterval: 5
    )

    return AlarmRingingView(alarm: alarm)
        .environmentObject(NotificationHandler.shared)
}
