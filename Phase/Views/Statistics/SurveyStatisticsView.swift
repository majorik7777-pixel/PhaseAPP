import SwiftUI
import SwiftData
import Charts
import PhaseShared

/// Экран статистики опросов - тренды, корреляции, хитмап
struct SurveyStatisticsView: View {
    @Query(sort: \SleepSurvey.createdAt, order: .reverse) private var surveys: [SleepSurvey]
    @State private var selectedPeriod: StatsPeriod = .month

    private var filteredSurveys: [SleepSurvey] {
        let cutoffDate: Date
        switch selectedPeriod {
        case .week:
            cutoffDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        case .month:
            cutoffDate = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
        case .threeMonths:
            cutoffDate = Calendar.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
        }
        return surveys.filter { $0.createdAt >= cutoffDate }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                // Period Picker
                periodPicker

                if filteredSurveys.isEmpty {
                    emptyState
                } else {
                    // Календарь-хитмап
                    CalendarHeatmapSection(surveys: filteredSurveys, period: selectedPeriod)

                    // График качества сна
                    QualityTrendSection(surveys: filteredSurveys)

                    // Корреляции привычек
                    HabitCorrelationsSection(surveys: filteredSurveys)

                    // Распределение настроений
                    MoodDistributionSection(surveys: filteredSurveys)

                    // Статистика
                    SummaryStatsSection(surveys: filteredSurveys)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color.black)
        .navigationTitle("Анализ опросов")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }

    private var periodPicker: some View {
        HStack(spacing: 8) {
            ForEach(StatsPeriod.allCases, id: \.self) { period in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedPeriod = period
                    }
                } label: {
                    Text(period.title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(selectedPeriod == period ? .black : .white.opacity(0.7))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(selectedPeriod == period ? Color.orange : Color.white.opacity(0.1))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "list.clipboard")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.3))

            Text("Нет данных опросов")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            Text("Заполняйте опросы утром и вечером для анализа закономерностей")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Stats Period

enum StatsPeriod: CaseIterable {
    case week
    case month
    case threeMonths

    var title: String {
        switch self {
        case .week: return "Неделя"
        case .month: return "Месяц"
        case .threeMonths: return "3 месяца"
        }
    }
}

// MARK: - Calendar Heatmap Section

struct CalendarHeatmapSection: View {
    let surveys: [SleepSurvey]
    let period: StatsPeriod

    private var qualityByDate: [Date: Int] {
        var result: [Date: Int] = [:]
        let calendar = Calendar.current
        for survey in surveys {
            if let quality = survey.sleepQuality {
                let day = calendar.startOfDay(for: survey.createdAt)
                result[day] = quality
            }
        }
        return result
    }

    private var daysCount: Int {
        switch period {
        case .week: return 7
        case .month: return 28
        case .threeMonths: return 90
        }
    }

    private var weeks: [[Date]] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var result: [[Date]] = []
        var currentWeek: [Date] = []

        // Start from Monday of the current week
        let weekday = calendar.component(.weekday, from: today)
        let daysFromMonday = (weekday + 5) % 7 // Convert to Monday-based (0 = Mon)

        for dayOffset in (0..<daysCount).reversed() {
            if let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) {
                currentWeek.append(date)
                if currentWeek.count == 7 {
                    result.append(currentWeek)
                    currentWeek = []
                }
            }
        }
        if !currentWeek.isEmpty {
            // Pad incomplete week
            result.append(currentWeek)
        }

        return result
    }

    private var periodSubtitle: String {
        switch period {
        case .week: return "За последние 7 дней"
        case .month: return "За последний месяц"
        case .threeMonths: return "За последние 3 месяца"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Качество сна")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white.opacity(0.6))

                Text(periodSubtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.4))
            }

            VStack(spacing: 4) {
                // Day labels
                HStack(spacing: 4) {
                    ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) { day in
                        Text(day)
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.4))
                            .frame(maxWidth: .infinity)
                    }
                }

                // Calendar grid
                ForEach(weeks, id: \.first) { week in
                    HStack(spacing: 4) {
                        ForEach(week, id: \.self) { date in
                            HeatmapCell(date: date, quality: qualityByDate[date])
                        }
                    }
                }
            }

            // Legend
            HStack(spacing: 16) {
                HStack(spacing: 4) {
                    Circle().fill(Color.red.opacity(0.7)).frame(width: 8, height: 8)
                    Text("Плохо").font(.system(size: 10)).foregroundColor(.white.opacity(0.5))
                }
                HStack(spacing: 4) {
                    Circle().fill(Color.orange.opacity(0.7)).frame(width: 8, height: 8)
                    Text("Средне").font(.system(size: 10)).foregroundColor(.white.opacity(0.5))
                }
                HStack(spacing: 4) {
                    Circle().fill(Color.green.opacity(0.7)).frame(width: 8, height: 8)
                    Text("Хорошо").font(.system(size: 10)).foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.top, 4)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
        )
    }
}

struct HeatmapCell: View {
    let date: Date
    let quality: Int?

    private var color: Color {
        guard let q = quality else { return Color.white.opacity(0.1) }
        switch q {
        case 1: return .red.opacity(0.8)
        case 2: return .orange.opacity(0.6)
        case 3: return .yellow.opacity(0.5)
        case 4: return .green.opacity(0.5)
        case 5: return .green.opacity(0.8)
        default: return .white.opacity(0.1)
        }
    }

    private var dayNumber: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(color)

            Text(dayNumber)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(quality != nil ? .white : .white.opacity(0.3))
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Quality Trend Section

struct QualityTrendSection: View {
    let surveys: [SleepSurvey]

    private var chartData: [(date: Date, quality: Int)] {
        surveys
            .filter { $0.sleepQuality != nil }
            .sorted { $0.createdAt < $1.createdAt }
            .map { (date: $0.createdAt, quality: $0.sleepQuality!) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Тренд качества сна")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.6))

            if chartData.isEmpty {
                Text("Недостаточно данных")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)
            } else {
                Chart(chartData, id: \.date) { item in
                    LineMark(
                        x: .value("Дата", item.date),
                        y: .value("Качество", item.quality)
                    )
                    .foregroundStyle(Color.orange.gradient)
                    .lineStyle(StrokeStyle(lineWidth: 2))

                    PointMark(
                        x: .value("Дата", item.date),
                        y: .value("Качество", item.quality)
                    )
                    .foregroundStyle(Color.orange)
                    .symbolSize(40)
                }
                .chartYScale(domain: 1...5)
                .chartYAxis {
                    AxisMarks(values: [1, 2, 3, 4, 5]) { value in
                        AxisValueLabel {
                            if let v = value.as(Int.self) {
                                Text(SleepQualityRating.emoji(for: v))
                                    .font(.system(size: 12))
                            }
                        }
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4]))
                            .foregroundStyle(Color.white.opacity(0.1))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(formatDate(date))
                                    .font(.system(size: 10))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                    }
                }
                .frame(height: 150)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
        )
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d.MM"
        return formatter.string(from: date)
    }
}

// MARK: - Habit Correlations Section

struct HabitCorrelationsSection: View {
    let surveys: [SleepSurvey]

    private var habitStats: [HabitStat] {
        var stats: [String: (count: Int, totalQuality: Int)] = [:]

        for survey in surveys {
            guard let quality = survey.sleepQuality else { continue }
            for habit in survey.habitTags {
                let current = stats[habit] ?? (count: 0, totalQuality: 0)
                stats[habit] = (count: current.count + 1, totalQuality: current.totalQuality + quality)
            }
        }

        return stats.map { key, value in
            let avgQuality = Double(value.totalQuality) / Double(value.count)
            return HabitStat(
                habit: key,
                count: value.count,
                avgQuality: avgQuality
            )
        }
        .sorted { $0.count > $1.count }
        .prefix(6)
        .map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Влияние привычек")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.6))

            if habitStats.isEmpty {
                Text("Отмечайте привычки в опросах для анализа")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.4))
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 10) {
                    ForEach(habitStats, id: \.habit) { stat in
                        HabitCorrelationRow(stat: stat)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
        )
    }
}

struct HabitStat: Identifiable {
    let id = UUID()
    let habit: String
    let count: Int
    let avgQuality: Double

    var habitTag: HabitTag? {
        HabitTag(rawValue: habit)
    }

    var impact: HabitImpact {
        if avgQuality >= 4.0 { return .positive }
        else if avgQuality >= 3.0 { return .neutral }
        else { return .negative }
    }
}

enum HabitImpact {
    case positive, neutral, negative

    var color: Color {
        switch self {
        case .positive: return .green
        case .neutral: return .orange
        case .negative: return .red
        }
    }

    var icon: String {
        switch self {
        case .positive: return "arrow.up.circle.fill"
        case .neutral: return "minus.circle.fill"
        case .negative: return "arrow.down.circle.fill"
        }
    }
}

struct HabitCorrelationRow: View {
    let stat: HabitStat

    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: stat.habitTag?.icon ?? "tag.fill")
                .font(.system(size: 14))
                .foregroundColor(Color(hex: stat.habitTag?.colorHex ?? "#888888"))
                .frame(width: 32, height: 32)
                .background(Color(hex: stat.habitTag?.colorHex ?? "#888888").opacity(0.2))
                .cornerRadius(8)

            // Name
            VStack(alignment: .leading, spacing: 2) {
                Text(stat.habitTag?.displayName ?? stat.habit)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

                Text("\(stat.count) раз")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            // Quality indicator
            HStack(spacing: 4) {
                Image(systemName: stat.impact.icon)
                    .font(.system(size: 12))
                    .foregroundColor(stat.impact.color)

                Text(String(format: "%.1f", stat.avgQuality))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(stat.impact.color)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.04))
        )
    }
}

// MARK: - Mood Distribution Section

struct MoodDistributionSection: View {
    let surveys: [SleepSurvey]

    private var moodCounts: [(mood: SurveyMood, count: Int)] {
        var counts: [SurveyMood: Int] = [:]
        for survey in surveys {
            if let mood = survey.mood {
                counts[mood, default: 0] += 1
            }
        }
        return counts
            .map { (mood: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
    }

    private var total: Int {
        moodCounts.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Настроение перед сном")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.6))

            if moodCounts.isEmpty {
                Text("Нет данных о настроении")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.4))
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 8) {
                    ForEach(moodCounts.prefix(5), id: \.mood) { item in
                        MoodRow(mood: item.mood, count: item.count, total: total)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
        )
    }
}

struct MoodRow: View {
    let mood: SurveyMood
    let count: Int
    let total: Int

    private var percentage: Double {
        guard total > 0 else { return 0 }
        return Double(count) / Double(total)
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(mood.emoji)
                .font(.system(size: 20))

            Text(mood.displayName)
                .font(.system(size: 14))
                .foregroundColor(.white)

            Spacer()

            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.1))

                    RoundedRectangle(cornerRadius: 4)
                        .fill(mood.isPositive ? Color.green.opacity(0.6) : Color.orange.opacity(0.6))
                        .frame(width: geometry.size.width * percentage)
                }
            }
            .frame(width: 80, height: 8)

            Text("\(Int(percentage * 100))%")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.6))
                .frame(width: 36, alignment: .trailing)
        }
    }
}

// MARK: - Summary Stats Section

struct SummaryStatsSection: View {
    let surveys: [SleepSurvey]

    private var avgQuality: Double {
        let qualities = surveys.compactMap { $0.sleepQuality }
        guard !qualities.isEmpty else { return 0 }
        return Double(qualities.reduce(0, +)) / Double(qualities.count)
    }

    private var dreamsPercentage: Int {
        let dreamSurveys = surveys.filter { $0.hadDreams == true }
        guard !surveys.isEmpty else { return 0 }
        return Int(Double(dreamSurveys.count) / Double(surveys.count) * 100)
    }

    private var restedPercentage: Int {
        let restedSurveys = surveys.filter { $0.feelingRested == true }
        guard !surveys.isEmpty else { return 0 }
        return Int(Double(restedSurveys.count) / Double(surveys.count) * 100)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Сводка")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.6))

            HStack(spacing: 12) {
                SummaryStatCard(
                    icon: "star.fill",
                    title: "Ср. качество",
                    value: String(format: "%.1f", avgQuality),
                    color: .orange
                )

                SummaryStatCard(
                    icon: "moon.stars.fill",
                    title: "Видели сны",
                    value: "\(dreamsPercentage)%",
                    color: .purple
                )

                SummaryStatCard(
                    icon: "sun.max.fill",
                    title: "Отдохнули",
                    value: "\(restedPercentage)%",
                    color: .green
                )
            }

            Text("\(surveys.count) опросов за период")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.4))
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
        )
    }
}

struct SummaryStatCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(color)

            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.04))
        )
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    NavigationStack {
        SurveyStatisticsView()
    }
    .modelContainer(for: [SleepSurvey.self], inMemory: true)
}
