import SwiftUI
import SwiftData
import PhaseShared
import HealthKit
import UserNotifications

struct SettingsView: View {
    @AppStorage("defaultSnoozeInterval") private var defaultSnooze = 5
    @AppStorage("hapticIntensityRaw") private var hapticIntensityRaw = "medium"
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("diaryTabEnabled") private var diaryTabEnabled = true
    @EnvironmentObject private var watchConnectivity: WatchConnectivityManager
    @Environment(HealthKitManager.self) private var healthKitManager
    @Environment(\.modelContext) private var modelContext
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    private var hapticIntensity: Binding<HapticIntensity> {
        Binding(
            get: { HapticIntensity(rawValue: hapticIntensityRaw) ?? .medium },
            set: {
                hapticIntensityRaw = $0.rawValue
                syncHapticIntensityToWatch($0)
            }
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Будильник
                    SettingsSection(title: "БУДИЛЬНИК") {
                        VStack(spacing: 0) {
                            SettingsRow(icon: "clock.fill", iconColor: .orange, title: "Snooze по умолчанию") {
                                Menu {
                                    ForEach([1, 5, 10, 15], id: \.self) { mins in
                                        Button("\(mins) мин") {
                                            defaultSnooze = mins
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("\(defaultSnooze) мин")
                                            .foregroundColor(.white.opacity(0.6))
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.system(size: 10))
                                            .foregroundColor(.white.opacity(0.4))
                                    }
                                }
                            }

                            Divider()
                                .background(Color.white.opacity(0.1))

                            VStack(alignment: .leading, spacing: 12) {
                                // Header
                                HStack {
                                    Image(systemName: "waveform")
                                        .font(.system(size: 16))
                                        .foregroundColor(.orange)
                                        .frame(width: 28)

                                    Text("Интенсивность вибрации")
                                        .font(.system(size: 15))
                                        .foregroundColor(.white)

                                    Spacer()
                                }

                                // 3-level segmented picker
                                Picker("", selection: hapticIntensity) {
                                    ForEach(HapticIntensity.allCases, id: \.self) { level in
                                        Text(level.displayName).tag(level)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(.top, 4)

                                // Test buttons
                                HStack(spacing: 12) {
                                    // iPhone test button
                                    Button {
                                        testPhoneVibration()
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "iphone")
                                                .font(.system(size: 13))
                                            Text("Тест iPhone")
                                                .font(.system(size: 13, weight: .medium))
                                        }
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color.white.opacity(0.15))
                                        .cornerRadius(8)
                                    }

                                    // Watch test button (only if watch is connected)
                                    if watchConnectivity.isReachable {
                                        Button {
                                            testWatchVibration()
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: "applewatch")
                                                    .font(.system(size: 13))
                                                Text("Тест Watch")
                                                    .font(.system(size: 13, weight: .medium))
                                            }
                                            .foregroundColor(.white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 10)
                                            .background(Color.white.opacity(0.15))
                                            .cornerRadius(8)
                                        }
                                    }
                                }
                                .padding(.top, 4)

                                // Info text
                                Text("Тест длится 3 секунды")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            .padding(16)
                        }
                    }

                    // Hard Check
                    SettingsSection(title: "ПРОВЕРКА ПРОБУЖДЕНИЯ") {
                        VStack(spacing: 0) {
                            HardCheckSettingsRow()
                        }
                    }

                    // Опросы
                    SettingsSection(title: "ОПРОСЫ") {
                        VStack(spacing: 0) {
                            NavigationLink {
                                SurveySettingsView()
                            } label: {
                                SettingsRowContent(
                                    icon: "list.clipboard.fill",
                                    iconColor: .purple,
                                    title: "Утренние опросы",
                                    trailing: {
                                        HStack(spacing: 6) {
                                            Text(surveyStatusText)
                                                .font(.system(size: 13))
                                                .foregroundColor(.white.opacity(0.6))
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(.white.opacity(0.3))
                                        }
                                    }
                                )
                            }
                        }
                    }

                    // Интерфейс
                    SettingsSection(title: "ИНТЕРФЕЙС") {
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "book.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.blue)
                                    .frame(width: 28)

                                Text("Вкладка «Дневник»")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Spacer()

                                Toggle("", isOn: $diaryTabEnabled)
                                    .labelsHidden()
                                    .tint(.orange)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                    }

                    // Уведомления
                    SettingsSection(title: "УВЕДОМЛЕНИЯ") {
                        VStack(spacing: 0) {
                            NavigationLink {
                                NotificationsSettingsView()
                            } label: {
                                SettingsRowContent(
                                    icon: "bell.badge.fill",
                                    iconColor: .red,
                                    title: "Разрешения",
                                    trailing: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(notificationStatusColor)
                                                .frame(width: 8, height: 8)
                                            Text(notificationStatusText)
                                                .font(.system(size: 13))
                                                .foregroundColor(.white.opacity(0.6))
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(.white.opacity(0.3))
                                        }
                                    }
                                )
                            }
                        }
                    }

                    // Apple Watch
                    SettingsSection(title: "APPLE WATCH") {
                        VStack(spacing: 0) {
                            NavigationLink {
                                WatchSyncSettingsView()
                            } label: {
                                SettingsRowContent(
                                    icon: "applewatch",
                                    iconColor: .blue,
                                    title: "Синхронизация",
                                    trailing: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(watchConnectivity.isReachable ? Color.green : Color.gray)
                                                .frame(width: 8, height: 8)
                                            Text(watchConnectivity.isReachable ? "Активна" : "Не активна")
                                                .font(.system(size: 13))
                                                .foregroundColor(.white.opacity(0.6))
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(.white.opacity(0.3))
                                        }
                                    }
                                )
                            }

                            if watchConnectivity.isPaired {
                                Divider()
                                    .background(Color.white.opacity(0.1))

                                SettingsRow(icon: "battery.100", iconColor: .green, title: "Заряд Watch") {
                                    Text("\(Int(watchConnectivity.watchBatteryLevel * 100))%")
                                        .font(.system(size: 14))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                            }
                        }
                    }

                    // HealthKit
                    SettingsSection(title: "HEALTHKIT") {
                        VStack(spacing: 0) {
                            NavigationLink {
                                HealthKitSettingsView()
                            } label: {
                                SettingsRowContent(
                                    icon: "heart.text.square.fill",
                                    iconColor: .red,
                                    title: "Доступ к Health",
                                    trailing: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(healthKitStatusColor)
                                                .frame(width: 8, height: 8)
                                            Text(healthKitStatusText)
                                                .font(.system(size: 13))
                                                .foregroundColor(.white.opacity(0.6))
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(.white.opacity(0.3))
                                        }
                                    }
                                )
                            }

                            if healthKitManager.authorizationStatus == .sharingAuthorized {
                                Divider()
                                    .background(Color.white.opacity(0.1))

                                SettingsRow(icon: "bed.double.fill", iconColor: .purple, title: "Анализ сна") {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.green)
                                }

                                Divider()
                                    .background(Color.white.opacity(0.1))

                                SettingsRow(icon: "heart.fill", iconColor: .red, title: "Частота пульса") {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.green)
                                }

                                Divider()
                                    .background(Color.white.opacity(0.1))

                                SettingsRow(icon: "waveform.path", iconColor: .pink, title: "HRV") {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.green)
                                }
                            }
                        }
                    }

                    // Тестирование (Debug)
                    SettingsSection(title: "ТЕСТИРОВАНИЕ") {
                        VStack(spacing: 0) {
                            Button {
                                testAlarmNow()
                            } label: {
                                SettingsRowContent(
                                    icon: "alarm.waves.left.and.right.fill",
                                    iconColor: .orange,
                                    title: "Тест будильника (через 5 сек)",
                                    trailing: {
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 12))
                                            .foregroundColor(.orange)
                                    }
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // О приложении
                    SettingsSection(title: "О ПРИЛОЖЕНИИ") {
                        VStack(spacing: 0) {
                            SettingsRow(icon: "info.circle.fill", iconColor: .gray, title: "Версия") {
                                Text("1.0.0")
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.6))
                            }

                            Divider()
                                .background(Color.white.opacity(0.1))

                            SettingsRow(icon: "hammer.fill", iconColor: .gray, title: "Build") {
                                Text("Iteration 3")
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .background(Color.black)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("Настройки")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .task {
            healthKitManager.checkAuthorizationStatus()
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            notificationStatus = settings.authorizationStatus
        }
    }

    private var healthKitStatusColor: Color {
        if !healthKitManager.isHealthKitAvailable {
            return .gray
        }
        switch healthKitManager.authorizationStatus {
        case .sharingAuthorized:
            return .green
        case .sharingDenied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .gray
        }
    }

    private var healthKitStatusText: String {
        if !healthKitManager.isHealthKitAvailable {
            return "Недоступно"
        }
        switch healthKitManager.authorizationStatus {
        case .sharingAuthorized:
            return "Разрешено"
        case .sharingDenied:
            return "Запрещено"
        case .notDetermined:
            return "Не настроено"
        @unknown default:
            return "Неизвестно"
        }
    }

    private var notificationStatusColor: Color {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return .green
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .gray
        }
    }

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "Разрешено"
        case .denied:
            return "Запрещено"
        case .notDetermined:
            return "Не настроено"
        @unknown default:
            return "Неизвестно"
        }
    }

    private var surveyStatusText: String {
        let immediateEnabled = UserDefaults.standard.bool(forKey: "postSleepImmediate")
        let smartPushEnabled = UserDefaults.standard.object(forKey: "postSleepSmartPush") == nil ? true : UserDefaults.standard.bool(forKey: "postSleepSmartPush")
        let convenientEnabled = UserDefaults.standard.object(forKey: "postSleepConvenient") == nil ? true : UserDefaults.standard.bool(forKey: "postSleepConvenient")

        let enabledCount = [immediateEnabled, smartPushEnabled, convenientEnabled].filter { $0 }.count

        if enabledCount == 0 {
            return "Выкл"
        } else if enabledCount == 3 {
            return "Все режимы"
        } else {
            return "\(enabledCount) режима"
        }
    }

    // MARK: - Haptic Testing

    private func testPhoneVibration() {
        #if os(iOS)
        let intensity = HapticIntensity(rawValue: hapticIntensityRaw) ?? .medium
        HapticManager.shared.testHaptic(intensity: intensity)
        #endif
    }

    private func testWatchVibration() {
        let intensity = HapticIntensity(rawValue: hapticIntensityRaw) ?? .medium
        let message: [String: Any] = [
            "type": "testHaptic",
            "intensity": intensity.rawValue
        ]

        watchConnectivity.sendMessage(message, errorHandler: { error in
            print("❌ Failed to send test haptic to watch: \(error)")
        })
    }

    private func syncHapticIntensityToWatch(_ intensity: HapticIntensity) {
        let message: [String: Any] = [
            "type": "updateHapticIntensity",
            "intensity": intensity.rawValue
        ]

        watchConnectivity.sendMessage(message, errorHandler: { error in
            print("❌ Failed to sync haptic intensity: \(error)")
        })
    }

    private func testAlarmNow() {
        print("🧪 Test alarm triggered from settings")

        // Create a test alarm that fires in 5 seconds
        let testAlarm = Alarm(
            time: Date().addingTimeInterval(5),
            isEnabled: true,
            label: "Тестовый будильник",
            repeatDays: [],
            snoozeInterval: 5
        )

        // Insert into database so NotificationHandler can find it
        modelContext.insert(testAlarm)
        do {
            try modelContext.save()
            print("✅ Test alarm saved to database")
        } catch {
            print("❌ Failed to save test alarm: \(error)")
        }

        Task {
            do {
                try await AlarmScheduler.shared.scheduleAlarm(testAlarm)
                print("✅ Test alarm scheduled for 5 seconds from now")

                // Show confirmation
                let notification = UNMutableNotificationContent()
                notification.title = "Тест запущен"
                notification.body = "Будильник сработает через 5 секунд"
                notification.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "test-confirmation",
                    content: notification,
                    trigger: trigger
                )

                try await UNUserNotificationCenter.current().add(request)
            } catch {
                print("❌ Failed to schedule test alarm: \(error)")
            }
        }
    }
}

// MARK: - Settings Section

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 4)

            content
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white.opacity(0.08))
                )
        }
    }
}

// MARK: - Settings Row

struct SettingsRow<Trailing: View>: View {
    let icon: String
    let iconColor: Color
    let title: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(iconColor)
                .frame(width: 28)

            Text(title)
                .font(.system(size: 15))
                .foregroundColor(.white)

            Spacer()

            trailing
        }
        .padding(16)
    }
}

struct SettingsRowContent<Trailing: View>: View {
    let icon: String
    let iconColor: Color
    let title: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(iconColor)
                .frame(width: 28)

            Text(title)
                .font(.system(size: 15))
                .foregroundColor(.white)

            Spacer()

            trailing()
        }
        .padding(16)
    }
}

// MARK: - Watch Sync Settings

struct WatchSyncSettingsView: View {
    @EnvironmentObject private var watchConnectivity: WatchConnectivityManager
    @StateObject private var failSafe = FailSafeManager.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Статус
                SettingsSection(title: "СТАТУС") {
                    VStack(spacing: 0) {
                        HStack {
                            Image(systemName: "applewatch")
                                .font(.system(size: 20))
                                .foregroundColor(.blue)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Apple Watch")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white)

                                Text(watchConnectivity.isReachable ? "Подключены" : "Не подключены")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.5))
                            }

                            Spacer()

                            Image(systemName: watchConnectivity.isReachable ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(watchConnectivity.isReachable ? .green : .red)
                        }
                        .padding(16)
                    }
                }

                // Fail-Safe
                SettingsSection(title: "FAIL-SAFE") {
                    VStack(spacing: 0) {
                        HStack {
                            Image(systemName: "shield.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.orange)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Статус")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Text(failSafe.isFailSafeActive ? "Активирован" : "Не активен")
                                    .font(.system(size: 13))
                                    .foregroundColor(failSafe.isFailSafeActive ? .orange : .white.opacity(0.5))
                            }

                            Spacer()

                            Circle()
                                .fill(failSafe.isFailSafeActive ? Color.orange : Color.green)
                                .frame(width: 10, height: 10)
                        }
                        .padding(16)

                        Divider()
                            .background(Color.white.opacity(0.1))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Если заряд Watch < 15%, iPhone автоматически возьмет управление будильниками")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        .padding(16)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(Color.black)
        .navigationTitle("Apple Watch")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .preferredColorScheme(.dark)
    }
}

// MARK: - HealthKit Settings

struct HealthKitSettingsView: View {
    @Environment(HealthKitManager.self) private var healthKitManager
    @State private var isRequestingPermission = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Статус
                SettingsSection(title: "СТАТУС") {
                    VStack(spacing: 0) {
                        HStack {
                            Image(systemName: "heart.text.square.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.red)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Apple Health")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white)

                                Text(statusDescription)
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.5))
                            }

                            Spacer()

                            Image(systemName: statusIcon)
                                .foregroundColor(statusColor)
                        }
                        .padding(16)
                    }
                }

                // Разрешения
                SettingsSection(title: "РАЗРЕШЕНИЯ") {
                    VStack(spacing: 0) {
                        PermissionStatusRow(
                            icon: "bed.double.fill",
                            iconColor: .purple,
                            title: "Анализ сна",
                            description: "Чтение и запись данных о сне"
                        )

                        Divider()
                            .background(Color.white.opacity(0.1))

                        PermissionStatusRow(
                            icon: "heart.fill",
                            iconColor: .red,
                            title: "Частота пульса",
                            description: "Чтение данных о пульсе во время сна"
                        )

                        Divider()
                            .background(Color.white.opacity(0.1))

                        PermissionStatusRow(
                            icon: "waveform.path",
                            iconColor: .pink,
                            title: "Вариабельность пульса",
                            description: "Чтение HRV для оценки качества сна"
                        )
                    }
                }

                // Действия
                if healthKitManager.authorizationStatus == .notDetermined {
                    Button(action: requestPermission) {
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
                    .padding(.horizontal, 4)
                } else if healthKitManager.authorizationStatus == .sharingDenied {
                    VStack(spacing: 12) {
                        Text("Доступ был запрещён. Чтобы изменить это, откройте настройки Health.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)

                        Button(action: openHealthSettings) {
                            Text("Открыть настройки")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.orange)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.05))
                    )
                }

                // Информация
                VStack(alignment: .leading, spacing: 8) {
                    Text("Phase использует данные из Apple Health для:")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))

                    BulletPoint(text: "Анализа фаз сна (глубокий, REM, лёгкий)")
                    BulletPoint(text: "Мониторинга пульса во время сна")
                    BulletPoint(text: "Оценки качества сна через HRV")
                    BulletPoint(text: "Умного пробуждения в оптимальную фазу")
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white.opacity(0.05))
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(Color.black)
        .navigationTitle("HealthKit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .preferredColorScheme(.dark)
    }

    private var statusDescription: String {
        if !healthKitManager.isHealthKitAvailable {
            return "Недоступен на этом устройстве"
        }
        switch healthKitManager.authorizationStatus {
        case .sharingAuthorized:
            return "Доступ разрешён"
        case .sharingDenied:
            return "Доступ запрещён"
        case .notDetermined:
            return "Требуется разрешение"
        @unknown default:
            return "Неизвестный статус"
        }
    }

    private var statusIcon: String {
        switch healthKitManager.authorizationStatus {
        case .sharingAuthorized:
            return "checkmark.circle.fill"
        case .sharingDenied:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        @unknown default:
            return "questionmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch healthKitManager.authorizationStatus {
        case .sharingAuthorized:
            return .green
        case .sharingDenied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .gray
        }
    }

    private func requestPermission() {
        isRequestingPermission = true

        Task {
            do {
                try await healthKitManager.requestAuthorization()
            } catch {
                print("HealthKit authorization error: \(error)")
            }
            await MainActor.run {
                isRequestingPermission = false
            }
        }
    }

    private func openHealthSettings() {
        if let url = URL(string: "x-apple-health://") {
            UIApplication.shared.open(url)
        }
    }
}

struct PermissionStatusRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()
        }
        .padding(16)
    }
}

// MARK: - Notifications Settings

struct NotificationsSettingsView: View {
    @State private var authStatus: UNAuthorizationStatus = .notDetermined
    @State private var isTimeSensitiveEnabled = false
    @State private var isRequestingPermission = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Статус уведомлений
                SettingsSection(title: "СТАТУС") {
                    VStack(spacing: 0) {
                        HStack {
                            Image(systemName: "bell.badge.fill")
                                .font(.system(size: 24))
                                .foregroundColor(.red)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Уведомления")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white)

                                Text(statusDescription)
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.5))
                            }

                            Spacer()

                            Image(systemName: statusIcon)
                                .foregroundColor(statusColor)
                        }
                        .padding(16)

                        if authStatus == .authorized || authStatus == .provisional {
                            Divider()
                                .background(Color.white.opacity(0.1))

                            HStack {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.orange)
                                    .frame(width: 28)

                                Text("Срочные уведомления")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Spacer()

                                Image(systemName: isTimeSensitiveEnabled ? "checkmark" : "xmark")
                                    .foregroundColor(isTimeSensitiveEnabled ? .green : .red)
                            }
                            .padding(16)
                        }
                    }
                }

                // Кнопка действия
                if authStatus == .notDetermined {
                    Button(action: requestPermission) {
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
                    .padding(.horizontal, 4)
                } else if authStatus == .denied {
                    VStack(spacing: 12) {
                        Text("Уведомления запрещены. Откройте настройки, чтобы разрешить.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.6))
                            .multilineTextAlignment(.center)

                        Button(action: openSettings) {
                            Text("Открыть настройки")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.orange)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.05))
                    )
                }

                // Режим "Сон"
                SettingsSection(title: "РЕЖИМ «СОН»") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "moon.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.indigo)

                            Text("Фокусирование «Сон»")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white)

                            Spacer()
                        }

                        Text("Чтобы будильник работал в режиме «Сон», добавьте Phase в разрешённые приложения:")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.6))

                        VStack(alignment: .leading, spacing: 8) {
                            InstructionRowSettings(step: 1, text: "Настройки → Фокусирование")
                            InstructionRowSettings(step: 2, text: "Выберите «Сон»")
                            InstructionRowSettings(step: 3, text: "Приложения → Добавить Phase")
                        }

                        Button(action: openFocusSettings) {
                            Text("Открыть настройки")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.orange)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(Color.black)
        .navigationTitle("Уведомления")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .preferredColorScheme(.dark)
        .task {
            await checkNotificationStatus()
        }
    }

    private var statusDescription: String {
        switch authStatus {
        case .authorized, .provisional, .ephemeral:
            return "Доступ разрешён"
        case .denied:
            return "Доступ запрещён"
        case .notDetermined:
            return "Требуется разрешение"
        @unknown default:
            return "Неизвестный статус"
        }
    }

    private var statusIcon: String {
        switch authStatus {
        case .authorized, .provisional, .ephemeral:
            return "checkmark.circle.fill"
        case .denied:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        @unknown default:
            return "questionmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch authStatus {
        case .authorized, .provisional, .ephemeral:
            return .green
        case .denied:
            return .red
        case .notDetermined:
            return .orange
        @unknown default:
            return .gray
        }
    }

    private func checkNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        await MainActor.run {
            authStatus = settings.authorizationStatus
            if #available(iOS 15.0, *) {
                isTimeSensitiveEnabled = settings.timeSensitiveSetting == .enabled
            }
        }
    }

    private func requestPermission() {
        isRequestingPermission = true
        Task {
            _ = try? await AlarmScheduler.shared.requestAuthorization()
            await checkNotificationStatus()
            await MainActor.run {
                isRequestingPermission = false
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func openFocusSettings() {
        // Open main Settings app (no reliable deep link to Focus settings)
        if let url = URL(string: "App-prefs:") {
            UIApplication.shared.open(url)
        }
    }
}

private struct InstructionRowSettings: View {
    let step: Int
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Text("\(step)")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.black)
                .frame(width: 20, height: 20)
                .background(Color.orange)
                .clipShape(Circle())

            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

struct BulletPoint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundColor(.orange)
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.6))
        }
    }
}

// MARK: - Hard Check Settings

struct HardCheckSettingsRow: View {
    @AppStorage("hardCheckEnabled") private var isEnabled = false
    @AppStorage("hardCheckTimeout") private var timeoutMinutes = 5

    var body: some View {
        VStack(spacing: 0) {
            // Enable toggle
            HStack {
                Image(systemName: "figure.walk.motion")
                    .font(.system(size: 16))
                    .foregroundColor(.orange)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Проверка движения")
                        .font(.system(size: 15))
                        .foregroundColor(.white)

                    Text("Перезапустит будильник если не встанешь")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer()

                Toggle("", isOn: $isEnabled)
                    .labelsHidden()
                    .tint(.orange)
            }
            .padding(16)

            if isEnabled {
                Divider()
                    .background(Color.white.opacity(0.1))

                // Timeout picker
                HStack {
                    Image(systemName: "timer")
                        .font(.system(size: 16))
                        .foregroundColor(.orange)
                        .frame(width: 28)

                    Text("Время на проверку")
                        .font(.system(size: 15))
                        .foregroundColor(.white)

                    Spacer()

                    Menu {
                        ForEach([1, 2, 3, 5, 10, 15], id: \.self) { mins in
                            Button("\(mins) мин") {
                                timeoutMinutes = mins
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(timeoutMinutes) мин")
                                .foregroundColor(.white.opacity(0.6))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.4))
                        }
                    }
                }
                .padding(16)

                Divider()
                    .background(Color.white.opacity(0.1))

                // Info
                VStack(alignment: .leading, spacing: 8) {
                    Text("Как это работает:")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))

                    VStack(alignment: .leading, spacing: 6) {
                        HardCheckInfoRow(icon: "1.circle.fill", text: "Выключи будильник")
                        HardCheckInfoRow(icon: "2.circle.fill", text: "Встань и пройдись")
                        HardCheckInfoRow(icon: "3.circle.fill", text: "Если не двигаешься — будильник повторится")
                    }
                }
                .padding(16)
            }
        }
    }
}

struct HardCheckInfoRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(.orange)
                .frame(width: 16)

            Text(text)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.5))
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(WatchConnectivityManager.shared)
        .environment(HealthKitManager())
}
