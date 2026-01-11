import SwiftUI
import SwiftData
import PhaseShared

/// Quick 1-tap post-sleep survey (iPhone)
/// User taps emoji to rate sleep quality (1-5)
/// Shown immediately after alarm or via notification
struct QuickPostSleepSurveyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var selectedRating: Int?
    @State private var hasSubmitted = false
    @State private var showFullSurvey = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Header
            VStack(spacing: 12) {
                Image(systemName: "sun.horizon.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.orange)
                    .symbolEffect(.pulse, options: .repeating.speed(0.5), value: true)

                Text("Доброе утро!")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Как вы спали?")
                    .font(.system(size: 17))
                    .foregroundColor(.white.opacity(0.7))
            }

            // Emoji rating buttons
            HStack(spacing: 16) {
                ForEach(1...5, id: \.self) { rating in
                    QuickRatingButton(
                        rating: rating,
                        isSelected: selectedRating == rating
                    ) {
                        selectRating(rating)
                    }
                }
            }
            .padding(.horizontal, 20)

            // Selected rating label
            if let rating = selectedRating {
                Text(SleepQualityRating.description(for: rating))
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.orange)
                    .transition(.opacity.combined(with: .scale))
            }

            Spacer()

            // Actions
            VStack(spacing: 16) {
                // Full survey button
                Button {
                    showFullSurvey = true
                } label: {
                    HStack {
                        Image(systemName: "list.bullet.clipboard")
                        Text("Подробный опрос")
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.orange)
                }
                .buttonStyle(.plain)

                // Skip button
                Button {
                    skipSurvey()
                } label: {
                    Text("Пропустить")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.4))
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 40)
        }
        .background(Color.black)
        .sheet(isPresented: $showFullSurvey) {
            PostSleepSurveyView()
        }
        .onChange(of: hasSubmitted) { _, submitted in
            if submitted {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    dismiss()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func selectRating(_ rating: Int) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            selectedRating = rating
        }

        // Save after short delay for animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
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

struct QuickRatingButton: View {
    let rating: Int
    let isSelected: Bool
    let action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 6) {
                Text(SleepQualityRating.emoji(for: rating))
                    .font(.system(size: 42))
                    .scaleEffect(isSelected ? 1.2 : 1.0)
            }
            .frame(width: 56, height: 64)
            .background(
                Circle()
                    .fill(isSelected ? Color.orange.opacity(0.2) : Color.white.opacity(0.05))
                    .scaleEffect(isSelected ? 1.3 : 1.0)
            )
            .scaleEffect(isPressed ? 0.9 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isSelected)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(.easeInOut(duration: 0.1)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSelected)
    }
}

#Preview {
    QuickPostSleepSurveyView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
