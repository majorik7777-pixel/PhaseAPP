import SwiftUI
import SwiftData
import PhaseShared

/// Step 2: Alarm settings (days, label, snooze)
struct AlarmSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var watchConnectivity: WatchConnectivityManager

    let selectedTime: Date
    let onDismissAll: () -> Void

    @State private var label = ""
    @State private var selectedDays: Set<Int> = []
    @State private var snoozeInterval = 5
    @State private var smartWakeEnabled = false
    @State private var smartWakeWindow = 30
    @State private var showDebugAlert = false
    @State private var debugMessage = ""

    // Week starts from Monday: 0=Пн, 1=Вт, 2=Ср, 3=Чт, 4=Пт, 5=Сб, 6=Вс
    private let weekdays = [
        (0, "Пн"), (1, "Вт"), (2, "Ср"), (3, "Чт"),
        (4, "Пт"), (5, "Сб"), (6, "Вс")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Selected Time Display
                VStack(spacing: 4) {
                    Text(selectedTime, style: .time)
                        .font(.system(size: 48, weight: .bold))
                        .monospacedDigit()

                    Text("Повторять")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top)

                // Repeat Days - Compact Grid with Presets
                VStack(spacing: 12) {
                    // Quick presets
                    HStack(spacing: 6) {
                        PresetButton(
                            title: "Каждый день",
                            isActive: selectedDays.count == 7,
                            action: { selectEveryDay() }
                        )
                        PresetButton(
                            title: "Будни",
                            isActive: selectedDays == [0, 1, 2, 3, 4],
                            action: { selectWeekdays() }
                        )
                        PresetButton(
                            title: "Выходные",
                            isActive: selectedDays == [5, 6],
                            action: { selectWeekends() }
                        )
                    }

                    // Individual days
                    HStack(spacing: 8) {
                        ForEach(weekdays.prefix(4), id: \.0) { day, name in
                            DayButton(
                                name: name,
                                isSelected: selectedDays.contains(day),
                                action: { toggleDay(day) }
                            )
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach(weekdays.suffix(3), id: \.0) { day, name in
                            DayButton(
                                name: name,
                                isSelected: selectedDays.contains(day),
                                action: { toggleDay(day) }
                            )
                        }
                    }

                    if selectedDays.isEmpty {
                        Text("Один раз")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal)

                Divider()
                    .padding(.horizontal)

                // Label Section
                VStack(spacing: 8) {
                    Text("Название")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    TextField("Будильник", text: $label)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)

                Divider()
                    .padding(.horizontal)

                // Smart Wake Section
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "sunrise.fill")
                            .foregroundColor(.orange)
                        Text("Умное пробуждение")
                            .font(.caption)
                        Spacer()
                        Toggle("", isOn: $smartWakeEnabled)
                            .labelsHidden()
                    }

                    if smartWakeEnabled {
                        VStack(spacing: 8) {
                            Text("Окно пробуждения")
                                .font(.caption2)
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                ForEach([15, 30, 45, 60], id: \.self) { minutes in
                                    Button {
                                        smartWakeWindow = minutes
                                    } label: {
                                        Text("\(minutes)")
                                            .font(.system(size: 13, weight: smartWakeWindow == minutes ? .bold : .regular))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                            .background(
                                                smartWakeWindow == minutes ?
                                                    Color.orange.opacity(0.3) :
                                                    Color(.darkGray).opacity(0.2)
                                            )
                                            .cornerRadius(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("Разбудит за \(smartWakeWindow) мин до времени в лёгкой фазе")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(.horizontal)

                Divider()
                    .padding(.horizontal)

                // Snooze Section - Improved
                VStack(spacing: 12) {
                    Text("Отложить")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack(spacing: 12) {
                        ForEach([1, 5, 10, 15], id: \.self) { minutes in
                            Button {
                                snoozeInterval = minutes
                            } label: {
                                Text("\(minutes)")
                                    .font(.body.weight(snoozeInterval == minutes ? .bold : .regular))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        snoozeInterval == minutes ?
                                            Color.green.opacity(0.3) :
                                            Color(.darkGray).opacity(0.2)
                                    )
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("\(snoozeInterval) мин")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)

                // Create Button
                Button {
                    createAlarm()
                } label: {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Создать будильник")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .padding()
            }
        }
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(false)
        .alert("Debug", isPresented: $showDebugAlert) {
            Button("OK") { }
        } message: {
            Text(debugMessage)
        }
    }

    private func toggleDay(_ day: Int) {
        if selectedDays.contains(day) {
            selectedDays.remove(day)
        } else {
            selectedDays.insert(day)
        }
    }

    private func selectEveryDay() {
        selectedDays = [0, 1, 2, 3, 4, 5, 6]
    }

    private func selectWeekdays() {
        selectedDays = [0, 1, 2, 3, 4] // Mon-Fri
    }

    private func selectWeekends() {
        selectedDays = [5, 6] // Sat-Sun
    }

    private func createAlarm() {
        print("🆕 Creating new alarm...")
        print("   Time: \(selectedTime)")
        print("   Label: \(label.isEmpty ? "Будильник" : label)")
        print("   Repeat days: \(Array(selectedDays))")
        print("   Snooze: \(snoozeInterval) min")

        let alarm = Alarm(
            time: selectedTime,
            isEnabled: true,
            label: label.isEmpty ? "Будильник" : label,
            repeatDays: Array(selectedDays),
            snoozeInterval: snoozeInterval,
            smartWakeEnabled: smartWakeEnabled,
            smartWakeWindow: smartWakeWindow
        )

        print("📝 Inserting alarm into modelContext...")
        modelContext.insert(alarm)

        var saveResult = ""
        do {
            try modelContext.save()
            print("✅ Alarm saved to SwiftData successfully!")
            print("   Alarm ID: \(alarm.id)")

            // Verify alarm was actually saved by fetching it back
            let savedAlarmId = alarm.id
            let verifyDescriptor = FetchDescriptor<Alarm>(
                predicate: #Predicate { $0.id == savedAlarmId }
            )
            let fetchedAlarms = try modelContext.fetch(verifyDescriptor)
            print("   Verification: Found \(fetchedAlarms.count) alarms with this ID")

            // Fetch ALL alarms to see what's in database
            let allAlarmsDescriptor = FetchDescriptor<Alarm>()
            let allFetchedAlarms = try modelContext.fetch(allAlarmsDescriptor)
            print("   Database contains \(allFetchedAlarms.count) total alarms")

            saveResult = "✅ Saved!\nDB: \(allFetchedAlarms.count)"
        } catch {
            print("❌ Failed to save alarm: \(error)")
            saveResult = "❌ Error: \(error.localizedDescription)"
        }

        // Show debug alert
        debugMessage = saveResult
        showDebugAlert = true

        // Schedule notification
        Task {
            do {
                try await AlarmScheduler.shared.scheduleAlarm(alarm)
                print("✅ Successfully scheduled alarm notification: \(alarm.label)")
            } catch {
                print("❌ Error scheduling alarm: \(error)")
            }
        }

        // Sync to iPhone
        print("📤 Syncing alarm to iPhone...")
        watchConnectivity.syncAlarm(alarm, action: .created)

        print("🔚 Dismissing create alarm view")
        // Dismiss entire flow (after user sees debug alert)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            onDismissAll()
        }
    }
}

/// Compact day button component
struct DayButton: View {
    let name: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(name)
                .font(.system(size: 14, weight: isSelected ? .bold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    isSelected ?
                        Color.green.opacity(0.8) :
                        Color(.darkGray).opacity(0.2)
                )
                .foregroundColor(isSelected ? .white : .primary)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

/// Preset button for quick day selection
struct PresetButton: View {
    let title: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    isActive ?
                        Color.green.opacity(0.3) :
                        Color(.darkGray).opacity(0.15)
                )
                .foregroundColor(isActive ? .green : .secondary)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        AlarmSettingsView(selectedTime: Date(), onDismissAll: {})
            .modelContainer(for: [Alarm.self], inMemory: true)
            .environmentObject(WatchConnectivityManager.shared)
    }
}
