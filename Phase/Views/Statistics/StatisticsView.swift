import SwiftUI
import SwiftData
import PhaseShared
import HealthKit

struct StatisticsView: View {
    @Environment(HealthKitManager.self) private var healthKitManager
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SleepSession.startDate, order: .reverse) private var sleepSessions: [SleepSession]
    @State private var isLoading = false
    @State private var lastSleepData: SleepData?
    @State private var cachedScore: Int?
    @State private var cachedConsistency: Int?
    @State private var isImportingHistory = false
    @State private var importProgress: String = ""
    @AppStorage("hasImportedHistoricalSleep") private var hasImportedHistoricalSleep = false

    // Limit sessions for performance
    private var recentSessions: [SleepSession] {
        Array(sleepSessions.prefix(14))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 20) {
                    // Main Sleep Card - показывает последнюю ночь
                    lastNightSection

                    // Quick Stats Grid
                    if !recentSessions.isEmpty {
                        weeklyStatsSection
                    }

                    // Navigation Cards
                    navigationSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(Color.black)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("Статистика")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .task {
            await loadData()
        }
        .refreshable {
            await loadData()
        }
    }

    // MARK: - Last Night Section

    @ViewBuilder
    private var lastNightSection: some View {
        if isImportingHistory {
            ImportingCard(progress: importProgress)
        } else if isLoading {
            LoadingCard()
        } else if let sleepData = lastSleepData {
            LastNightCard(
                sleepData: sleepData,
                score: cachedScore ?? 0,
                session: recentSessions.first
            )
        } else if healthKitManager.authorizationStatus == .notDetermined {
            PermissionCard(onRequest: requestPermission)
        } else {
            NoDataCard()
        }
    }

    // MARK: - Weekly Stats Section

    private var weeklyStatsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("За неделю")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.6))
                .padding(.leading, 4)

            HStack(spacing: 12) {
                MiniStatCard(
                    icon: "clock.fill",
                    title: "Ср. сон",
                    value: averageSleepDuration,
                    color: .blue
                )

                MiniStatCard(
                    icon: "star.fill",
                    title: "Ср. балл",
                    value: "\(averageScore)",
                    color: .orange
                )

                MiniStatCard(
                    icon: "chart.line.uptrend.xyaxis",
                    title: "Регулярность",
                    value: "\(cachedConsistency ?? 0)%",
                    color: .green
                )
            }
        }
    }

    // MARK: - Navigation Section

    private var navigationSection: some View {
        VStack(spacing: 12) {
            // История сна
            NavigationLink(destination: SleepHistoryView()) {
                NavCard(
                    icon: "calendar",
                    title: "История сна",
                    subtitle: "\(sleepSessions.count) записей",
                    color: .blue
                )
            }
            .buttonStyle(.plain)

            // Инсайты
            NavigationLink(destination: InsightsView()) {
                NavCard(
                    icon: "lightbulb.fill",
                    title: "Инсайты",
                    subtitle: "Рекомендации и тренды",
                    color: .orange
                )
            }
            .buttonStyle(.plain)

            // Анализ опросов
            NavigationLink(destination: SurveyStatisticsView()) {
                NavCard(
                    icon: "chart.bar.xaxis",
                    title: "Анализ опросов",
                    subtitle: "Привычки, тренды, хитмап",
                    color: .purple
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Computed Properties

    private var averageSleepDuration: String {
        let weekSessions = Array(recentSessions.prefix(7))
        guard !weekSessions.isEmpty else { return "--" }
        let totalMinutes = weekSessions.reduce(0) { $0 + Int($1.totalDuration / 60) }
        let avgMinutes = totalMinutes / weekSessions.count
        let hours = avgMinutes / 60
        let mins = avgMinutes % 60
        return "\(hours)ч \(mins)м"
    }

    private var averageScore: Int {
        let weekSessions = Array(recentSessions.prefix(7))
        guard !weekSessions.isEmpty else { return 0 }
        let scores = weekSessions.compactMap { $0.sleepScore }
        guard !scores.isEmpty else { return 0 }
        return scores.reduce(0, +) / scores.count
    }

    // MARK: - Data Loading

    private func loadData() async {
        guard healthKitManager.isHealthKitAvailable else { return }
        guard !isLoading else { return }

        isLoading = true
        defer { isLoading = false }

        // Import historical data on first launch
        if !hasImportedHistoricalSleep && healthKitManager.authorizationStatus == .sharingAuthorized {
            await importHistoricalData()
        }

        // Load sleep data in background
        do {
            let sleepData = try await healthKitManager.fetchLastNightSleep()
            await MainActor.run {
                self.lastSleepData = sleepData

                // Calculate and cache score
                if let data = sleepData {
                    self.cachedScore = calculateScore(from: data)
                }

                // Calculate consistency score once
                if !recentSessions.isEmpty {
                    let result = SleepConsistencyCalculator.shared.calculateConsistencyScore(
                        sessions: recentSessions
                    )
                    self.cachedConsistency = result.score
                }
            }

            // Save session if new
            if let sleepData = sleepData {
                await saveSleepSession(from: sleepData)
            }
        } catch {
            print("Error fetching sleep data: \(error)")
        }
    }

    private func importHistoricalData() async {
        await MainActor.run {
            isImportingHistory = true
            importProgress = "Загрузка исторических данных..."
        }

        do {
            let historicalData = try await healthKitManager.fetchHistoricalSleepData(days: 90)

            await MainActor.run {
                importProgress = "Сохранение \(historicalData.count) записей..."
            }

            var savedCount = 0
            for sleepData in historicalData {
                await saveSleepSession(from: sleepData)
                savedCount += 1
            }

            await MainActor.run {
                hasImportedHistoricalSleep = true
                isImportingHistory = false
                importProgress = ""
                print("✅ Imported \(savedCount) historical sleep sessions")
            }
        } catch {
            print("❌ Error importing historical data: \(error)")
            await MainActor.run {
                hasImportedHistoricalSleep = true // Don't retry on error
                isImportingHistory = false
                importProgress = ""
            }
        }
    }

    private func calculateScore(from sleepData: SleepData) -> Int {
        var score = 0.0

        // Duration (30%)
        let hours = sleepData.totalHours
        if hours >= 7 && hours <= 9 {
            score += 30
        } else if hours >= 6 && hours < 7 {
            score += 20
        } else if hours > 9 && hours <= 10 {
            score += 25
        } else {
            score += max(0, 30 - abs(hours - 8) * 5)
        }

        // Efficiency (30%)
        score += (sleepData.sleepEfficiency / 100) * 30

        // Deep + REM (25%)
        let deepRemRatio = sleepData.deepRemPercentage
        if deepRemRatio >= 35 && deepRemRatio <= 50 {
            score += 25
        } else {
            score += max(0, 25 - abs(deepRemRatio - 42.5) * 0.8)
        }

        // HRV (15%)
        if let hrv = sleepData.averageHRV {
            if hrv >= 50 { score += 15 }
            else if hrv >= 30 { score += 10 }
            else { score += 5 }
        } else {
            score += 7.5
        }

        return min(100, max(0, Int(score)))
    }

    private func requestPermission() {
        Task {
            do {
                try await healthKitManager.requestAuthorization()
                await loadData()
            } catch {
                print("HealthKit authorization error: \(error)")
            }
        }
    }

    @MainActor
    private func saveSleepSession(from sleepData: SleepData) async {
        let calendar = Calendar.current
        let sessionDate = calendar.startOfDay(for: sleepData.startDate)

        let existingSessions = sleepSessions.filter { session in
            calendar.startOfDay(for: session.startDate) == sessionDate
        }

        guard existingSessions.isEmpty else { return }

        let session = SleepSession.from(sleepData: sleepData)
        modelContext.insert(session)

        do {
            try modelContext.save()
        } catch {
            print("Error saving sleep session: \(error)")
        }
    }
}

// MARK: - Last Night Card

struct LastNightCard: View {
    let sleepData: SleepData
    let score: Int
    let session: SleepSession?

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Прошлая ночь")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))

                    Text(formattedDate)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                }

                Spacer()

                // Score Badge
                ScoreBadge(score: score)
            }

            // Main Stats
            HStack(spacing: 0) {
                // Duration
                StatBlock(
                    value: sleepData.formattedDuration,
                    label: "Длительность",
                    icon: "bed.double.fill",
                    color: durationColor
                )

                Divider()
                    .frame(height: 40)
                    .background(Color.white.opacity(0.1))

                // Efficiency
                StatBlock(
                    value: "\(Int(sleepData.sleepEfficiency))%",
                    label: "Эффективность",
                    icon: "chart.pie.fill",
                    color: efficiencyColor
                )

                if let avgHR = sleepData.averageHeartRate {
                    Divider()
                        .frame(height: 40)
                        .background(Color.white.opacity(0.1))

                    StatBlock(
                        value: "\(Int(avgHR))",
                        label: "Ср. пульс",
                        icon: "heart.fill",
                        color: .red
                    )
                }
            }

            // Sleep Phases Bar
            SleepPhasesCompact(sleepData: sleepData)

            // Details Button
            if let session = session {
                NavigationLink(destination: SleepSessionDetailView(session: session)) {
                    HStack {
                        Text("Подробнее")
                            .font(.system(size: 14, weight: .medium))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(.purple)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.purple.opacity(0.15))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.1), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMMM, EEEE"
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.string(from: sleepData.startDate)
    }

    private var durationColor: Color {
        let hours = sleepData.totalHours
        if hours >= 7 && hours <= 9 { return .green }
        else if hours >= 6 || hours <= 10 { return .orange }
        else { return .red }
    }

    private var efficiencyColor: Color {
        if sleepData.sleepEfficiency >= 85 { return .green }
        else if sleepData.sleepEfficiency >= 70 { return .orange }
        else { return .red }
    }
}

// MARK: - Score Badge

struct ScoreBadge: View {
    let score: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(scoreColor.opacity(0.3), lineWidth: 4)
                .frame(width: 56, height: 56)

            Circle()
                .trim(from: 0, to: CGFloat(score) / 100)
                .stroke(scoreColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .frame(width: 56, height: 56)
                .rotationEffect(.degrees(-90))

            VStack(spacing: 0) {
                Text("\(score)")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
        }
    }

    private var scoreColor: Color {
        if score >= 80 { return .green }
        else if score >= 60 { return .orange }
        else { return .red }
    }
}

// MARK: - Stat Block

struct StatBlock: View {
    let value: String
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundColor(color)

                Text(value)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
            }

            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Sleep Phases Compact

struct SleepPhasesCompact: View {
    let sleepData: SleepData

    private var total: TimeInterval {
        sleepData.totalDuration + sleepData.awakeDuration
    }

    var body: some View {
        VStack(spacing: 8) {
            // Bar
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    if deepPercent > 0 {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.indigo)
                            .frame(width: geometry.size.width * deepPercent)
                    }
                    if remPercent > 0 {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.cyan)
                            .frame(width: geometry.size.width * remPercent)
                    }
                    if corePercent > 0 {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.blue.opacity(0.6))
                            .frame(width: geometry.size.width * corePercent)
                    }
                    if awakePercent > 0 {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.orange.opacity(0.6))
                            .frame(width: geometry.size.width * awakePercent)
                    }
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())

            // Legend
            HStack(spacing: 16) {
                PhaseLabel(color: .indigo, label: "Глубокий", percent: deepPercent)
                PhaseLabel(color: .cyan, label: "REM", percent: remPercent)
                PhaseLabel(color: .blue.opacity(0.6), label: "Лёгкий", percent: corePercent)
            }
        }
    }

    private var deepPercent: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(sleepData.deepDuration / total)
    }

    private var remPercent: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(sleepData.remDuration / total)
    }

    private var corePercent: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(sleepData.coreDuration / total)
    }

    private var awakePercent: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(sleepData.awakeDuration / total)
    }
}

struct PhaseLabel: View {
    let color: Color
    let label: String
    let percent: CGFloat

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)

            Text("\(label) \(Int(percent * 100))%")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
    }
}

// MARK: - Mini Stat Card

struct MiniStatCard: View {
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
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Nav Card

struct NavCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.15))
                .cornerRadius(10)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Loading Card

struct LoadingCard: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .orange))
                .scaleEffect(1.2)

            Text("Загрузка данных...")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Importing Card

struct ImportingCard: View {
    let progress: String

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.orange.opacity(0.2), lineWidth: 4)
                    .frame(width: 60, height: 60)

                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .orange))
                    .scaleEffect(1.5)
            }

            Text("Импорт данных о сне")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white)

            Text(progress)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.5))

            Text("Загружаем данные из HealthKit за последние 90 дней")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - No Data Card

struct NoDataCard: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "moon.zzz")
                .font(.system(size: 40))
                .foregroundColor(.white.opacity(0.3))

            Text("Нет данных о сне")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            Text("Носите Apple Watch ночью для отслеживания сна")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Permission Card

struct PermissionCard: View {
    let onRequest: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.text.square.fill")
                .font(.system(size: 40))
                .foregroundColor(.red)

            Text("Разрешите доступ к здоровью")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white)

            Text("Для анализа сна нужен доступ к данным Apple Health")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)

            Button(action: onRequest) {
                Text("Разрешить")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.orange)
                    .cornerRadius(12)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
        )
    }
}

#Preview {
    StatisticsView()
        .environment(HealthKitManager())
}
