import SwiftUI
import SwiftData
import PhaseShared

/// Sleep Diary - history of surveys, notes, and habits
struct SleepDiaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SleepSurvey.createdAt, order: .reverse) private var surveys: [SleepSurvey]

    @State private var searchText = ""
    @State private var selectedPeriod: DiaryPeriod = .week
    @State private var showAddNote = false

    private var filteredSurveys: [SleepSurvey] {
        let periodFiltered = surveys.filter { survey in
            survey.createdAt >= selectedPeriod.startDate
        }

        if searchText.isEmpty {
            return periodFiltered
        }

        return periodFiltered.filter { survey in
            survey.notes?.localizedCaseInsensitiveContains(searchText) ?? false ||
            survey.habitTags.contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    private var groupedSurveys: [(String, [SleepSurvey])] {
        let grouped = Dictionary(grouping: filteredSurveys) { survey in
            formatDateHeader(survey.createdAt)
        }
        return grouped.sorted { $0.key > $1.key }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Period filter
                    PeriodFilterView(selectedPeriod: $selectedPeriod)

                    // Quick stats
                    if !filteredSurveys.isEmpty {
                        DiaryStatsCard(surveys: filteredSurveys)
                    }

                    // Survey list
                    if groupedSurveys.isEmpty {
                        EmptyDiaryView()
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(groupedSurveys, id: \.0) { dateString, surveysForDate in
                                Section {
                                    ForEach(surveysForDate, id: \.id) { survey in
                                        DiaryEntryCard(survey: survey)
                                    }
                                } header: {
                                    HStack {
                                        Text(dateString)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(.white.opacity(0.5))
                                        Spacer()
                                    }
                                    .padding(.top, 8)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Color.black)
            .navigationTitle("Дневник сна")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Поиск по заметкам")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddNote = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.orange)
                    }
                }
            }
            .sheet(isPresented: $showAddNote) {
                AddNoteView()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func formatDateHeader(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")

        if Calendar.current.isDateInToday(date) {
            return "Сегодня"
        } else if Calendar.current.isDateInYesterday(date) {
            return "Вчера"
        } else {
            formatter.dateFormat = "d MMMM"
            return formatter.string(from: date)
        }
    }
}

// MARK: - Period Filter

enum DiaryPeriod: String, CaseIterable {
    case week = "Неделя"
    case month = "Месяц"
    case all = "Всё время"

    var startDate: Date {
        let calendar = Calendar.current
        switch self {
        case .week:
            return calendar.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        case .month:
            return calendar.date(byAdding: .month, value: -1, to: Date()) ?? Date()
        case .all:
            return Date.distantPast
        }
    }
}

struct PeriodFilterView: View {
    @Binding var selectedPeriod: DiaryPeriod

    var body: some View {
        HStack(spacing: 8) {
            ForEach(DiaryPeriod.allCases, id: \.self) { period in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedPeriod = period
                    }
                } label: {
                    Text(period.rawValue)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(selectedPeriod == period ? .black : .white.opacity(0.7))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(selectedPeriod == period ? Color.orange : Color.white.opacity(0.1))
                        .cornerRadius(20)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }
}

// MARK: - Diary Stats Card

struct DiaryStatsCard: View {
    let surveys: [SleepSurvey]

    private var averageMood: SurveyMood? {
        let moods = surveys.compactMap { $0.mood }
        guard !moods.isEmpty else { return nil }
        // Find most common mood
        let moodCounts = Dictionary(grouping: moods, by: { $0 }).mapValues { $0.count }
        return moodCounts.max(by: { $0.value < $1.value })?.key
    }

    private var topHabits: [(String, Int)] {
        var habitCounts: [String: Int] = [:]
        for survey in surveys {
            for habit in survey.habitTags {
                habitCounts[habit, default: 0] += 1
            }
        }
        return habitCounts.sorted { $0.value > $1.value }.prefix(3).map { ($0.key, $0.value) }
    }

    private var averageQuality: Double? {
        let qualities = surveys.compactMap { $0.sleepQuality }
        guard !qualities.isEmpty else { return nil }
        return Double(qualities.reduce(0, +)) / Double(qualities.count)
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.purple)

                Text("Статистика периода")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()

                Text("\(surveys.count) записей")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.5))
            }

            HStack(spacing: 16) {
                // Average mood
                if let mood = averageMood {
                    VStack(spacing: 4) {
                        Text(mood.emoji)
                            .font(.system(size: 24))
                        Text("Настроение")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity)
                }

                // Average quality
                if let quality = averageQuality {
                    VStack(spacing: 4) {
                        Text(String(format: "%.1f", quality))
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(.orange)
                        Text("Ср. оценка")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity)
                }

                // Survey count
                VStack(spacing: 4) {
                    Text("\(surveys.count)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                    Text("Опросов")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
            }

            // Top habits
            if !topHabits.isEmpty {
                Divider()
                    .background(Color.white.opacity(0.1))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Частые привычки")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))

                    HStack(spacing: 8) {
                        ForEach(topHabits, id: \.0) { habit, count in
                            if let habitTag = HabitTag(rawValue: habit) {
                                HStack(spacing: 4) {
                                    Image(systemName: habitTag.icon)
                                        .font(.system(size: 12))
                                    Text("\(count)")
                                        .font(.system(size: 12, weight: .medium))
                                }
                                .foregroundColor(.white.opacity(0.7))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.1))
                                .cornerRadius(12)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
        )
    }
}

// MARK: - Diary Entry Card

struct DiaryEntryCard: View {
    let survey: SleepSurvey

    private var isPreSleep: Bool {
        survey.sleepQuality == nil
    }

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: survey.createdAt)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: isPreSleep ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: 14))
                    .foregroundColor(isPreSleep ? .purple : .orange)

                Text(isPreSleep ? "Вечерний опрос" : "Утренний опрос")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

                Spacer()

                Text(timeString)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            // Content
            if isPreSleep {
                // Pre-sleep data
                HStack(spacing: 16) {
                    if let mood = survey.mood {
                        VStack(spacing: 2) {
                            Text(mood.emoji)
                                .font(.system(size: 20))
                            Text(mood.displayName)
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }

                    if let fatigue = survey.physicalFatigue {
                        VStack(spacing: 2) {
                            Text("\(fatigue)/10")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.orange)
                            Text("Усталость")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }

                    if let mental = survey.mentalLoad {
                        VStack(spacing: 2) {
                            Text("\(mental)/10")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.purple)
                            Text("Нагрузка")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                }
            } else {
                // Post-sleep data
                HStack(spacing: 16) {
                    if let quality = survey.sleepQuality {
                        VStack(spacing: 2) {
                            Text(SleepQualityRating.emoji(for: quality))
                                .font(.system(size: 20))
                            Text("\(quality)/5")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }

                    if let rested = survey.feelingRested {
                        VStack(spacing: 2) {
                            Image(systemName: rested ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundColor(rested ? .green : .red)
                            Text("Отдохнул")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }

                    if let dreams = survey.hadDreams {
                        VStack(spacing: 2) {
                            Image(systemName: dreams ? "cloud.fill" : "cloud")
                                .font(.system(size: 18))
                                .foregroundColor(.blue)
                            Text("Сны")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                }
            }

            // Habit tags
            if !survey.habitTags.isEmpty {
                HStack(spacing: 6) {
                    ForEach(survey.habitTags.prefix(4), id: \.self) { tagString in
                        if let habit = HabitTag(rawValue: tagString) {
                            Image(systemName: habit.icon)
                                .font(.system(size: 12))
                                .foregroundColor(HabitTag.positiveHabits.contains(habit) ? .green : .orange)
                        }
                    }
                    if survey.habitTags.count > 4 {
                        Text("+\(survey.habitTags.count - 4)")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }

            // Notes
            if let notes = survey.notes, !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(2)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Empty Diary View

struct EmptyDiaryView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "book.closed")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.2))

            Text("Пока нет записей")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white.opacity(0.6))

            Text("Заполняйте опросы перед сном\nи после пробуждения")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

// MARK: - Add Note View

struct AddNoteView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var noteText = ""
    @State private var selectedMood: SurveyMood = .neutral
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Mood selection
                VStack(alignment: .leading, spacing: 12) {
                    Text("Как себя чувствуете?")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)

                    HStack(spacing: 8) {
                        ForEach([SurveyMood.excellent, .good, .neutral, .tired, .stressed], id: \.rawValue) { mood in
                            Button {
                                selectedMood = mood
                            } label: {
                                Text(mood.emoji)
                                    .font(.system(size: 28))
                                    .padding(8)
                                    .background(selectedMood == mood ? Color.orange : Color.white.opacity(0.1))
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Note text
                VStack(alignment: .leading, spacing: 8) {
                    Text("Заметка")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)

                    TextEditor(text: $noteText)
                        .scrollContentBackground(.hidden)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(12)
                        .frame(minHeight: 120)
                        .focused($isTextFieldFocused)
                }

                Spacer()

                // Save button
                Button {
                    saveNote()
                } label: {
                    Text("Сохранить")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.orange)
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)
                .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
            }
            .padding(20)
            .background(Color.black)
            .navigationTitle("Новая заметка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .foregroundColor(.white.opacity(0.7))
                }
            }
            .onAppear {
                isTextFieldFocused = true
            }
            .alert("Ошибка сохранения", isPresented: $showErrorAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func saveNote() {
        let trimmedNote = noteText.trimmingCharacters(in: .whitespacesAndNewlines)

        let survey = SleepSurvey(
            mood: selectedMood,
            notes: trimmedNote
        )
        modelContext.insert(survey)

        do {
            try modelContext.save()
            print("✅ Note saved successfully: \(trimmedNote.prefix(30))...")
            dismiss()
        } catch {
            print("❌ Error saving note: \(error)")
            errorMessage = "Не удалось сохранить заметку. Попробуйте ещё раз."
            showErrorAlert = true
        }
    }
}

#Preview {
    SleepDiaryView()
        .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
