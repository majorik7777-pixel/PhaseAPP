import SwiftUI
import SwiftData
import PhaseShared

/// Post-sleep survey shown in the morning after waking (iPhone)
/// Collects: sleep quality, restedness, dreams, habits from yesterday
struct PostSleepSurveyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var currentStep = 0
    @State private var sleepQuality: Int = 3
    @State private var feelingRested: Bool?
    @State private var hadDreams: Bool?
    @State private var selectedHabits: Set<String> = []
    @State private var notes: String = ""
    @State private var isSubmitting = false

    private let totalSteps = 3

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Progress bar
                ProgressBar(currentStep: currentStep, totalSteps: totalSteps)
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                // Content
                TabView(selection: $currentStep) {
                    // Step 1: Sleep quality
                    SleepQualityStep(sleepQuality: $sleepQuality)
                        .tag(0)

                    // Step 2: How do you feel
                    FeelingStep(
                        feelingRested: $feelingRested,
                        hadDreams: $hadDreams
                    )
                    .tag(1)

                    // Step 3: Yesterday's habits
                    YesterdayHabitsStep(
                        selectedHabits: $selectedHabits,
                        notes: $notes
                    )
                    .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.3), value: currentStep)

                // Navigation buttons
                HStack(spacing: 16) {
                    if currentStep > 0 {
                        Button {
                            withAnimation {
                                currentStep -= 1
                            }
                        } label: {
                            Text("Назад")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.white.opacity(0.7))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.white.opacity(0.1))
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        if currentStep < totalSteps - 1 {
                            withAnimation {
                                currentStep += 1
                            }
                        } else {
                            submitSurvey()
                        }
                    } label: {
                        HStack {
                            if isSubmitting {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            } else {
                                Text(currentStep < totalSteps - 1 ? "Далее" : "Готово")
                            }
                        }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.orange)
                        .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    .disabled(isSubmitting)
                    .sensoryFeedback(.success, trigger: isSubmitting)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .background(Color.black)
            .navigationTitle("Утренний опрос")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Пропустить") {
                        dismiss()
                    }
                    .foregroundColor(.white.opacity(0.6))
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func submitSurvey() {
        isSubmitting = true

        let survey = SleepSurvey(
            habitTags: Array(selectedHabits),
            sleepQuality: sleepQuality,
            hadDreams: hadDreams,
            feelingRested: feelingRested,
            notes: notes.isEmpty ? nil : notes
        )

        SurveyManager.shared.saveFullSurvey(survey, modelContext: modelContext)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            dismiss()
        }
    }
}

// MARK: - Sleep Quality Step

struct SleepQualityStep: View {
    @Binding var sleepQuality: Int

    var body: some View {
        VStack(spacing: 40) {
            Spacer()

            // Title
            VStack(spacing: 8) {
                Text("Как вы спали?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Оцените качество сна")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.6))
            }

            // Current emoji
            Text(SleepQualityRating.emoji(for: sleepQuality))
                .font(.system(size: 80))
                .scaleEffect(1.1)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: sleepQuality)

            // Quality description
            Text(SleepQualityRating.description(for: sleepQuality))
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(.white)
                .contentTransition(.numericText())
                .animation(.easeInOut, value: sleepQuality)

            // Rating buttons
            HStack(spacing: 16) {
                ForEach(1...5, id: \.self) { rating in
                    SleepQualityButton(
                        rating: rating,
                        isSelected: sleepQuality == rating
                    ) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            sleepQuality = rating
                        }
                    }
                }
            }
            .padding(.horizontal, 20)

            Spacer()
            Spacer()
        }
    }
}

struct SleepQualityButton: View {
    let rating: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(SleepQualityRating.emoji(for: rating))
                    .font(.system(size: 36))

                Text("\(rating)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(isSelected ? .black : .white.opacity(0.6))
            }
            .frame(width: 56, height: 72)
            .background(isSelected ? Color.orange : Color.white.opacity(0.08))
            .cornerRadius(14)
            .scaleEffect(isSelected ? 1.1 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Feeling Step

struct FeelingStep: View {
    @Binding var feelingRested: Bool?
    @Binding var hadDreams: Bool?

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Title
            VStack(spacing: 8) {
                Text("Как себя чувствуете?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Расскажите о своём состоянии")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.6))
            }

            // Rested question
            VStack(alignment: .leading, spacing: 12) {
                Text("Чувствуете себя отдохнувшим?")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    FeelingButton(
                        title: "Да",
                        icon: "sun.max.fill",
                        color: .green,
                        isSelected: feelingRested == true
                    ) {
                        feelingRested = true
                    }

                    FeelingButton(
                        title: "Не очень",
                        icon: "cloud.fill",
                        color: .orange,
                        isSelected: feelingRested == false
                    ) {
                        feelingRested = false
                    }
                }
            }
            .padding(16)
            .background(Color.white.opacity(0.05))
            .cornerRadius(16)

            // Dreams question
            VStack(alignment: .leading, spacing: 12) {
                Text("Снились сны?")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    FeelingButton(
                        title: "Да",
                        icon: "sparkles",
                        color: .purple,
                        isSelected: hadDreams == true
                    ) {
                        hadDreams = true
                    }

                    FeelingButton(
                        title: "Нет",
                        icon: "moon.zzz",
                        color: .blue,
                        isSelected: hadDreams == false
                    ) {
                        hadDreams = false
                    }
                }
            }
            .padding(16)
            .background(Color.white.opacity(0.05))
            .cornerRadius(16)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

struct FeelingButton: View {
    let title: String
    let icon: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundColor(isSelected ? .black : color)

                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(isSelected ? .black : .white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? color : Color.white.opacity(0.08))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Yesterday's Habits Step

struct YesterdayHabitsStep: View {
    @Binding var selectedHabits: Set<String>
    @Binding var notes: String

    private let habits: [HabitTag] = [.caffeine, .alcohol, .sport, .screen, .lateFood, .meditation]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Title
                VStack(spacing: 8) {
                    Text("Вчера было:")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)

                    Text("Что могло повлиять на сон?")
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.6))
                }
                .padding(.top, 20)

                // Habits grid
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(habits, id: \.rawValue) { habit in
                        CompactHabitButton(
                            habit: habit,
                            isSelected: selectedHabits.contains(habit.rawValue)
                        ) {
                            toggleHabit(habit)
                        }
                    }
                }
                .padding(.horizontal, 20)

                // Notes field
                VStack(alignment: .leading, spacing: 8) {
                    Text("Заметки (необязательно)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))

                    TextField("Что-то ещё?", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(10)
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 20)

                Spacer(minLength: 80)
            }
        }
    }

    private func toggleHabit(_ habit: HabitTag) {
        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
            if selectedHabits.contains(habit.rawValue) {
                selectedHabits.remove(habit.rawValue)
            } else {
                selectedHabits.insert(habit.rawValue)
            }
        }
    }
}

struct CompactHabitButton: View {
    let habit: HabitTag
    let isSelected: Bool
    let action: () -> Void

    private var habitColor: Color {
        HabitTag.positiveHabits.contains(habit) ? .green : .orange
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: habit.icon)
                    .font(.system(size: 22))
                    .foregroundColor(isSelected ? .black : habitColor)

                Text(shortName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isSelected ? .black : .white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? habitColor : Color.white.opacity(0.08))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }

    private var shortName: String {
        switch habit {
        case .caffeine: return "Кофеин"
        case .alcohol: return "Алкоголь"
        case .sport: return "Спорт"
        case .screen: return "Экраны"
        case .lateFood: return "Еда"
        case .meditation: return "Медитация"
        default: return habit.displayName
        }
    }
}

#Preview {
    PostSleepSurveyView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
