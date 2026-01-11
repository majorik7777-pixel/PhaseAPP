import SwiftUI
import PhaseShared
import WatchKit

/// Sleep Mode view - displays time and countdown to alarm on black background
/// Similar to Apple's native sleep tracking mode
struct SleepModeView: View {
    let alarm: Alarm?
    let onExit: () -> Void

    @State private var currentTime = Date()
    @State private var timer: Timer?
    @State private var isAlwaysOnDisplay = false

    private let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMM"
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter
    }()

    var body: some View {
        ZStack {
            // Pure black background for OLED power saving
            Color.black
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Current time - large display
                Text(timeFormatter.string(from: currentTime))
                    .font(.system(size: 60, weight: .thin, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()

                // Date
                Text(dateFormatter.string(from: currentTime))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.top, 4)

                Spacer()

                // Alarm countdown if alarm is set
                if let alarm = alarm, alarm.isEnabled {
                    alarmCountdownSection(alarm: alarm)
                }

                Spacer()

                // Exit button - subtle
                Button {
                    exitSleepMode()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark.circle")
                            .font(.system(size: 14))
                        Text("Завершить")
                            .font(.system(size: 13))
                    }
                    .foregroundColor(.white.opacity(0.4))
                }
                .buttonStyle(.plain)
                .padding(.bottom, 8)
            }
        }
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled()
        .onAppear {
            startTimer()
            enableAlwaysOnDisplay()
        }
        .onDisappear {
            stopTimer()
            disableAlwaysOnDisplay()
        }
    }

    // MARK: - Alarm Countdown Section

    @ViewBuilder
    private func alarmCountdownSection(alarm: Alarm) -> some View {
        VStack(spacing: 8) {
            // Alarm icon and label
            HStack(spacing: 6) {
                Image(systemName: "alarm.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.orange)

                Text(alarm.label.isEmpty ? "Будильник" : alarm.label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
            }

            // Alarm time
            Text(timeFormatter.string(from: alarm.time))
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .foregroundColor(.orange)
                .monospacedDigit()

            // Time remaining
            if let remaining = timeUntilAlarm(alarm) {
                Text(remaining)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - Time Calculations

    private func timeUntilAlarm(_ alarm: Alarm) -> String? {
        let now = currentTime
        var alarmTime = alarm.time

        // If alarm time is in the past, add a day
        if alarmTime < now {
            alarmTime = Calendar.current.date(byAdding: .day, value: 1, to: alarmTime) ?? alarmTime
        }

        let interval = alarmTime.timeIntervalSince(now)
        guard interval > 0 else { return nil }

        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60

        if hours > 0 {
            return "через \(hours)ч \(minutes)м"
        } else if minutes > 0 {
            return "через \(minutes) мин"
        } else {
            return "менее минуты"
        }
    }

    // MARK: - Timer

    private func startTimer() {
        currentTime = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            currentTime = Date()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Always On Display

    private func enableAlwaysOnDisplay() {
        // Keep screen dim but visible
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
        isAlwaysOnDisplay = true
    }

    private func disableAlwaysOnDisplay() {
        isAlwaysOnDisplay = false
    }

    // MARK: - Exit

    private func exitSleepMode() {
        WKInterfaceDevice.current().play(.click)
        onExit()
    }
}

// MARK: - Preview

#Preview {
    let alarm = Alarm(
        time: Date().addingTimeInterval(6 * 3600),
        label: "Подъём",
        snoozeInterval: 5
    )

    return SleepModeView(alarm: alarm) {
        print("Exit sleep mode")
    }
}
