import SwiftUI
import PhaseShared
import UIKit

struct HealthKitOnboardingView: View {
    @Environment(HealthKitManager.self) private var healthKitManager
    @Binding var hasCompletedOnboarding: Bool
    @State private var currentPage = 0
    @State private var isRequestingPermission = false
    @State private var showError = false
    @State private var errorMessage = ""

    private let totalPages = 8

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Page indicator
                HStack(spacing: 6) {
                    ForEach(0..<totalPages, id: \.self) { index in
                        Circle()
                            .fill(index == currentPage ? Color.orange : Color.white.opacity(0.3))
                            .frame(width: index == currentPage ? 10 : 6, height: index == currentPage ? 10 : 6)
                            .animation(.spring(response: 0.3), value: currentPage)
                    }
                }
                .padding(.top, 20)

                // Content
                TabView(selection: $currentPage) {
                    WelcomePage()
                        .tag(0)

                    FeaturesPage()
                        .tag(1)

                    HowItWorksPage()
                        .tag(2)

                    SmartWakePage()
                        .tag(3)

                    WatchSleepTrackingPage()
                        .tag(4)

                    HealthKitPermissionPage(
                        isRequestingPermission: $isRequestingPermission,
                        onRequestPermission: requestHealthKitPermission,
                        onSkip: { withAnimation { currentPage = 6 } }
                    )
                    .tag(5)

                    NotificationPermissionPage(
                        isRequestingPermission: $isRequestingPermission,
                        onRequestPermission: requestNotificationPermission,
                        onSkip: { withAnimation { currentPage = 7 } }
                    )
                    .tag(6)

                    FocusModeSetupPage(
                        onOpenSettings: openSettings,
                        onSkip: completeOnboarding
                    )
                    .tag(7)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Navigation buttons
                HStack {
                    if currentPage > 0 && currentPage < 5 {
                        Button(action: { withAnimation { currentPage -= 1 } }) {
                            Text("Назад")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }

                    Spacer()

                    if currentPage < 5 {
                        Button(action: { withAnimation { currentPage += 1 } }) {
                            HStack(spacing: 8) {
                                Text("Далее")
                                    .font(.system(size: 17, weight: .semibold))
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 15, weight: .semibold))
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 14)
                            .background(Color.orange)
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
        .alert("Ошибка", isPresented: $showError) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
    }

    private func requestHealthKitPermission() {
        guard healthKitManager.isHealthKitAvailable else {
            withAnimation { currentPage = 6 }
            return
        }

        isRequestingPermission = true

        Task {
            do {
                try await healthKitManager.requestAuthorization()
                await MainActor.run {
                    isRequestingPermission = false
                    withAnimation { currentPage = 6 }
                }
            } catch {
                await MainActor.run {
                    isRequestingPermission = false
                    errorMessage = error.localizedDescription
                    showError = true
                }
            }
        }
    }

    private func requestNotificationPermission() {
        isRequestingPermission = true

        Task {
            do {
                let granted = try await AlarmScheduler.shared.requestAuthorization()
                await MainActor.run {
                    isRequestingPermission = false
                    print("📱 Notification permission: \(granted ? "granted" : "denied")")
                    // Переходим на страницу настройки Focus Mode
                    withAnimation { currentPage = 7 }
                }
            } catch {
                await MainActor.run {
                    isRequestingPermission = false
                    // Даже если не удалось — переходим на следующую страницу
                    withAnimation { currentPage = 7 }
                }
            }
        }
    }

    private func openSettings() {
        // Open main Settings app (no reliable deep link to Focus settings)
        if let url = URL(string: "App-prefs:") {
            UIApplication.shared.open(url)
        }
    }

    private func completeOnboarding() {
        hasCompletedOnboarding = true
    }
}

// MARK: - Welcome Page

private struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // App icon placeholder
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.15))
                    .frame(width: 120, height: 120)

                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 56))
                    .foregroundColor(.orange)
            }

            VStack(spacing: 12) {
                Text("Добро пожаловать в Phase")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Умный будильник, который заботится о вашем сне")
                    .font(.system(size: 17))
                    .foregroundColor(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Features Page

private struct FeaturesPage: View {
    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            Text("Возможности")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.white)

            VStack(spacing: 20) {
                FeatureRow(
                    icon: "waveform.path.ecg",
                    title: "Анализ фаз сна",
                    description: "Отслеживание глубокого сна, REM и пробуждений"
                )

                FeatureRow(
                    icon: "heart.fill",
                    title: "Мониторинг здоровья",
                    description: "Пульс и вариабельность сердечного ритма"
                )

                FeatureRow(
                    icon: "sunrise.fill",
                    title: "Умное пробуждение",
                    description: "Будильник в оптимальную фазу сна"
                )

                FeatureRow(
                    icon: "chart.xyaxis.line",
                    title: "Статистика и инсайты",
                    description: "Персональные рекомендации для лучшего сна"
                )
            }
            .padding(.horizontal, 24)

            Spacer()
            Spacer()
        }
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.15))
                    .frame(width: 48, height: 48)

                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(.orange)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()
        }
    }
}

// MARK: - How It Works Page

private struct HowItWorksPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("Как это работает")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.white)

            // Steps visualization
            VStack(spacing: 0) {
                WorkflowStep(
                    number: 1,
                    icon: "moon.zzz.fill",
                    title: "Запустите «Сон»",
                    description: "Перед сном откройте приложение на часах и нажмите «Начать сон»",
                    color: .cyan,
                    isLast: false
                )

                WorkflowStep(
                    number: 2,
                    icon: "waveform.path.ecg",
                    title: "Отслеживание",
                    description: "Часы анализируют ваш пульс и определяют фазы сна",
                    color: .purple,
                    isLast: false
                )

                WorkflowStep(
                    number: 3,
                    icon: "sunrise.fill",
                    title: "Умное пробуждение",
                    description: "Будильник разбудит вас в лёгкой фазе сна",
                    color: .orange,
                    isLast: false
                )

                WorkflowStep(
                    number: 4,
                    icon: "figure.walk",
                    title: "Проверка",
                    description: "Приложение убедится, что вы действительно встали",
                    color: .green,
                    isLast: true
                )
            }
            .padding(.horizontal, 24)

            Spacer()
            Spacer()
        }
    }
}

private struct WorkflowStep: View {
    let number: Int
    let icon: String
    let title: String
    let description: String
    let color: Color
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Number and line
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 40, height: 40)

                    Image(systemName: icon)
                        .font(.system(size: 18))
                        .foregroundColor(color)
                }

                if !isLast {
                    Rectangle()
                        .fill(color.opacity(0.3))
                        .frame(width: 2, height: 40)
                }
            }

            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, isLast ? 0 : 16)

            Spacer()
        }
    }
}

// MARK: - Smart Wake Page

private struct SmartWakePage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Animated sunrise icon
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.orange.opacity(0.3), Color.yellow.opacity(0.1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 120, height: 120)

                Image(systemName: "sunrise.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.orange, .yellow],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
            }

            VStack(spacing: 12) {
                Text("Smart Wake")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Умное пробуждение в лёгкой фазе сна")
                    .font(.system(size: 17))
                    .foregroundColor(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
            }

            // Explanation cards
            VStack(spacing: 16) {
                SmartWakeCard(
                    icon: "clock.arrow.circlepath",
                    title: "Окно пробуждения",
                    description: "Установите окно 10-60 минут до будильника. Phase разбудит вас в оптимальный момент.",
                    color: .cyan
                )

                SmartWakeCard(
                    icon: "brain.head.profile",
                    title: "Фазы сна",
                    description: "Пробуждение в лёгкой фазе = бодрость и хорошее настроение весь день.",
                    color: .purple
                )

                SmartWakeCard(
                    icon: "heart.fill",
                    title: "Мягкая вибрация",
                    description: "Сначала мягкий heartbeat-паттерн, затем постепенное усиление.",
                    color: .red
                )
            }
            .padding(.horizontal, 24)

            Spacer()
            Spacer()
        }
    }
}

private struct SmartWakeCard: View {
    let icon: String
    let title: String
    let description: String
    let color: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(color)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .padding(14)
        .background(Color.white.opacity(0.05))
        .cornerRadius(12)
    }
}

// MARK: - Watch Sleep Tracking Page

private struct WatchSleepTrackingPage: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Watch icon
            ZStack {
                Circle()
                    .fill(Color.cyan.opacity(0.15))
                    .frame(width: 120, height: 120)

                Image(systemName: "applewatch")
                    .font(.system(size: 56))
                    .foregroundColor(.cyan)
            }

            VStack(spacing: 12) {
                Text("Apple Watch")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Ключ к точному анализу сна")
                    .font(.system(size: 17))
                    .foregroundColor(.white.opacity(0.6))
            }

            // Important points
            VStack(spacing: 16) {
                ImportantPoint(
                    icon: "moon.zzz.fill",
                    title: "Запустите «Начать сон»",
                    description: "Откройте Phase на часах и нажмите кнопку перед тем, как лечь спать",
                    isWarning: true
                )

                ImportantPoint(
                    icon: "applewatch.watchface",
                    title: "Носите часы ночью",
                    description: "Для определения фаз сна нужны данные пульса с часов",
                    isWarning: false
                )

                ImportantPoint(
                    icon: "battery.75percent",
                    title: "Зарядите часы",
                    description: "Рекомендуем минимум 30% заряда перед сном. При низком заряде сработает запасной будильник на iPhone",
                    isWarning: false
                )

                ImportantPoint(
                    icon: "bell.badge.fill",
                    title: "Heartbeat-вибрация",
                    description: "Будильник на часах вибрирует как сердцебиение и усиливается со временем",
                    isWarning: false
                )
            }
            .padding(.horizontal, 24)

            Spacer()
            Spacer()
        }
    }
}

private struct ImportantPoint: View {
    let icon: String
    let title: String
    let description: String
    let isWarning: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(isWarning ? Color.orange.opacity(0.2) : Color.white.opacity(0.1))
                    .frame(width: 36, height: 36)

                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(isWarning ? .orange : .white.opacity(0.8))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isWarning ? .orange : .white)

                Text(description)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
    }
}

// MARK: - HealthKit Permission Page

private struct HealthKitPermissionPage: View {
    @Binding var isRequestingPermission: Bool
    let onRequestPermission: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Health icon
            ZStack {
                Circle()
                    .fill(Color.red.opacity(0.15))
                    .frame(width: 100, height: 100)

                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.red)
            }

            VStack(spacing: 12) {
                Text("Доступ к данным здоровья")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Phase использует данные из Apple Health для анализа вашего сна и умного пробуждения")
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            // Permissions list
            VStack(alignment: .leading, spacing: 16) {
                PermissionRow(icon: "bed.double.fill", text: "Анализ сна", color: .purple)
                PermissionRow(icon: "heart.fill", text: "Частота пульса", color: .red)
                PermissionRow(icon: "waveform.path", text: "Вариабельность пульса (HRV)", color: .pink)
            }
            .padding(.horizontal, 32)

            Spacer()

            // Action buttons
            VStack(spacing: 12) {
                Button(action: onRequestPermission) {
                    HStack {
                        if isRequestingPermission {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .black))
                        } else {
                            Text("Разрешить доступ")
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(isRequestingPermission)

                Button(action: onSkip) {
                    Text("Пропустить")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.5))
                }
                .disabled(isRequestingPermission)
            }
            .padding(.horizontal, 24)

            Text("Вы можете изменить это в настройках")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.3))
                .padding(.bottom, 20)
        }
    }
}

// MARK: - Notification Permission Page

private struct NotificationPermissionPage: View {
    @Binding var isRequestingPermission: Bool
    let onRequestPermission: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Bell icon
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.15))
                    .frame(width: 100, height: 100)

                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.orange)
            }

            VStack(spacing: 12) {
                Text("Разрешите уведомления")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Уведомления необходимы для работы будильника. Без них будильник не сможет разбудить вас вовремя.")
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            // Why notifications are important
            VStack(alignment: .leading, spacing: 16) {
                NotificationFeatureRow(
                    icon: "alarm.fill",
                    text: "Гарантированное пробуждение",
                    description: "Будильник сработает даже если приложение закрыто"
                )
                NotificationFeatureRow(
                    icon: "sun.max.fill",
                    text: "Умное пробуждение",
                    description: "Уведомление в оптимальную фазу сна"
                )
                NotificationFeatureRow(
                    icon: "speaker.wave.2.fill",
                    text: "Звук и вибрация",
                    description: "Надежное пробуждение со звуком"
                )
            }
            .padding(.horizontal, 24)

            Spacer()

            // Action buttons
            VStack(spacing: 12) {
                Button(action: onRequestPermission) {
                    HStack {
                        if isRequestingPermission {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .black))
                        } else {
                            Text("Разрешить уведомления")
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(isRequestingPermission)

                Button(action: onSkip) {
                    Text("Не сейчас")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.5))
                }
                .disabled(isRequestingPermission)
            }
            .padding(.horizontal, 24)

            Text("⚠️ Будильник не будет работать без уведомлений")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.orange.opacity(0.8))
                .padding(.bottom, 20)
        }
    }
}

private struct NotificationFeatureRow: View {
    let icon: String
    let text: String
    let description: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.orange)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(text)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()
        }
    }
}

private struct PermissionRow: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(color)
                .frame(width: 24)

            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.8))

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(.green.opacity(0.8))
        }
    }
}

// MARK: - Focus Mode Setup Page

private struct FocusModeSetupPage: View {
    let onOpenSettings: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Moon icon
            ZStack {
                Circle()
                    .fill(Color.indigo.opacity(0.15))
                    .frame(width: 100, height: 100)

                Image(systemName: "moon.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.indigo)
            }

            VStack(spacing: 12) {
                Text("Режим «Сон»")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Чтобы будильник разбудил вас даже в режиме «Сон», добавьте Phase в разрешённые приложения")
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            // Step-by-step instructions
            VStack(alignment: .leading, spacing: 16) {
                InstructionRow(step: 1, text: "Откройте «Настройки» → «Фокусирование»")
                InstructionRow(step: 2, text: "Выберите режим «Сон»")
                InstructionRow(step: 3, text: "В разделе «Приложения» добавьте Phase")
            }
            .padding(.horizontal, 24)

            Spacer()

            // Buttons
            VStack(spacing: 12) {
                Button(action: onOpenSettings) {
                    Text("Открыть настройки")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Button(action: onSkip) {
                    Text("Готово")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

                Button(action: onSkip) {
                    Text("Не использую режим «Сон»")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }
}

private struct InstructionRow: View {
    let step: Int
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Text("\(step)")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.black)
                .frame(width: 24, height: 24)
                .background(Color.orange)
                .clipShape(Circle())

            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.8))

            Spacer()
        }
    }
}

#Preview {
    HealthKitOnboardingView(hasCompletedOnboarding: .constant(false))
        .environment(HealthKitManager())
}
