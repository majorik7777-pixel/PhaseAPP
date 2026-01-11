//
//  PhaseWatchApp.swift
//  PhaseWatch Watch App
//
//  Created by Максим Емельянов on 18.12.2025.
//

import SwiftUI
import SwiftData
import PhaseShared

@main
struct PhaseWatch_Watch_AppApp: App {
    @StateObject private var notificationHandler = NotificationHandler.shared
    @StateObject private var watchConnectivity = WatchConnectivityManager.shared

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
            print("✅ [Watch] ModelContainer created successfully (local)")
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            AlarmListView()
                .environmentObject(notificationHandler)
                .environmentObject(watchConnectivity)
        }
        .modelContainer(sharedModelContainer)
    }

    init() {
        // Configure notification categories
        AlarmScheduler.shared.configureNotificationCategories()

        // Configure notification handler
        NotificationHandler.shared.configure()
    }
}
