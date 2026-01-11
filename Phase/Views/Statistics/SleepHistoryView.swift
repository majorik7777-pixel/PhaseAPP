import SwiftUI
import SwiftData
import PhaseShared

/// View displaying sleep session history
struct SleepHistoryView: View {
    @Query(sort: \SleepSession.startDate, order: .reverse) private var sessions: [SleepSession]

    @State private var selectedPeriod: HistoryPeriod = .week
    @State private var showingExportSheet = false
    @State private var exportURL: URL?

    private var filteredSessions: [SleepSession] {
        let calendar = Calendar.current
        let now = Date()

        switch selectedPeriod {
        case .week:
            let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!
            return sessions.filter { $0.startDate >= weekAgo }
        case .month:
            let monthAgo = calendar.date(byAdding: .month, value: -1, to: now)!
            return sessions.filter { $0.startDate >= monthAgo }
        case .all:
            return sessions
        }
    }

    private var averageScore: Int {
        let scores = filteredSessions.compactMap { $0.sleepScore }
        guard !scores.isEmpty else { return 0 }
        return scores.reduce(0, +) / scores.count
    }

    private var averageDuration: TimeInterval {
        guard !filteredSessions.isEmpty else { return 0 }
        return filteredSessions.reduce(0) { $0 + $1.totalDuration } / Double(filteredSessions.count)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Period selector
                Picker("Период", selection: $selectedPeriod) {
                    ForEach(HistoryPeriod.allCases) { period in
                        Text(period.displayName).tag(period)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                // Summary stats
                HStack(spacing: 12) {
                    StatBox(
                        icon: "moon.zzz.fill",
                        value: "\(filteredSessions.count)",
                        label: "Ночей"
                    )

                    StatBox(
                        icon: "star.fill",
                        value: "\(averageScore)",
                        label: "Ср. балл"
                    )

                    StatBox(
                        icon: "clock.fill",
                        value: formatDuration(averageDuration),
                        label: "Ср. длит."
                    )
                }
                .padding(.horizontal, 16)

                // Sessions list
                if filteredSessions.isEmpty {
                    EmptyHistoryView()
                        .padding(.top, 40)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredSessions) { session in
                            NavigationLink {
                                SleepSessionDetailView(session: session)
                            } label: {
                                SessionRow(session: session)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            .padding(.top, 8)
        }
        .background(Color.black)
        .navigationTitle("История сна")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    exportData()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16))
                        .foregroundColor(.orange)
                }
            }
        }
        .sheet(isPresented: $showingExportSheet) {
            if let url = exportURL {
                ShareSheet(items: [url])
            }
        }
    }

    // MARK: - Export

    private func exportData() {
        let csv = generateCSV(sessions: filteredSessions)

        let fileName = "sleep_data_\(selectedPeriod.rawValue)_\(Date().formatted(.dateTime.year().month().day())).csv"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        do {
            try csv.write(to: tempURL, atomically: true, encoding: .utf8)
            exportURL = tempURL
            showingExportSheet = true
        } catch {
            print("Export error: \(error)")
        }
    }

    private func generateCSV(sessions: [SleepSession]) -> String {
        var csv = "Дата,Начало,Конец,Длительность (мин),Глубокий сон (мин),REM (мин),Лёгкий сон (мин),Бодрствование (мин),Ср. пульс,HRV,Эффективность (%),Балл\n"

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"

        for session in sessions {
            let date = dateFormatter.string(from: session.startDate)
            let start = timeFormatter.string(from: session.startDate)
            let end = timeFormatter.string(from: session.endDate)
            let duration = Int(session.totalDuration / 60)
            let deep = Int(session.deepDuration / 60)
            let rem = Int(session.remDuration / 60)
            let core = Int(session.coreDuration / 60)
            let awake = Int(session.awakeDuration / 60)
            let hr = session.averageHeartRate.map { String(format: "%.0f", $0) } ?? ""
            let hrv = session.averageHRV.map { String(format: "%.0f", $0) } ?? ""
            let efficiency = String(format: "%.0f", session.sleepEfficiency)
            let score = session.sleepScore ?? 0

            csv += "\(date),\(start),\(end),\(duration),\(deep),\(rem),\(core),\(awake),\(hr),\(hrv),\(efficiency),\(score)\n"
        }

        return csv
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration / 3600)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)
        return "\(hours)ч \(minutes)м"
    }
}

// MARK: - History Period

enum HistoryPeriod: String, CaseIterable, Identifiable {
    case week
    case month
    case all

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .week: return "Неделя"
        case .month: return "Месяц"
        case .all: return "Все"
        }
    }
}

// MARK: - Stat Box

struct StatBox: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.orange)

            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.08))
        )
    }
}

// MARK: - Session Row

struct SessionRow: View {
    let session: SleepSession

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
        HStack(spacing: 12) {
            // Date
            VStack(alignment: .leading, spacing: 2) {
                Text(formattedDate)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

                Text(formattedTime)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            // Duration
            VStack(alignment: .trailing, spacing: 2) {
                Text(formattedDuration)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

                // Sleep stages mini bar
                SleepStagesMiniBar(session: session)
            }

            // Score
            ZStack {
                Circle()
                    .fill(scoreColor.opacity(0.2))

                Text("\(score)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(scoreColor)
            }
            .frame(width: 40, height: 40)

            // Chevron indicator
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.05))
        )
    }

    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        formatter.locale = Locale(identifier: "ru_RU")
        return formatter.string(from: session.startDate)
    }

    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"

        let start = formatter.string(from: session.startDate)
        let end = formatter.string(from: session.endDate)
        return "\(start) – \(end)"
    }

    private var formattedDuration: String {
        let hours = Int(session.totalDuration / 3600)
        let minutes = Int((session.totalDuration.truncatingRemainder(dividingBy: 3600)) / 60)
        return "\(hours)ч \(minutes)м"
    }
}

// MARK: - Sleep Stages Mini Bar

struct SleepStagesMiniBar: View {
    let session: SleepSession

    private var total: TimeInterval {
        session.totalDuration
    }

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 1) {
                // Deep
                Rectangle()
                    .fill(Color.purple)
                    .frame(width: geometry.size.width * CGFloat(session.deepDuration / total))

                // REM
                Rectangle()
                    .fill(Color.cyan)
                    .frame(width: geometry.size.width * CGFloat(session.remDuration / total))

                // Core/Light
                Rectangle()
                    .fill(Color.blue)
                    .frame(width: geometry.size.width * CGFloat(session.coreDuration / total))

                // Awake
                if session.awakeDuration > 0 {
                    Rectangle()
                        .fill(Color.orange.opacity(0.5))
                        .frame(width: geometry.size.width * CGFloat(session.awakeDuration / total))
                }
            }
        }
        .frame(width: 80, height: 6)
        .cornerRadius(3)
    }
}

// MARK: - Empty History View

struct EmptyHistoryView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "moon.stars")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.2))

            Text("Нет записей о сне")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            Text("Носите Apple Watch ночью,\nчтобы отслеживать сон")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    NavigationStack {
        SleepHistoryView()
    }
    .modelContainer(for: [SleepSession.self], inMemory: true)
}
