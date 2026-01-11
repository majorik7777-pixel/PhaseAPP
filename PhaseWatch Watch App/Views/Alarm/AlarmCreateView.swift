import SwiftUI
import SwiftData
import PhaseShared

/// Main entry point for creating alarm - Step-by-step flow (Apple style)
struct AlarmCreateView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTime = Date()
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            AlarmTimePickerView(
                selectedTime: $selectedTime,
                onNext: {
                    showSettings = true
                }
            )
            .navigationDestination(isPresented: $showSettings) {
                AlarmSettingsView(
                    selectedTime: selectedTime,
                    onDismissAll: {
                        dismiss() // Закрывает весь sheet
                    }
                )
            }
        }
    }
}

#Preview {
    AlarmCreateView()
        .modelContainer(for: [Alarm.self, UserSettings.self], inMemory: true)
}
