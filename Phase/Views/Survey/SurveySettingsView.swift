import SwiftUI
import SwiftData
import PhaseShared

/// Settings view for configuring survey preferences
struct SurveySettingsView: View {
    @AppStorage("postSleepImmediate") private var immediateEnabled = false
    @AppStorage("postSleepSmartPush") private var smartPushEnabled = true
    @AppStorage("postSleepConvenient") private var convenientEnabled = true
    @AppStorage("preSleepReminder") private var preSleepReminderEnabled = true
    @AppStorage("preSleepReminderHour") private var preSleepReminderHour = 22
    @AppStorage("preSleepReminderMinute") private var preSleepReminderMinute = 0

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SleepSurvey.createdAt, order: .reverse) private var surveys: [SleepSurvey]
    @State private var showPreSleepSurvey = false
    @State private var showPostSleepSurvey = false

    /// Binding for DatePicker that stores hour/minute in AppStorage
    private var reminderTimeBinding: Binding<Date> {
        Binding<Date>(
            get: {
                var components = DateComponents()
                components.hour = preSleepReminderHour
                components.minute = preSleepReminderMinute
                return Calendar.current.date(from: components) ?? Date()
            },
            set: { newDate in
                let components = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                preSleepReminderHour = components.hour ?? 22
                preSleepReminderMinute = components.minute ?? 0
            }
        )
    }

    private var completedSurveysCount: Int {
        surveys.count
    }

    private var averageQuality: Double? {
        let qualityScores = surveys.compactMap { $0.sleepQuality }
        guard !qualityScores.isEmpty else { return nil }
        return Double(qualityScores.reduce(0, +)) / Double(qualityScores.count)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Статистика
                if completedSurveysCount > 0 {
                    SettingsSection(title: "СТАТИСТИКА") {
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.green)
                                    .frame(width: 28)

                                Text("Заполнено опросов")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Spacer()

                                Text("\(completedSurveysCount)")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.orange)
                            }
                            .padding(16)

                            if let avg = averageQuality {
                                Divider()
                                    .background(Color.white.opacity(0.1))

                                HStack {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(.yellow)
                                        .frame(width: 28)

                                    Text("Средняя оценка сна")
                                        .font(.system(size: 15))
                                        .foregroundColor(.white)

                                    Spacer()

                                    HStack(spacing: 4) {
                                        Text(String(format: "%.1f", avg))
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(.orange)
                                        Text("/ 5")
                                            .font(.system(size: 13))
                                            .foregroundColor(.white.opacity(0.5))
                                    }
                                }
                                .padding(16)
                            }
                        }
                    }
                }

                // Утренний опрос
                SettingsSection(title: "УТРЕННИЙ ОПРОС") {
                    VStack(spacing: 0) {
                        // Immediate
                        SurveyModeToggle(
                            icon: "alarm.fill",
                            iconColor: .orange,
                            title: "Сразу при отключении",
                            description: "Быстрый опрос (1 тап)",
                            isEnabled: $immediateEnabled
                        )

                        Divider()
                            .background(Color.white.opacity(0.1))

                        // Smart push
                        SurveyModeToggle(
                            icon: "figure.walk",
                            iconColor: .green,
                            title: "Умное напоминание",
                            description: "Когда вы начнёте ходить",
                            isEnabled: $smartPushEnabled
                        )

                        Divider()
                            .background(Color.white.opacity(0.1))

                        // Convenient
                        SurveyModeToggle(
                            icon: "clock.fill",
                            iconColor: .blue,
                            title: "До обеда",
                            description: "Напоминание в удобное время",
                            isEnabled: $convenientEnabled
                        )

                        Divider()
                            .background(Color.white.opacity(0.1))

                        // Info
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundColor(.white.opacity(0.4))
                                    .font(.system(size: 14))

                                Text("Опрос всегда можно пропустить")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                        .padding(16)
                    }
                }

                // Вечерний опрос
                SettingsSection(title: "ВЕЧЕРНИЙ ОПРОС") {
                    VStack(spacing: 0) {
                        // Pre-sleep reminder
                        SurveyModeToggle(
                            icon: "moon.stars.fill",
                            iconColor: .purple,
                            title: "Напоминание перед сном",
                            description: "Записать привычки дня",
                            isEnabled: $preSleepReminderEnabled
                        )

                        if preSleepReminderEnabled {
                            Divider()
                                .background(Color.white.opacity(0.1))

                            // Reminder time picker
                            HStack {
                                Image(systemName: "clock.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.purple)
                                    .frame(width: 28)

                                Text("Время напоминания")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Spacer()

                                DatePicker(
                                    "",
                                    selection: reminderTimeBinding,
                                    displayedComponents: .hourAndMinute
                                )
                                .labelsHidden()
                                .colorScheme(.dark)
                                .tint(.purple)
                            }
                            .padding(16)
                        }
                    }
                }

                // Быстрые действия
                SettingsSection(title: "ТЕСТ ОПРОСОВ") {
                    VStack(spacing: 0) {
                        Button {
                            showPreSleepSurvey = true
                        } label: {
                            HStack {
                                Image(systemName: "moon.stars.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.purple)
                                    .frame(width: 28)

                                Text("Открыть вечерний опрос")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Spacer()

                                Image(systemName: "arrow.right.circle.fill")
                                    .foregroundColor(.purple)
                            }
                            .padding(16)
                        }
                        .buttonStyle(.plain)

                        Divider()
                            .background(Color.white.opacity(0.1))

                        Button {
                            showPostSleepSurvey = true
                        } label: {
                            HStack {
                                Image(systemName: "sun.max.fill")
                                    .font(.system(size: 16))
                                    .foregroundColor(.orange)
                                    .frame(width: 28)

                                Text("Открыть утренний опрос")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)

                                Spacer()

                                Image(systemName: "arrow.right.circle.fill")
                                    .foregroundColor(.orange)
                            }
                            .padding(16)
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Зачем нужны опросы
                VStack(alignment: .leading, spacing: 12) {
                    Text("Зачем нужны опросы?")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)

                    VStack(alignment: .leading, spacing: 8) {
                        SurveyBenefitRow(icon: "chart.line.uptrend.xyaxis", text: "Улучшают точность Sleep Score")
                        SurveyBenefitRow(icon: "lightbulb.fill", text: "Помогают найти паттерны сна")
                        SurveyBenefitRow(icon: "cup.and.saucer.fill", text: "Показывают влияние привычек")
                        SurveyBenefitRow(icon: "brain.head.profile", text: "Персональные рекомендации")
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white.opacity(0.05))
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(Color.black)
        .navigationTitle("Опросы")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showPreSleepSurvey) {
            PreSleepSurveyView()
        }
        .sheet(isPresented: $showPostSleepSurvey) {
            PostSleepSurveyView()
        }
    }
}

// MARK: - Survey Mode Toggle

struct SurveyModeToggle: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    @Binding var isEnabled: Bool

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(.white)

                Text(description)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            Toggle("", isOn: $isEnabled)
                .labelsHidden()
                .tint(.orange)
        }
        .padding(16)
    }
}

// MARK: - Survey Benefit Row

struct SurveyBenefitRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.orange)
                .frame(width: 20)

            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

#Preview {
    NavigationStack {
        SurveySettingsView()
    }
    .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
