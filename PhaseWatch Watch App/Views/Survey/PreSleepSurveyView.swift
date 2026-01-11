import SwiftUI
import SwiftData
import PhaseShared
import WatchKit

/// Pre-sleep survey shown in the evening before bed
/// Collects: physical tiredness, mental load, mood, habits
struct PreSleepSurveyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var currentPage = 0
    @State private var physicalFatigue: Int = 5
    @State private var mentalLoad: Int = 5
    @State private var selectedMood: SurveyMood = .neutral
    @State private var selectedHabits: Set<String> = []

    private let totalPages = 3

    var body: some View {
        TabView(selection: $currentPage) {
            // Page 1: Physical & Mental state
            EnergyStatePage(
                physicalFatigue: $physicalFatigue,
                mentalLoad: $mentalLoad
            )
            .tag(0)

            // Page 2: Mood
            MoodPage(selectedMood: $selectedMood)
                .tag(1)

            // Page 3: Today's habits
            TodayHabitsPage(
                selectedHabits: $selectedHabits,
                onComplete: saveSurvey
            )
            .tag(2)
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .background(Color.black)
    }

    private func saveSurvey() {
        let survey = SleepSurvey(
            physicalFatigue: physicalFatigue,
            mentalLoad: mentalLoad,
            mood: selectedMood,
            habitTags: Array(selectedHabits)
        )

        modelContext.insert(survey)
        try? modelContext.save()

        WKInterfaceDevice.current().play(.success)
        dismiss()
    }
}

// MARK: - Energy State Page

struct EnergyStatePage: View {
    @Binding var physicalFatigue: Int
    @Binding var mentalLoad: Int

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("Как себя чувствуете?")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)

                // Physical fatigue
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "figure.walk")
                            .foregroundColor(.orange)
                        Text("Физ. усталость")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.8))
                    }

                    EnergySlider(value: $physicalFatigue, color: .orange)
                }

                // Mental load
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .foregroundColor(.purple)
                        Text("Ментальная нагрузка")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.8))
                    }

                    EnergySlider(value: $mentalLoad, color: .purple)
                }

                Text("Свайп вправо")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding()
        }
    }
}

struct EnergySlider: View {
    @Binding var value: Int
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...10, id: \.self) { level in
                Button {
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                        value = level
                    }
                    WKInterfaceDevice.current().play(.click)
                } label: {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(level <= value ? color : Color.white.opacity(0.2))
                        .frame(height: 24)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Mood Page

struct MoodPage: View {
    @Binding var selectedMood: SurveyMood

    private let moods: [SurveyMood] = [.happy, .neutral, .tired, .stressed, .anxious, .sad]

    var body: some View {
        VStack(spacing: 12) {
            Text("Настроение")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 10) {
                ForEach(moods, id: \.rawValue) { mood in
                    MoodButton(
                        mood: mood,
                        isSelected: selectedMood == mood
                    ) {
                        selectMood(mood)
                    }
                }
            }

            Text("Свайп вправо")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.4))
        }
        .padding()
    }

    private func selectMood(_ mood: SurveyMood) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            selectedMood = mood
        }
        WKInterfaceDevice.current().play(.click)
    }
}

struct MoodButton: View {
    let mood: SurveyMood
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(mood.emoji)
                    .font(.system(size: 24))
                Text(mood.displayName)
                    .font(.system(size: 10))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? .black : .white)
            .frame(width: 52, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Color.orange : Color.white.opacity(0.1))
            )
            .scaleEffect(isSelected ? 1.05 : 1.0)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Today's Habits Page

struct TodayHabitsPage: View {
    @Binding var selectedHabits: Set<String>
    let onComplete: () -> Void

    private let habits: [HabitTag] = [.caffeine, .alcohol, .sport, .screen, .lateFood, .stress, .meditation, .reading]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Сегодня было:")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)

                // Habit grid
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 6) {
                    ForEach(habits, id: \.rawValue) { habit in
                        PreSleepHabitButton(
                            habit: habit,
                            isSelected: selectedHabits.contains(habit.rawValue)
                        ) {
                            toggleHabit(habit)
                        }
                    }
                }

                // Complete button
                Button(action: onComplete) {
                    Text("Спокойной ночи")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.orange)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
            .padding()
        }
    }

    private func toggleHabit(_ habit: HabitTag) {
        WKInterfaceDevice.current().play(.click)
        if selectedHabits.contains(habit.rawValue) {
            selectedHabits.remove(habit.rawValue)
        } else {
            selectedHabits.insert(habit.rawValue)
        }
    }
}

struct PreSleepHabitButton: View {
    let habit: HabitTag
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: habit.icon)
                    .font(.system(size: 14))
                Text(shortName)
                    .font(.system(size: 8))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? .black : .white)
            .frame(width: 38, height: 36)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? habitColor : Color.white.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
    }

    private var shortName: String {
        switch habit {
        case .caffeine: return "Кофе"
        case .alcohol: return "Алко"
        case .sport: return "Спорт"
        case .screen: return "Экран"
        case .lateFood: return "Еда"
        case .stress: return "Стресс"
        case .meditation: return "Медит"
        case .reading: return "Книга"
        }
    }

    private var habitColor: Color {
        HabitTag.positiveHabits.contains(habit) ? .green : .orange
    }
}

#Preview {
    PreSleepSurveyView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
