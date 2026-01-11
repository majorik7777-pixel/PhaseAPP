import SwiftUI
import SwiftData
import PhaseShared

/// Card displaying Sleep Score with breakdown
struct SleepScoreCardView: View {
    let session: SleepSession?
    let consistencyScore: Int?

    @State private var isExpanded = false

    private var score: Int {
        guard let session = session else { return 0 }
        return SleepScoreCalculator.shared.calculateQuickScore(
            session: session,
            hrvBaseline: HRVBaselineManager.shared.currentBaseline
        )
    }

    private var scoreDescription: ScoreDescription {
        SleepScoreCalculator.shared.getScoreDescription(score)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Main score display
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 16) {
                    // Score circle
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.1), lineWidth: 8)

                        Circle()
                            .trim(from: 0, to: CGFloat(score) / 100)
                            .stroke(scoreColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.easeOut(duration: 0.8), value: score)

                        VStack(spacing: 2) {
                            Text("\(score)")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .contentTransition(.numericText())

                            Text("баллов")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }
                    .frame(width: 80, height: 80)

                    // Score info
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(scoreDescription.emoji)
                                .font(.system(size: 20))

                            Text(scoreDescription.label)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        Text(scoreDescription.message)
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.6))
                            .lineLimit(2)

                        if session != nil {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .medium))
                                    .rotationEffect(.degrees(isExpanded ? 180 : 0))

                                Text(isExpanded ? "Скрыть" : "Подробнее")
                                    .font(.system(size: 11))
                            }
                            .foregroundColor(.orange)
                            .padding(.top, 4)
                        }
                    }

                    Spacer()
                }
                .padding(16)
            }
            .buttonStyle(.plain)

            // Expanded breakdown
            if isExpanded, let session = session {
                ScoreBreakdownView(session: session, consistencyScore: consistencyScore)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
        )
    }

    private var scoreColor: Color {
        switch score {
        case 80...100: return .green
        case 60..<80: return .orange
        default: return .red
        }
    }
}

// MARK: - Score Breakdown View

struct ScoreBreakdownView: View {
    let session: SleepSession
    let consistencyScore: Int?

    private var breakdown: ScoreBreakdown {
        SleepScoreCalculator.shared.getScoreBreakdown(
            session: session,
            hrvBaseline: HRVBaselineManager.shared.currentBaseline,
            consistencyScore: consistencyScore.map { Double($0) }
        )
    }

    var body: some View {
        VStack(spacing: 12) {
            Divider()
                .background(Color.white.opacity(0.1))

            // Component bars
            BreakdownBarRow(
                icon: "heart.fill",
                label: "HRV",
                score: breakdown.hrvScore,
                weight: breakdown.hrvWeight,
                color: .red
            )

            BreakdownBarRow(
                icon: "clock.fill",
                label: "Длительность",
                score: breakdown.durationScore,
                weight: breakdown.durationWeight,
                color: .blue
            )

            BreakdownBarRow(
                icon: "moon.zzz.fill",
                label: "Глубокий сон",
                score: breakdown.deepRemScore,
                weight: breakdown.deepRemWeight,
                color: .purple
            )

            BreakdownBarRow(
                icon: "calendar",
                label: "Регулярность",
                score: breakdown.consistencyScore,
                weight: breakdown.consistencyWeight,
                color: .green
            )

            // Improvement suggestion
            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.yellow)

                Text("Улучшите: \(breakdown.weakestComponent)")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.6))

                Spacer()
            }
            .padding(.top, 4)
        }
    }
}

struct BreakdownBarRow: View {
    let icon: String
    let label: String
    let score: Int
    let weight: Int
    let color: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(color)
                .frame(width: 16)

            Text(label)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 80, alignment: .leading)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.1))

                    RoundedRectangle(cornerRadius: 3)
                        .fill(color)
                        .frame(width: geometry.size.width * CGFloat(score) / 100)
                }
            }
            .frame(height: 6)

            Text("\(score)")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 24, alignment: .trailing)

            Text("(\(weight)%)")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.4))
                .frame(width: 28, alignment: .trailing)
        }
    }
}

// MARK: - Empty State

struct SleepScoreEmptyView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.zzz")
                .font(.system(size: 32))
                .foregroundColor(.white.opacity(0.3))

            Text("Нет данных о сне")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            Text("Носите Apple Watch ночью для отслеживания сна")
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }
}

#Preview {
    VStack(spacing: 16) {
        SleepScoreCardView(
            session: SleepSession(
                startDate: Date().addingTimeInterval(-8 * 3600),
                endDate: Date(),
                totalDuration: 8 * 3600,
                remDuration: 1.5 * 3600,
                deepDuration: 2 * 3600,
                coreDuration: 4 * 3600,
                awakeDuration: 0.5 * 3600,
                averageHRV: 45
            ),
            consistencyScore: 78
        )

        SleepScoreEmptyView()
    }
    .padding()
    .background(Color.black)
}
