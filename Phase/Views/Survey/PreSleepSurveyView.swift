import SwiftUI
import SwiftData
import PhaseShared

/// Pre-sleep survey shown in the evening before bed (iPhone)
/// Collects: physical tiredness, mental load, mood, habits
struct PreSleepSurveyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var currentStep = 0
    @State private var physicalFatigue: Int = 5
    @State private var mentalLoad: Int = 5
    @State private var selectedMood: SurveyMood = .neutral
    @State private var selectedHabits: Set<String> = []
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
                    // Step 1: Energy levels
                    EnergyLevelsStep(
                        physicalFatigue: $physicalFatigue,
                        mentalLoad: $mentalLoad
                    )
                    .tag(0)

                    // Step 2: Mood
                    MoodStep(selectedMood: $selectedMood)
                        .tag(1)

                    // Step 3: Habits
                    HabitsStep(selectedHabits: $selectedHabits)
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
                                Text(currentStep < totalSteps - 1 ? "Далее" : "Спокойной ночи")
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
            .navigationTitle("Вечерний опрос")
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
            physicalFatigue: physicalFatigue,
            mentalLoad: mentalLoad,
            mood: selectedMood,
            habitTags: Array(selectedHabits)
        )

        modelContext.insert(survey)
        try? modelContext.save()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            dismiss()
        }
    }
}

// MARK: - Progress Bar

struct ProgressBar: View {
    let currentStep: Int
    let totalSteps: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<totalSteps, id: \.self) { step in
                RoundedRectangle(cornerRadius: 2)
                    .fill(step <= currentStep ? Color.orange : Color.white.opacity(0.2))
                    .frame(height: 4)
            }
        }
    }
}

// MARK: - Energy Levels Step

struct EnergyLevelsStep: View {
    @Binding var physicalFatigue: Int
    @Binding var mentalLoad: Int

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Title
            VStack(spacing: 8) {
                Text("Как себя чувствуете?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Оцените ваш уровень энергии")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.6))
            }

            // Physical fatigue
            VStack(spacing: 16) {
                HStack {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 18))
                        .foregroundColor(.orange)

                    Text("Физическая усталость")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)

                    Spacer()

                    Text("\(physicalFatigue)/10")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.orange)
                }

                SurveySlider(value: $physicalFatigue, color: .orange)
            }
            .padding(20)
            .background(Color.white.opacity(0.05))
            .cornerRadius(16)

            // Mental load
            VStack(spacing: 16) {
                HStack {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 18))
                        .foregroundColor(.purple)

                    Text("Ментальная нагрузка")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)

                    Spacer()

                    Text("\(mentalLoad)/10")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.purple)
                }

                SurveySlider(value: $mentalLoad, color: .purple)
            }
            .padding(20)
            .background(Color.white.opacity(0.05))
            .cornerRadius(16)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

struct SurveySlider: View {
    @Binding var value: Int
    let color: Color

    @State private var isDragging = false
    @GestureState private var dragLocation: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background track with segments
                HStack(spacing: 4) {
                    ForEach(1...10, id: \.self) { level in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(level <= value ? color : Color.white.opacity(0.15))
                    }
                }

                // Invisible overlay for drag gesture
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { gesture in
                                isDragging = true
                                let newValue = calculateValue(from: gesture.location.x, in: geometry.size.width)
                                if newValue != value {
                                    value = newValue
                                }
                            }
                            .onEnded { _ in
                                isDragging = false
                            }
                    )
                    .simultaneousGesture(
                        TapGesture()
                            .onEnded { _ in }
                    )
            }
        }
        .frame(height: 32)
        .sensoryFeedback(.selection, trigger: value)
    }

    private func calculateValue(from x: CGFloat, in width: CGFloat) -> Int {
        let segmentWidth = width / 10.0
        let rawValue = Int(x / segmentWidth) + 1
        return min(max(rawValue, 1), 10)
    }
}

// MARK: - Mood Step

struct MoodStep: View {
    @Binding var selectedMood: SurveyMood

    // Use displayCases for 9 moods in 3x3 grid (excludes legacy cases)
    private let moods: [SurveyMood] = SurveyMood.displayCases

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Title
            VStack(spacing: 8) {
                Text("Какое настроение?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Выберите одно состояние")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.6))
            }

            // Mood grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(moods, id: \.rawValue) { mood in
                    MoodCard(
                        mood: mood,
                        isSelected: selectedMood == mood
                    ) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedMood = mood
                        }
                    }
                }
            }
            .padding(.horizontal, 20)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

struct MoodCard: View {
    let mood: SurveyMood
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Text(mood.emoji)
                    .font(.system(size: 36))

                Text(mood.displayName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(isSelected ? .black : .white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? Color.orange : Color.white.opacity(0.08))
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.orange : Color.white.opacity(0.05), lineWidth: 1)
            )
            .scaleEffect(isSelected ? 1.02 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

// MARK: - Habits Step

struct HabitsStep: View {
    @Binding var selectedHabits: Set<String>

    private let habits: [HabitTag] = HabitTag.allCases

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Title
            VStack(spacing: 8) {
                Text("Что было сегодня?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Выберите всё что применимо")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.6))
            }

            // Habits grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(habits, id: \.rawValue) { habit in
                    HabitCard(
                        habit: habit,
                        isSelected: selectedHabits.contains(habit.rawValue)
                    ) {
                        toggleHabit(habit)
                    }
                }
            }
            .padding(.horizontal, 20)

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 20)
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

struct HabitCard: View {
    let habit: HabitTag
    let isSelected: Bool
    let action: () -> Void

    private var habitColor: Color {
        HabitTag.positiveHabits.contains(habit) ? .green : .orange
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: habit.icon)
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? .black : habitColor)
                    .frame(width: 24)

                Text(habit.displayName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(isSelected ? .black : .white)

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(isSelected ? habitColor : Color.white.opacity(0.08))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? habitColor : Color.white.opacity(0.05), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

#Preview {
    PreSleepSurveyView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
