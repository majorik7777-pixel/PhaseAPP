import SwiftUI
import PhaseShared
import AVFoundation
import AudioToolbox

struct AlarmRingingView: View {
    let alarm: Alarm
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var notificationHandler: NotificationHandler

    @State private var audioPlayer: AVAudioPlayer?
    @State private var soundTimer: Timer?
    @State private var pulseScale: CGFloat = 1.0
    @AppStorage("hapticIntensityRaw") private var hapticIntensityRaw = "medium"

    private var hapticIntensity: HapticIntensity {
        HapticIntensity(rawValue: hapticIntensityRaw) ?? .medium
    }

    var body: some View {
        ZStack {
            // Dark background
            Color.black.ignoresSafeArea()

            VStack(spacing: 30) {
                Spacer()

                // Alarm icon
                Image(systemName: "alarm.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.gray)

                // Alarm label
                Text(alarm.label.isEmpty ? "Будильник" : alarm.label)
                    .font(.title2)
                    .fontWeight(.medium)
                    .foregroundColor(.white)

                // Time with pulse animation
                Text(alarm.time, style: .time)
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .scaleEffect(pulseScale)

                Spacer()
                Spacer()

                // Snooze button - BRIGHT ORANGE (like iOS native)
                Button {
                    snooze()
                } label: {
                    Text("Отложить")
                        .font(.title2.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 22)
                }
                .buttonStyle(.plain)
                .background(Color.orange)
                .foregroundColor(.white)
                .cornerRadius(16)

                // Swipe to Stop button (like iOS native)
                SwipeToStopButton {
                    stopAlarm()
                }
                .padding(.top, 8)

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .interactiveDismissDisabled()
        .onAppear {
            print("🎬 [iOS] AlarmRingingView appeared for alarm: \(alarm.label)")
            setupAudioSession()
            startAlarmSound()
            startPulseAnimation()
            HapticManager.shared.startAlarmHaptic(intensity: hapticIntensity)
            print("✅ [iOS] Alarm sound and haptics started")
        }
        .onDisappear {
            print("👋 [iOS] AlarmRingingView disappeared")
            stopAlarmSound()
            HapticManager.shared.stopAlarmHaptic()
        }
    }

    // MARK: - Actions

    private func snooze() {
        print("💤 [iOS] Snooze button pressed for \(alarm.snoozeInterval) minutes")
        stopAlarmSound()
        HapticManager.shared.stopAlarmHaptic()
        notificationHandler.dismissAlarm()
        Task {
            try? await AlarmScheduler.shared.snoozeAlarm(alarm, minutes: alarm.snoozeInterval)
        }
    }

    private func stopAlarm() {
        print("🛑 [iOS] Stop alarm button pressed")
        stopAlarmSound()
        HapticManager.shared.stopAlarmHaptic()

        // Trigger survey and hard check BEFORE dismissing
        // This ensures SurveyManager state is set before the view closes
        Task { @MainActor in
            // Set up survey flow first
            SurveyManager.shared.handleAlarmStopped(alarm: alarm)

            // Start Hard Check to verify user is actually awake
            HardCheckManager.shared.startHardCheck(for: alarm)

            // Now dismiss the alarm screen
            // The MainTabView will detect this and show survey if needed
            notificationHandler.dismissAlarm()
        }
    }

    // MARK: - Audio

    private func setupAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            // .playback позволяет воспроизводить звук даже в беззвучном режиме
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            print("✅ Audio session configured")
        } catch {
            print("❌ Failed to setup audio session: \(error)")
        }
    }

    private func startAlarmSound() {
        // Загружаем звук из bundle приложения
        guard let url = Bundle.main.url(forResource: "alarm", withExtension: "caf") else {
            print("❌ alarm.caf not found in bundle!")
            startFallbackSound()
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1  // Бесконечный цикл
            audioPlayer?.volume = 1.0
            audioPlayer?.prepareToPlay()
            if audioPlayer?.play() == true {
                print("🔊 Playing alarm.caf from bundle")
                startVibrationTimer()
                return
            }
        } catch {
            print("❌ Cannot play alarm.caf: \(error)")
        }

        // Fallback: используем системные звуки
        print("⚠️ Using fallback sound")
        startFallbackSound()
    }

    private func startFallbackSound() {
        // Воспроизводим системный звук и вибрацию в цикле
        playFallbackSoundOnce()
        soundTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            // Воспроизводим звук и вибрацию
            AudioServicesPlaySystemSound(1315)
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
    }

    private func playFallbackSoundOnce() {
        // System Sound IDs: 1005=Alarm, 1304=Alert, 1315=Anticipate
        AudioServicesPlaySystemSound(1315)
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    private func startVibrationTimer() {
        // Вибрация каждые 1.5 секунды
        soundTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        // Первая вибрация сразу
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    private func stopAlarmSound() {
        // Останавливаем таймер звука
        soundTimer?.invalidate()
        soundTimer = nil

        audioPlayer?.stop()
        audioPlayer = nil

        // Деактивируем audio session
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startPulseAnimation() {
        withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
            pulseScale = 1.05
        }
    }
}

// MARK: - Swipe to Stop Button

/// iOS-style swipe to stop button like native Alarm app
struct SwipeToStopButton: View {
    let onStop: () -> Void

    @State private var offset: CGFloat = 0
    @State private var isDragging = false

    private let buttonHeight: CGFloat = 70
    private let thumbSize: CGFloat = 56
    private let padding: CGFloat = 7

    var body: some View {
        GeometryReader { geometry in
            let maxOffset = geometry.size.width - thumbSize - (padding * 2)

            ZStack(alignment: .leading) {
                // Background track
                Capsule()
                    .fill(Color.white.opacity(0.1))

                // Label (fades out as you drag)
                HStack {
                    Spacer()
                    Text("смахнуть и остановить")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.gray.opacity(0.8))
                        .opacity(1 - (offset / maxOffset) * 1.5)
                    Spacer()
                }

                // Draggable thumb
                Circle()
                    .fill(Color.gray.opacity(0.4))
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(
                        Image(systemName: "chevron.right.2")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                    )
                    .offset(x: padding + offset)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                isDragging = true
                                let newOffset = max(0, min(value.translation.width, maxOffset))
                                offset = newOffset

                                // Haptic feedback at intervals
                                if Int(newOffset) % 50 == 0 && newOffset > 0 {
                                    let generator = UIImpactFeedbackGenerator(style: .light)
                                    generator.impactOccurred()
                                }
                            }
                            .onEnded { value in
                                isDragging = false

                                if offset >= maxOffset * 0.8 {
                                    // Success - stop alarm
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        offset = maxOffset
                                    }

                                    // Success haptic
                                    let generator = UINotificationFeedbackGenerator()
                                    generator.notificationOccurred(.success)

                                    // Delay slightly for animation
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        onStop()
                                    }
                                } else {
                                    // Snap back
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                                        offset = 0
                                    }
                                }
                            }
                    )
            }
        }
        .frame(height: buttonHeight)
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
