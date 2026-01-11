import SwiftUI
import Charts
import PhaseShared

/// Hypnogram view displaying sleep stages over time using Swift Charts
struct HypnogramView: View {
    let segments: [SleepStageSegment]
    let startDate: Date
    let endDate: Date

    @State private var selectedSegment: SleepStageSegment?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Image(systemName: "waveform.path")
                    .font(.system(size: 16))
                    .foregroundColor(.purple)

                Text("Гипнограмма")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()

                if !segments.isEmpty {
                    Text(totalSleepFormatted)
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            if segments.isEmpty {
                EmptyChartView(message: "Нет данных о фазах сна")
            } else {
                // Stage Summary Cards
                stageSummaryRow

                // Chart
                chartView

                // Legend
                legendRow

                // Selected segment info
                if let selected = selectedSegment {
                    selectedSegmentView(selected)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.06))
        )
    }

    // MARK: - Stage Summary Row

    private var stageSummaryRow: some View {
        HStack(spacing: 8) {
            StageSummaryCard(
                stage: "Глубокий",
                duration: deepDuration,
                percent: deepPercent,
                color: .indigo
            )

            StageSummaryCard(
                stage: "REM",
                duration: remDuration,
                percent: remPercent,
                color: .cyan
            )

            StageSummaryCard(
                stage: "Лёгкий",
                duration: coreDuration,
                percent: corePercent,
                color: .blue.opacity(0.7)
            )
        }
    }

    // MARK: - Chart View

    private var chartView: some View {
        Chart {
            // Draw bars for each segment
            ForEach(segments) { segment in
                BarMark(
                    xStart: .value("Start", segment.startDate),
                    xEnd: .value("End", segment.endDate),
                    y: .value("Stage", stageLabel(segment.stage))
                )
                .foregroundStyle(colorForStage(segment.stage))
                .cornerRadius(2)
            }

            // Draw connecting lines between segments (Apple Health style)
            ForEach(connectorLines) { connector in
                LineMark(
                    x: .value("Time", connector.date),
                    y: .value("Stage", connector.stage)
                )
                .foregroundStyle(.white.opacity(0.4))
                .lineStyle(StrokeStyle(lineWidth: 1))
            }

            // Selection indicator
            if let selected = selectedSegment {
                RuleMark(x: .value("Selected", selected.startDate))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 2)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color.white.opacity(0.1))
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(formatTime(date))
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: ["Бодр.", "REM", "Лёгкий", "Глубокий"]) { value in
                AxisValueLabel {
                    if let label = value.as(String.self) {
                        Text(label)
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
        }
        .chartXScale(domain: startDate...endDate)
        .chartYScale(domain: ["Бодр.", "REM", "Лёгкий", "Глубокий"])
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let location = value.location
                                if let date = proxy.value(atX: location.x, as: Date.self) {
                                    selectedSegment = findSegment(at: date)
                                }
                            }
                            .onEnded { _ in
                                selectedSegment = nil
                            }
                    )
            }
        }
        .frame(height: 160)
    }

    // MARK: - Legend Row

    private var legendRow: some View {
        HStack(spacing: 16) {
            LegendItem(color: .indigo, label: "Глубокий")
            LegendItem(color: .cyan, label: "REM")
            LegendItem(color: .blue.opacity(0.7), label: "Лёгкий")
            LegendItem(color: .orange, label: "Бодрств.")
        }
    }

    // MARK: - Selected Segment View

    private func selectedSegmentView(_ segment: SleepStageSegment) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(colorForStage(segment.stage))
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(segment.stage.displayName)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

                Text("\(formatTime(segment.startDate)) – \(formatTime(segment.endDate))")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }

            Spacer()

            Text(formatDuration(segment.duration))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.05))
        )
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    // MARK: - Connector Lines (Apple Health style)

    /// Generate connector points for drawing vertical lines between sleep stages
    private var connectorLines: [ConnectorPoint] {
        guard segments.count > 1 else { return [] }

        var points: [ConnectorPoint] = []
        let sortedSegments = segments.sorted { $0.startDate < $1.startDate }

        for i in 0..<(sortedSegments.count - 1) {
            let current = sortedSegments[i]
            let next = sortedSegments[i + 1]

            // Only add connector if stages are different
            if current.stage != next.stage {
                let transitionDate = current.endDate

                // Add two points at the same X to create vertical line
                points.append(ConnectorPoint(
                    id: "\(i)_from",
                    date: transitionDate,
                    stage: stageLabel(current.stage)
                ))
                points.append(ConnectorPoint(
                    id: "\(i)_to",
                    date: transitionDate,
                    stage: stageLabel(next.stage)
                ))
            }
        }

        return points
    }

    // MARK: - Computed Properties

    private var totalSleepFormatted: String {
        let total = segments.reduce(0) { $0 + $1.duration }
        return formatDuration(total)
    }

    private var deepDuration: TimeInterval {
        segments.filter { $0.stage == .asleepDeep }.reduce(0) { $0 + $1.duration }
    }

    private var remDuration: TimeInterval {
        segments.filter { $0.stage == .asleepREM }.reduce(0) { $0 + $1.duration }
    }

    private var coreDuration: TimeInterval {
        segments.filter { $0.stage == .asleepCore || $0.stage == .asleepUnspecified }.reduce(0) { $0 + $1.duration }
    }

    private var totalDuration: TimeInterval {
        segments.reduce(0) { $0 + $1.duration }
    }

    private var deepPercent: Int {
        guard totalDuration > 0 else { return 0 }
        return Int((deepDuration / totalDuration) * 100)
    }

    private var remPercent: Int {
        guard totalDuration > 0 else { return 0 }
        return Int((remDuration / totalDuration) * 100)
    }

    private var corePercent: Int {
        guard totalDuration > 0 else { return 0 }
        return Int((coreDuration / totalDuration) * 100)
    }

    // MARK: - Helpers

    private func colorForStage(_ stage: SleepStageType) -> Color {
        switch stage {
        case .awake, .inBed:
            return .orange
        case .asleepREM:
            return .cyan
        case .asleepCore, .asleepUnspecified:
            return .blue.opacity(0.7)
        case .asleepDeep:
            return .indigo
        }
    }

    private func stageLabel(_ stage: SleepStageType) -> String {
        switch stage {
        case .awake, .inBed:
            return "Бодр."
        case .asleepREM:
            return "REM"
        case .asleepCore, .asleepUnspecified:
            return "Лёгкий"
        case .asleepDeep:
            return "Глубокий"
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration / 60)
        if minutes >= 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "\(hours)ч \(mins)м"
        }
        return "\(minutes)м"
    }

    private func findSegment(at date: Date) -> SleepStageSegment? {
        segments.first { segment in
            date >= segment.startDate && date <= segment.endDate
        }
    }
}

// MARK: - Stage Summary Card

struct StageSummaryCard: View {
    let stage: String
    let duration: TimeInterval
    let percent: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(formatDuration(duration))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            Text("\(stage) \(percent)%")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(color.opacity(0.15))
        )
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration / 60)
        if minutes >= 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "\(hours)ч \(mins)м"
        }
        return "\(minutes)м"
    }
}

// MARK: - Legend

struct LegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 12, height: 8)

            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.6))
        }
    }
}

// MARK: - Empty Chart View

struct EmptyChartView: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 28))
                .foregroundColor(.white.opacity(0.2))

            Text(message)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 120)
    }
}

// MARK: - Connector Point for Hypnogram Lines

struct ConnectorPoint: Identifiable {
    let id: String
    let date: Date
    let stage: String
}

// MARK: - Preview

struct HypnogramView_Previews: PreviewProvider {
    static var previews: some View {
        let now = Date()
        let samples: [SleepStageSegment] = [
            SleepStageSegment(startDate: now.addingTimeInterval(-8 * 3600), endDate: now.addingTimeInterval(-7.5 * 3600), stage: .asleepCore),
            SleepStageSegment(startDate: now.addingTimeInterval(-7.5 * 3600), endDate: now.addingTimeInterval(-7 * 3600), stage: .asleepDeep),
            SleepStageSegment(startDate: now.addingTimeInterval(-7 * 3600), endDate: now.addingTimeInterval(-6.5 * 3600), stage: .asleepREM),
            SleepStageSegment(startDate: now.addingTimeInterval(-6.5 * 3600), endDate: now.addingTimeInterval(-5.5 * 3600), stage: .asleepCore),
            SleepStageSegment(startDate: now.addingTimeInterval(-5.5 * 3600), endDate: now.addingTimeInterval(-5 * 3600), stage: .asleepDeep),
            SleepStageSegment(startDate: now.addingTimeInterval(-5 * 3600), endDate: now.addingTimeInterval(-4.5 * 3600), stage: .asleepREM),
            SleepStageSegment(startDate: now.addingTimeInterval(-4.5 * 3600), endDate: now.addingTimeInterval(-4 * 3600), stage: .awake),
            SleepStageSegment(startDate: now.addingTimeInterval(-4 * 3600), endDate: now.addingTimeInterval(-3 * 3600), stage: .asleepCore),
            SleepStageSegment(startDate: now.addingTimeInterval(-3 * 3600), endDate: now.addingTimeInterval(-2 * 3600), stage: .asleepDeep),
            SleepStageSegment(startDate: now.addingTimeInterval(-2 * 3600), endDate: now.addingTimeInterval(-1 * 3600), stage: .asleepREM),
            SleepStageSegment(startDate: now.addingTimeInterval(-1 * 3600), endDate: now, stage: .asleepCore)
        ]

        HypnogramView(
            segments: samples,
            startDate: now.addingTimeInterval(-8 * 3600),
            endDate: now
        )
        .padding()
        .background(Color.black)
    }
}
