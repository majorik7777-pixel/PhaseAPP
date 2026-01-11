import SwiftUI
import SwiftData
import PhaseShared

/// View displaying sleep insights and recommendations
struct InsightsView: View {
    @Query(sort: \SleepSession.startDate, order: .reverse) private var sessions: [SleepSession]
    @Query(sort: \SleepSurvey.createdAt, order: .reverse) private var surveys: [SleepSurvey]

    @State private var insights: [SleepInsight] = []
    @State private var tips: [SleepTip] = []
    @State private var consistencyScore: Int?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Consistency Score Card
                ConsistencyScoreCard(sessions: Array(sessions.prefix(30)))

                // Insights Section
                if !insights.isEmpty {
                    InsightsSection(insights: insights)
                }

                // Tips Section
                if !tips.isEmpty {
                    TipsSection(tips: tips)
                }

                // HRV Baseline Status
                HRVBaselineCard()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .background(Color.black)
        .navigationTitle("Инсайты")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadInsights()
        }
    }

    private func loadInsights() {
        let recentSessions = Array(sessions.prefix(30))
        let recentSurveys = Array(surveys.prefix(30))

        // Calculate consistency
        let consistencyResult = SleepConsistencyCalculator.shared.calculateConsistencyScore(sessions: recentSessions)
        consistencyScore = consistencyResult.score

        // Generate insights
        insights = SleepInsightsEngine.shared.generateInsights(
            sessions: recentSessions,
            surveys: recentSurveys,
            consistencyScore: consistencyScore
        )

        // Get tips
        tips = SleepInsightsEngine.shared.getPersonalizedTips(
            sessions: recentSessions,
            surveys: recentSurveys
        )
    }
}

// MARK: - Consistency Score Card

struct ConsistencyScoreCard: View {
    let sessions: [SleepSession]

    private var result: ConsistencyResult {
        SleepConsistencyCalculator.shared.calculateConsistencyScore(sessions: sessions)
    }

    private var description: ConsistencyDescription? {
        guard let score = result.score else { return nil }
        return SleepConsistencyCalculator.shared.getConsistencyDescription(score)
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 16))
                    .foregroundColor(.green)

                Text("Регулярность сна")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()
            }

            if let score = result.score, let desc = description {
                HStack(spacing: 16) {
                    // Score circle
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.1), lineWidth: 6)

                        Circle()
                            .trim(from: 0, to: CGFloat(score) / 100)
                            .stroke(Color.green, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                            .rotationEffect(.degrees(-90))

                        Text("\(score)")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    .frame(width: 60, height: 60)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Text(desc.emoji)
                            Text(desc.label)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.white)
                        }

                        Text(desc.message)
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.6))
                    }

                    Spacer()
                }

                // Breakdown
                if case .calculated(let breakdown) = result.status {
                    VStack(spacing: 8) {
                        Divider()
                            .background(Color.white.opacity(0.1))

                        HStack(spacing: 0) {
                            ConsistencyMetric(label: "Отход", score: breakdown.bedtimeScore)
                            ConsistencyMetric(label: "Подъём", score: breakdown.wakeTimeScore)
                            ConsistencyMetric(label: "Длит.", score: breakdown.durationScore)
                            ConsistencyMetric(label: "7+ ч", score: breakdown.sufficientSleepScore)
                        }
                    }
                }
            } else if case .insufficientData(let needed) = result.status {
                HStack {
                    Image(systemName: "hourglass")
                        .foregroundColor(.orange)

                    Text("Нужно ещё \(needed) ночей данных")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.6))

                    Spacer()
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

struct ConsistencyMetric: View {
    let label: String
    let score: Int

    var body: some View {
        VStack(spacing: 4) {
            Text("\(score)")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(scoreColor)

            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }

    private var scoreColor: Color {
        switch score {
        case 80...100: return .green
        case 60..<80: return .orange
        default: return .red
        }
    }
}

// MARK: - Insights Section

struct InsightsSection: View {
    let insights: [SleepInsight]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ИНСАЙТЫ")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 4)

            VStack(spacing: 8) {
                ForEach(insights) { insight in
                    InsightRow(insight: insight)
                }
            }
        }
    }
}

struct InsightRow: View {
    let insight: SleepInsight

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: insight.icon)
                .font(.system(size: 16))
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
                .background(iconColor.opacity(0.15))
                .cornerRadius(8)

            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

                Text(insight.message)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.6))
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
        )
    }

    private var iconColor: Color {
        switch insight.type {
        case .pattern: return .purple
        case .trend: return .blue
        case .recommendation: return .orange
        case .habit: return .green
        case .achievement: return .yellow
        case .summary: return .cyan
        case .tip: return .white
        }
    }
}

// MARK: - Tips Section

struct TipsSection: View {
    let tips: [SleepTip]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("СОВЕТЫ")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(tips) { tip in
                        TipCard(tip: tip)
                    }
                }
            }
        }
    }
}

struct TipCard: View {
    let tip: SleepTip

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: tip.icon)
                .font(.system(size: 20))
                .foregroundColor(.orange)

            Text(tip.title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)

            Text(tip.description)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(3)
        }
        .frame(width: 140, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.08))
        )
    }
}

// MARK: - HRV Baseline Card

struct HRVBaselineCard: View {
    private var status: BaselineStatus {
        HRVBaselineManager.shared.getBaselineStatus()
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.red)

                Text("HRV Базовый уровень")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()
            }

            HStack {
                switch status {
                case .needsCalibration:
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Требуется калибровка")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))

                case .calibrating(let progress, let days):
                    ProgressView(value: progress)
                        .tint(.orange)
                        .frame(width: 60)

                    Text("Калибровка: ещё \(days) дн.")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))

                case .calibrated(let baseline):
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("Базовый HRV: \(Int(baseline)) мс")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.7))
                }

                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
}

#Preview {
    NavigationStack {
        InsightsView()
    }
    .modelContainer(for: [SleepSession.self, SleepSurvey.self], inMemory: true)
}
