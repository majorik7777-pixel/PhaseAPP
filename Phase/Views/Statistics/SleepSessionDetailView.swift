import SwiftUI
import SwiftData
import PhaseShared

/// Detailed view for a single sleep session with hypnogram and charts
struct SleepSessionDetailView: View {
    let session: SleepSession

    @State private var sessionDetails: SleepSessionDetails?
    @State private var isLoading = true
    @State private var errorMessage: String?

    private var score: Int {
        session.sleepScore ?? SleepScoreCalculator.shared.calculateQuickScore(
            session: session,
            hrvBaseline: HRVBaselineManager.shared.currentBaseline
        )
    }

    private var scoreColor: Color {
        switch score {
        case 80...100: return .green
        case 60..<80: return .orange
        default: return .red
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Header card with score and summary
                SessionHeaderCard(session: session, score: score, scoreColor: scoreColor)

                // Sleep stages breakdown
                SleepStagesCard(session: session)

                if isLoading {
                    LoadingChartsView()
                } else if let details = sessionDetails, !details.isEmpty {
                    // Hypnogram
                    if !details.sleepStages.isEmpty {
                        HypnogramView(
                            segments: details.sleepStages,
                            startDate: session.startDate,
                            endDate: session.endDate
                        )
                    }

                    // Heart Rate Chart
                    if !details.heartRateSamples.isEmpty {
                        HeartRateChartView(
                            samples: details.heartRateSamples,
                            startDate: session.startDate,
                            endDate: session.endDate
                        )
                    }

                    // HRV Chart
                    if !details.hrvSamples.isEmpty {
                        HRVChartView(
                            samples: details.hrvSamples,
                            startDate: session.startDate,
                            endDate: session.endDate,
                            baseline: HRVBaselineManager.shared.currentBaseline
                        )
                    }
                } else if let error = errorMessage {
                    ErrorView(message: error)
                } else {
                    NoDetailedDataView()
                }

                // Notes section
                if let notes = session.notes, !notes.isEmpty {
                    NotesCard(notes: notes)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Color.black)
        .navigationTitle(session.formattedDate)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadSessionDetails()
        }
    }

    private func loadSessionDetails() async {
        isLoading = true
        errorMessage = nil

        do {
            sessionDetails = try await SleepDetailProvider.shared.fetchSessionDetails(
                from: session.startDate,
                to: session.endDate
            )
        } catch {
            errorMessage = "Не удалось загрузить детали: \(error.localizedDescription)"
        }

        isLoading = false
    }
}

// MARK: - Session Header Card

struct SessionHeaderCard: View {
    let session: SleepSession
    let score: Int
    let scoreColor: Color

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                // Score circle
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.1), lineWidth: 6)

                    Circle()
                        .trim(from: 0, to: CGFloat(score) / 100)
                        .stroke(scoreColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))

                    VStack(spacing: 0) {
                        Text("\(score)")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(.white)

                        Text("баллов")
                            .font(.system(size: 9))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
                .frame(width: 70, height: 70)

                VStack(alignment: .leading, spacing: 6) {
                    Text(session.dayOfWeek)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)

                    Text(formattedTimeRange)
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.6))

                    HStack(spacing: 4) {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.blue)

                        Text(session.formattedDuration)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                    }
                }

                Spacer()
            }

            // Quick stats
            HStack(spacing: 0) {
                QuickStatItem(
                    icon: "bed.double.fill",
                    value: formattedEfficiency,
                    label: "Эффективность"
                )

                if let avgHR = session.averageHeartRate {
                    QuickStatItem(
                        icon: "heart.fill",
                        value: "\(Int(avgHR))",
                        label: "Ср. пульс"
                    )
                }

                if let avgHRV = session.averageHRV {
                    QuickStatItem(
                        icon: "waveform.path.ecg",
                        value: "\(Int(avgHRV)) мс",
                        label: "Ср. HRV"
                    )
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
        )
    }

    private var formattedTimeRange: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let start = formatter.string(from: session.startDate)
        let end = formatter.string(from: session.endDate)
        return "\(start) – \(end)"
    }

    private var formattedEfficiency: String {
        "\(Int(session.sleepEfficiency))%"
    }
}

struct QuickStatItem: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))

                Text(value)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
            }

            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Sleep Stages Card

struct SleepStagesCard: View {
    let session: SleepSession

    private var total: TimeInterval {
        session.totalDuration
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.blue)

                Text("Фазы сна")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()
            }

            // Stages bar
            GeometryReader { geometry in
                let availableWidth = geometry.size.width - 6 // Account for spacing (2px * 3 gaps max)
                HStack(spacing: 2) {
                    // Deep
                    if session.deepDuration > 0 {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.purple)
                            .frame(width: max(4, availableWidth * CGFloat(session.deepDuration / total)))
                    }

                    // REM
                    if session.remDuration > 0 {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.cyan)
                            .frame(width: max(4, availableWidth * CGFloat(session.remDuration / total)))
                    }

                    // Core
                    if session.coreDuration > 0 {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.blue)
                            .frame(width: max(4, availableWidth * CGFloat(session.coreDuration / total)))
                    }

                    // Awake
                    if session.awakeDuration > 0 {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.orange.opacity(0.6))
                            .frame(width: max(4, availableWidth * CGFloat(session.awakeDuration / total)))
                    }
                }
            }
            .frame(height: 12)
            .clipShape(RoundedRectangle(cornerRadius: 4))

            // Stage details
            VStack(spacing: 8) {
                StageDetailRow(color: .purple, label: "Глубокий сон", duration: session.deepDuration, percentage: session.deepDuration / total)
                StageDetailRow(color: .cyan, label: "REM", duration: session.remDuration, percentage: session.remDuration / total)
                StageDetailRow(color: .blue, label: "Лёгкий сон", duration: session.coreDuration, percentage: session.coreDuration / total)
                if session.awakeDuration > 0 {
                    StageDetailRow(color: .orange.opacity(0.6), label: "Бодрствование", duration: session.awakeDuration, percentage: session.awakeDuration / total)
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

struct StageDetailRow: View {
    let color: Color
    let label: String
    let duration: TimeInterval
    let percentage: Double

    var body: some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            Text(label)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.7))

            Spacer()

            Text(formatDuration(duration))
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white)

            Text("(\(Int(percentage * 100))%)")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
                .frame(width: 40, alignment: .trailing)
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration / 3600)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)
        if hours > 0 {
            return "\(hours)ч \(minutes)м"
        }
        return "\(minutes)м"
    }
}

// MARK: - Notes Card

struct NotesCard: View {
    let notes: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "note.text")
                    .font(.system(size: 14))
                    .foregroundColor(.yellow)

                Text("Заметки")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()
            }

            Text(notes)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.7))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
        )
    }
}

// MARK: - Loading View

struct LoadingChartsView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .white))

            Text("Загрузка детальных данных...")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
}

// MARK: - Error View

struct ErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 32))
                .foregroundColor(.orange)

            Text(message)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
}

// MARK: - No Detailed Data View

struct NoDetailedDataView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 32))
                .foregroundColor(.white.opacity(0.3))

            Text("Детальные данные недоступны")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(0.6))

            Text("Для просмотра графиков необходимо\nразрешение на доступ к HealthKit")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        SleepSessionDetailView(
            session: SleepSession(
                startDate: Date().addingTimeInterval(-8 * 3600),
                endDate: Date(),
                totalDuration: 7.5 * 3600,
                remDuration: 1.5 * 3600,
                deepDuration: 1.8 * 3600,
                coreDuration: 4 * 3600,
                awakeDuration: 0.2 * 3600,
                averageHeartRate: 58,
                minHeartRate: 48,
                maxHeartRate: 72,
                averageHRV: 42,
                sleepEfficiency: 94,
                sleepScore: 78
            )
        )
    }
}
