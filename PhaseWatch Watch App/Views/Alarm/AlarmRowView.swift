import SwiftUI
import SwiftData
import PhaseShared

struct AlarmRowView: View {
    @Bindable var alarm: Alarm
    @Environment(\.modelContext) private var modelContext
    @Query private var settings: [UserSettings]

    private var use24HourFormat: Bool {
        settings.first?.use24HourFormat ?? true
    }

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = use24HourFormat ? "HH:mm" : "h:mm a"
        return formatter.string(from: alarm.time)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(timeString)
                    .font(.title2)
                    .fontWeight(.semibold)

                if !alarm.label.isEmpty {
                    Text(alarm.label)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if !alarm.repeatDays.isEmpty {
                    Text(repeatDaysText)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Toggle("", isOn: $alarm.isEnabled)
                .labelsHidden()
                .onChange(of: alarm.isEnabled) { oldValue, newValue in
                    handleToggle()
                }
        }
        .padding(.vertical, 4)
    }

    private var repeatDaysText: String {
        let weekdaySymbols = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]

        if alarm.repeatDays.count == 7 {
            return "Каждый день"
        } else if alarm.repeatDays.count == 5 && !alarm.repeatDays.contains(0) && !alarm.repeatDays.contains(6) {
            return "Будни"
        } else if alarm.repeatDays.count == 2 && alarm.repeatDays.contains(0) && alarm.repeatDays.contains(6) {
            return "Выходные"
        } else {
            return alarm.repeatDays.sorted().map { weekdaySymbols[$0] }.joined(separator: ", ")
        }
    }

    private func handleToggle() {
        alarm.updatedAt = Date()
        try? modelContext.save()

        Task {
            if alarm.isEnabled {
                try? await AlarmScheduler.shared.scheduleAlarm(alarm)
            } else {
                await AlarmScheduler.shared.cancelAlarm(alarm)
            }
        }

        // Sync to iPhone
        WatchConnectivityManager.shared.syncAlarm(alarm, action: .updated)
    }
}
