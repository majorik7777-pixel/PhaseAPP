import SwiftUI
import SwiftData
import PhaseShared
import WatchKit

/// Full post-sleep survey with multiple questions
/// Shows after smart delay or from notification
struct PostSleepSurveyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var currentPage = 0
    @State private var sleepQuality: Int = 3
    @State private var hadDreams: Bool?
    @State private var feelingRested: Bool?
    @State private var selectedHabits: Set<String> = []

    private let totalPages = 3

    var body: some View {
        TabView(selection: $currentPage) {
            // Page 1: Sleep Quality
            SleepQualityPage(rating: $sleepQuality)
                .tag(0)

            // Page 2: Dreams & Rested
            DreamsRestedPage(hadDreams: $hadDreams, feelingRested: $feelingRested)
                .tag(1)

            // Page 3: Habits (yesterday)
            HabitsPage(selectedHabits: $selectedHabits, onComplete: saveSurvey)
                .tag(2)
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .background(Color.black)
    }

    private func saveSurvey() {
        let survey = SleepSurvey(
            habitTags: Array(selectedHabits),
            sleepQuality: sleepQuality,
            hadDreams: hadDreams,
            feelingRested: feelingRested,
            isQuickSurvey: false
        )

        SurveyManager.shared.saveFullSurvey(survey, modelContext: modelContext)
        WKInterfaceDevice.current().play(.success)
        dismiss()
    }
}

// MARK: - Sleep Quality Page

struct SleepQualityPage: View {
    @Binding var rating: Int

    var body: some View {
        VStack(spacing: 16) {
            Text("Как спали?")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)

            // Emoji buttons
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            rating = value
                        }
                        WKInterfaceDevice.current().play(.click)
                    } label: {
                        VStack(spacing: 4) {
                            Text(SleepQualityRating.emoji(for: value))
                                .font(.system(size: 28))

                            if rating == value {
                                Text(SleepQualityRating.description(for: value))
                                    .font(.system(size: 10))
                                    .foregroundColor(.orange)
                            }
                        }
                        .frame(width: 48, height: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(rating == value ? Color.orange.opacity(0.2) : Color.clear)
                        )
                        .scaleEffect(rating == value ? 1.1 : 1.0)
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Свайп вправо для продолжения")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.4))
        }
        .padding()
    }
}

// MARK: - Dreams & Rested Page

struct DreamsRestedPage: View {
    @Binding var hadDreams: Bool?
    @Binding var feelingRested: Bool?

    var body: some View {
        VStack(spacing: 20) {
            // Dreams question
            VStack(spacing: 8) {
                Text("Снились сны?")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    DreamButton(title: "Да", icon: "sparkles", isSelected: hadDreams == true) {
                        hadDreams = true
                    }
                    DreamButton(title: "Нет", icon: "moon.zzz", isSelected: hadDreams == false) {
                        hadDreams = false
                    }
                }
            }

            // Rested question
            VStack(spacing: 8) {
                Text("Чувствуете себя отдохнувшим?")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)

                HStack(spacing: 12) {
                    DreamButton(title: "Да", icon: "sun.max.fill", isSelected: feelingRested == true) {
                        feelingRested = true
                    }
                    DreamButton(title: "Нет", icon: "cloud.fill", isSelected: feelingRested == false) {
                        feelingRested = false
                    }
                }
            }
        }
        .padding()
    }
}

struct DreamButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: {
            action()
            WKInterfaceDevice.current().play(.click)
        }) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                Text(title)
                    .font(.system(size: 12))
            }
            .foregroundColor(isSelected ? .black : .white)
            .frame(width: 60, height: 50)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Color.orange : Color.white.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Habits Page

struct HabitsPage: View {
    @Binding var selectedHabits: Set<String>
    let onComplete: () -> Void

    private let habits: [HabitTag] = [.caffeine, .alcohol, .sport, .screen, .lateFood, .meditation]

    var body: some View {
        VStack(spacing: 12) {
            Text("Вчера было:")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white)

            // Habit grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                ForEach(habits, id: \.rawValue) { habit in
                    HabitButton(
                        habit: habit,
                        isSelected: selectedHabits.contains(habit.rawValue)
                    ) {
                        toggleHabit(habit)
                    }
                }
            }

            // Complete button
            Button(action: onComplete) {
                Text("Готово")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.orange)
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding()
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

struct HabitButton: View {
    let habit: HabitTag
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: habit.icon)
                    .font(.system(size: 14))
                Text(shortName)
                    .font(.system(size: 9))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? .black : .white)
            .frame(width: 50, height: 40)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.orange : Color.white.opacity(0.1))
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
        case .meditation: return "Медит"
        default: return habit.displayName
        }
    }
}

#Preview {
    PostSleepSurveyView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
