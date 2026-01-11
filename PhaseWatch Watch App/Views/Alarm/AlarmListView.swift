import SwiftUI
import SwiftData
import PhaseShared

struct AlarmListView: View {
    @Query(sort: \Alarm.time) private var alarms: [Alarm]
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var notificationHandler: NotificationHandler
    @EnvironmentObject private var watchConnectivity: WatchConnectivityManager
    @State private var showingCreateAlarm = false
    @State private var showingPreSleepSurvey = false
    @State private var showingSleepMode = false
    @State private var sleepTracker = SleepTrackingManager.shared

    /// Get the next enabled alarm
    private var nextAlarm: Alarm? {
        alarms.first { $0.isEnabled }
    }

    var body: some View {
        let _ = print("🔄 AlarmListView body recomputed, alarms count: \(alarms.count)")
        NavigationStack {
            List {
                // Sleep tracking button
                Section {
                    SleepTrackingButton(
                        isTracking: sleepTracker.isTracking,
                        onStart: { startSleepTracking() },
                        onStop: { stopSleepTracking() }
                    )
                }

                // Alarms section
                if alarms.isEmpty {
                    Section {
                        VStack(spacing: 12) {
                            Image(systemName: "alarm")
                                .font(.system(size: 32))
                                .foregroundStyle(.gray)

                            Text("Нет будильников")
                                .font(.headline)
                                .foregroundStyle(.white)

                            Text("Нажмите + чтобы создать")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .listRowBackground(Color.clear)
                    }
                } else {
                    Section {
                        ForEach(alarms) { alarm in
                            NavigationLink {
                                AlarmDetailView(alarm: alarm)
                            } label: {
                                AlarmRowView(alarm: alarm)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteAlarm(alarm)
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        Text("Будильники")
                    }
                }
            }
            .navigationTitle("Phase")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingCreateAlarm = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingCreateAlarm) {
                AlarmCreateView()
            }
            .fullScreenCover(isPresented: $notificationHandler.showAlarmRinging) {
                if let alarm = notificationHandler.currentAlarm {
                    AlarmRingingView(alarm: alarm)
                }
            }
            .sheet(isPresented: $showingPreSleepSurvey) {
                PreSleepSurveyView()
            }
            .fullScreenCover(isPresented: $showingSleepMode) {
                SleepModeView(alarm: nextAlarm) {
                    // Exit sleep mode
                    showingSleepMode = false
                    stopSleepTracking()
                }
            }
            .task {
                print("📋 AlarmListView.task started")
                print("   Current alarms count: \(alarms.count)")
                for (index, alarm) in alarms.enumerated() {
                    print("   [\(index)] \(alarm.label) at \(alarm.time.formatted(date: .omitted, time: .shortened))")
                }

                // Set model context for notification handler
                notificationHandler.setModelContext(modelContext)
                print("✅ Set modelContext for notificationHandler")

                // Set model context for watch connectivity
                watchConnectivity.setModelContext(modelContext)
                print("✅ Set modelContext for watchConnectivity")

                // Request notification permissions on first launch
                let status = await AlarmScheduler.shared.checkAuthorizationStatus()
                print("📬 Notification authorization status: \(status.rawValue)")
                if status == .notDetermined {
                    do {
                        let granted = try await AlarmScheduler.shared.requestAuthorization()
                        print(granted ? "✅ Notification permission granted" : "❌ Notification permission denied")
                    } catch {
                        print("❌ Error requesting notification permission: \(error)")
                    }
                }

                // Sync all alarms to iPhone
                print("📤 Syncing \(alarms.count) alarms to iPhone...")
                watchConnectivity.syncAllAlarms(alarms)
            }
        }
    }

    private func deleteAlarm(_ alarm: Alarm) {
        // Cancel notification
        Task {
            await AlarmScheduler.shared.cancelAlarm(alarm)
        }

        // Sync deletion to iPhone
        watchConnectivity.syncAlarm(alarm, action: .deleted)

        // Delete from SwiftData
        modelContext.delete(alarm)
        try? modelContext.save()
    }

    private func startSleepTracking() {
        Task {
            do {
                _ = try await sleepTracker.requestAuthorization()
                try await sleepTracker.startSleepTracking()

                // Show Sleep Mode screen
                await MainActor.run {
                    showingSleepMode = true
                }

                print("✅ Sleep tracking started, showing Sleep Mode screen")
            } catch {
                print("❌ Failed to start sleep tracking: \(error)")
            }
        }
    }

    private func stopSleepTracking() {
        Task {
            do {
                if let session = try await sleepTracker.stopSleepTracking() {
                    // Save session to SwiftData
                    modelContext.insert(session)
                    try? modelContext.save()
                    print("✅ Sleep session saved: \(session.totalDuration / 3600)h")
                }
            } catch {
                print("❌ Failed to stop sleep tracking: \(error)")
            }
        }
    }
}

// MARK: - Sleep Tracking Button

struct SleepTrackingButton: View {
    let isTracking: Bool
    let onStart: () -> Void
    let onStop: () -> Void

    var body: some View {
        Button {
            if isTracking {
                onStop()
            } else {
                onStart()
            }
        } label: {
            HStack {
                Image(systemName: isTracking ? "moon.zzz.fill" : "moon.fill")
                    .font(.title2)
                    .foregroundStyle(isTracking ? .cyan : .orange)
                    .symbolEffect(.pulse, isActive: isTracking)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isTracking ? "Отслеживание сна" : "Начать сон")
                        .font(.headline)
                        .foregroundStyle(.white)

                    Text(isTracking ? "Нажмите чтобы завершить" : "Запустить тренировку сна")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isTracking {
                    Circle()
                        .fill(.cyan)
                        .frame(width: 10, height: 10)
                }
            }
            .padding(.vertical, 8)
        }
        .listRowBackground(
            RoundedRectangle(cornerRadius: 12)
                .fill(isTracking ? Color.cyan.opacity(0.15) : Color.orange.opacity(0.15))
        )
    }
}

#Preview {
    AlarmListView()
        .modelContainer(for: [Alarm.self, UserSettings.self, SleepSession.self], inMemory: true)
        .environmentObject(NotificationHandler.shared)
        .environmentObject(WatchConnectivityManager.shared)
}
