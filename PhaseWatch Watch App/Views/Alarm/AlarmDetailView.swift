import SwiftUI
import SwiftData
import PhaseShared

struct AlarmDetailView: View {
    @Bindable var alarm: Alarm
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [UserSettings]

    @State private var selectedDays: Set<Int>

    // Week starts from Monday: 0=Пн, 1=Вт, 2=Ср, 3=Чт, 4=Пт, 5=Сб, 6=Вс
    private let weekdays = [
        (0, "Пн"), (1, "Вт"), (2, "Ср"), (3, "Чт"),
        (4, "Пт"), (5, "Сб"), (6, "Вс")
    ]

    private var use24HourFormat: Bool {
        settings.first?.use24HourFormat ?? true
    }

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = use24HourFormat ? "HH:mm" : "h:mm a"
        return formatter.string(from: alarm.time)
    }

    init(alarm: Alarm) {
        self.alarm = alarm
        _selectedDays = State(initialValue: Set(alarm.repeatDays))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Time Display
                Text(timeString)
                    .font(.system(size: 48, weight: .bold))
                    .monospacedDigit()
                    .padding(.top)

                // Time Picker Section
                VStack(spacing: 8) {
                    Text("Время")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    DatePicker("", selection: $alarm.time, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                }
                .padding()
                .background(Color(.darkGray).opacity(0.2))
                .cornerRadius(12)

                Divider()
                    .padding(.horizontal)

                // Repeat Days - Compact Grid with Presets
                VStack(spacing: 12) {
                    Text("Повторять")
                        .font(.caption)
                        .foregroundColor(.secondary)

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
                    } else if selectedDays.count == 7 {
                        Text("Каждый день")
                            .font(.caption2)
                            .foregroundColor(.green)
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

                    TextField("Будильник", text: $alarm.label)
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
                        Toggle("", isOn: $alarm.smartWakeEnabled)
                            .labelsHidden()
                    }

                    if alarm.smartWakeEnabled {
                        VStack(spacing: 8) {
                            Text("Окно пробуждения")
                                .font(.caption2)
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                ForEach([15, 30, 45, 60], id: \.self) { minutes in
                                    Button {
                                        alarm.smartWakeWindow = minutes
                                    } label: {
                                        Text("\(minutes)")
                                            .font(.system(size: 13, weight: alarm.smartWakeWindow == minutes ? .bold : .regular))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                            .background(
                                                alarm.smartWakeWindow == minutes ?
                                                    Color.orange.opacity(0.3) :
                                                    Color(.darkGray).opacity(0.2)
                                            )
                                            .cornerRadius(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("Разбудит за \(alarm.smartWakeWindow) мин до времени в лёгкой фазе")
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
                                alarm.snoozeInterval = minutes
                            } label: {
                                Text("\(minutes)")
                                    .font(.body.weight(alarm.snoozeInterval == minutes ? .bold : .regular))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        alarm.snoozeInterval == minutes ?
                                            Color.green.opacity(0.3) :
                                            Color(.darkGray).opacity(0.2)
                                    )
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("\(alarm.snoozeInterval) мин")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)

                // Action Buttons
                VStack(spacing: 12) {
                    Button {
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Готово")
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)

                    Button(role: .destructive) {
                        deleteAlarm()
                    } label: {
                        HStack {
                            Image(systemName: "trash.fill")
                            Text("Удалить")
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.red.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }
                .padding()
            }
        }
        .navigationTitle("Редактировать")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: alarm.time) { oldValue, newValue in
            updateAlarm()
        }
        .onChange(of: selectedDays) { oldValue, newValue in
            alarm.repeatDays = Array(newValue)
            updateAlarm()
        }
        .onChange(of: alarm.snoozeInterval) { oldValue, newValue in
            updateAlarm()
        }
        .onChange(of: alarm.label) { oldValue, newValue in
            updateAlarm()
        }
        .onChange(of: alarm.smartWakeEnabled) { oldValue, newValue in
            updateAlarm()
        }
        .onChange(of: alarm.smartWakeWindow) { oldValue, newValue in
            updateAlarm()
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

    private func updateAlarm() {
        alarm.updatedAt = Date()
        try? modelContext.save()

        Task {
            if alarm.isEnabled {
                try? await AlarmScheduler.shared.scheduleAlarm(alarm)
            }
        }

        // Sync to iPhone
        WatchConnectivityManager.shared.syncAlarm(alarm, action: .updated)
    }

    private func deleteAlarm() {
        // Sync deletion to iPhone first (before deleting locally)
        WatchConnectivityManager.shared.syncAlarm(alarm, action: .deleted)

        Task {
            await AlarmScheduler.shared.cancelAlarm(alarm)
        }

        modelContext.delete(alarm)
        try? modelContext.save()

        dismiss()
    }
}
