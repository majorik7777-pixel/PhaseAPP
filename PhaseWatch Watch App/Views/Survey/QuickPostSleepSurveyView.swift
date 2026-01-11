import SwiftUI
import SwiftData
import PhaseShared

/// Quick 1-tap post-sleep survey shown immediately after alarm
/// User taps emoji to rate sleep quality (1-5)
struct QuickPostSleepSurveyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var selectedRating: Int?
    @State private var hasSubmitted = false

    var body: some View {
        VStack(spacing: 16) {
            // Header
            Text("Как спали?")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)

            // Emoji rating buttons (1 tap to submit)
            HStack(spacing: 12) {
                ForEach(1...5, id: \.self) { rating in
                    Button {
                        selectRating(rating)
                    } label: {
                        Text(SleepQualityRating.emoji(for: rating))
                            .font(.system(size: 36))
                            .frame(width: 48, height: 48)
                            .background(
                                Circle()
                                    .fill(selectedRating == rating ? Color.orange.opacity(0.3) : Color.clear)
                            )
                            .scaleEffect(selectedRating == rating ? 1.2 : 1.0)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 8)

            // Skip button
            Button {
                skipSurvey()
            } label: {
                Text("Пропустить")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.5))
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(Color.black)
        .onChange(of: hasSubmitted) { _, submitted in
            if submitted {
                dismiss()
            }
        }
    }

    private func selectRating(_ rating: Int) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            selectedRating = rating
        }

        // Haptic feedback
        WKInterfaceDevice.current().play(.click)

        // Save after short delay for animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            saveSurvey(rating: rating)
        }
    }

    private func saveSurvey(rating: Int) {
        SurveyManager.shared.saveQuickSurvey(quality: rating, modelContext: modelContext)
        hasSubmitted = true
    }

    private func skipSurvey() {
        SurveyManager.shared.dismissSurvey()
        dismiss()
    }
}

#Preview {
    QuickPostSleepSurveyView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
