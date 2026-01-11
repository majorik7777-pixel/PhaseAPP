//
//  PhaseApp.swift
//  Phase
//
//  Created by Максим Емельянов on 18.12.2025.
//

import SwiftUI
import SwiftData
import PhaseShared

@main
struct PhaseApp: App {
    @StateObject private var watchConnectivity = WatchConnectivityManager.shared
    @StateObject private var notificationHandler = NotificationHandler.shared
    @State private var healthKitManager = HealthKitManager()
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @Environment(\.scenePhase) private var scenePhase

    // Shared ModelContainer
    let sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Alarm.self,
            UserSettings.self,
            SleepSession.self,
            SleepSurvey.self,
        ])

        // Локальное хранение (CloudKit временно отключен до стабилизации схемы)
        // TODO: Включить CloudKit после добавления VersionedSchema
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )

        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            print("✅ ModelContainer created successfully (local)")
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentWrapper(
                hasCompletedOnboarding: $hasCompletedOnboarding,
                healthKitManager: healthKitManager
            )
            .environmentObject(watchConnectivity)
            .environmentObject(notificationHandler)
            .environment(healthKitManager)
        }
        .modelContainer(sharedModelContainer)
        .onChange(of: scenePhase) { oldPhase, newPhase in
            handleScenePhaseChange(from: oldPhase, to: newPhase)
        }
    }

    init() {
        // Configure notification categories
        AlarmScheduler.shared.configureNotificationCategories()

        // Configure notification handler
        NotificationHandler.shared.configure()

        // ВАЖНО: Установить modelContext как можно раньше для обработки уведомлений
        // Используем DispatchQueue.main.async потому что sharedModelContainer
        // инициализируется lazy и self ещё не полностью доступен в init
        DispatchQueue.main.async { [self] in
            let context = sharedModelContainer.mainContext
            NotificationHandler.shared.setModelContext(context)
            print("✅ Early modelContext set for NotificationHandler")
        }

        // Copy alarm sound to Library/Sounds for notifications
        #if os(iOS)
        copyAlarmSoundToLibrary()
        #endif

        // NOTE: Notification authorization is now requested in onboarding
        // to provide better user experience with explanation

        // Enable battery monitoring on iPhone
        #if os(iOS)
        UIDevice.current.isBatteryMonitoringEnabled = true
        #endif
    }

    /// Copies alarm.caf to Library/Sounds directory for notification sounds
    private func copyAlarmSoundToLibrary() {
        guard let sourceURL = Bundle.main.url(forResource: "alarm", withExtension: "caf") else {
            print("❌ alarm.caf not found in bundle")
            return
        }

        let fileManager = FileManager.default
        guard let libraryURL = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first else {
            print("❌ Cannot find Library directory")
            return
        }

        let soundsURL = libraryURL.appendingPathComponent("Sounds")
        let destinationURL = soundsURL.appendingPathComponent("alarm.caf")

        // Create Sounds directory if needed
        if !fileManager.fileExists(atPath: soundsURL.path) {
            do {
                try fileManager.createDirectory(at: soundsURL, withIntermediateDirectories: true)
                print("📁 Created Library/Sounds directory")
            } catch {
                print("❌ Cannot create Sounds directory: \(error)")
                return
            }
        }

        // Copy file if not exists or update if bundle version is newer
        if !fileManager.fileExists(atPath: destinationURL.path) {
            do {
                try fileManager.copyItem(at: sourceURL, to: destinationURL)
                print("✅ Copied alarm.caf to Library/Sounds")
            } catch {
                print("❌ Cannot copy alarm.caf: \(error)")
            }
        } else {
            print("✅ alarm.caf already exists in Library/Sounds")
        }
    }

    // MARK: - Scene Phase Handling

    private func handleScenePhaseChange(from oldPhase: ScenePhase, to newPhase: ScenePhase) {
        print("📱 Scene phase changed: \(oldPhase) -> \(newPhase)")

        switch newPhase {
        case .active:
            // App became active - check for delivered alarm notifications
            print("🔔 App became active - checking for delivered alarms")

            // Set modelContext for notification handler if needed
            let context = sharedModelContainer.mainContext
            notificationHandler.setModelContext(context)

            // Check for delivered alarms and show alarm screen if needed
            Task {
                await notificationHandler.checkForDeliveredAlarms()
            }

        case .inactive:
            print("📱 App became inactive")

        case .background:
            print("📱 App went to background")

        @unknown default:
            break
        }
    }
}

// MARK: - Content Wrapper

/// Wrapper view that handles onboarding vs main app display
struct ContentWrapper: View {
    @Binding var hasCompletedOnboarding: Bool
    let healthKitManager: HealthKitManager
    @State private var isAppReady = false
    @State private var showLoadingAfterOnboarding = false

    var body: some View {
        if !hasCompletedOnboarding {
            HealthKitOnboardingView(hasCompletedOnboarding: $hasCompletedOnboarding)
                .onChange(of: hasCompletedOnboarding) { _, newValue in
                    if newValue {
                        // Показываем loading после завершения онбординга
                        showLoadingAfterOnboarding = true
                    }
                }
        } else if showLoadingAfterOnboarding && !isAppReady {
            // Loading screen после онбординга
            LoadingView()
                .onAppear {
                    // Задержка для инициализации приложения
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        withAnimation(.easeOut(duration: 0.3)) {
                            isAppReady = true
                        }
                    }
                }
        } else {
            MainTabView()
                .onAppear {
                    // Если уже прошли онбординг ранее — сразу показываем
                    if !showLoadingAfterOnboarding {
                        isAppReady = true
                    }
                }
        }
    }
}

// MARK: - Loading View

struct LoadingView: View {
    @State private var rotation: Double = 0
    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 32) {
                // Animated logo
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.15))
                        .frame(width: 120, height: 120)
                        .scaleEffect(pulseScale)

                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 56))
                        .foregroundColor(.orange)
                        .rotationEffect(.degrees(rotation))
                }

                VStack(spacing: 12) {
                    Text("Phase")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)

                    Text("Загрузка...")
                        .font(.system(size: 17))
                        .foregroundColor(.white.opacity(0.6))
                }

                // Progress indicator
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .orange))
                    .scaleEffect(1.2)
            }
        }
        .onAppear {
            // Pulse animation
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulseScale = 1.1
            }

            // Subtle rotation
            withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}
