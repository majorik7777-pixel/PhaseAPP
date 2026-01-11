import SwiftUI
import Charts
import PhaseShared

/// Heart rate chart view displaying heart rate over time during sleep
struct HeartRateChartView: View {
    let samples: [HeartRateSample]
    let startDate: Date
    let endDate: Date

    @State private var selectedSample: HeartRateSample?

    private var minHR: Double {
        samples.map(\.value).min() ?? 0
    }

    private var maxHR: Double {
        samples.map(\.value).max() ?? 100
    }

    private var avgHR: Double {
        guard !samples.isEmpty else { return 0 }
        return samples.map(\.value).reduce(0, +) / Double(samples.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: "heart.fill")
                    .font(.system(size: 14))
                    .foregroundColor(.red)

                Text("Пульс во время сна")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()

                if !samples.isEmpty {
                    Text("Ср. \(Int(avgHR)) уд/мин")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            if samples.isEmpty {
                EmptyChartView(message: "Нет данных о пульсе")
            } else {
                // Stats row
                HStack(spacing: 16) {
                    HeartRateStatItem(label: "Мин", value: Int(minHR), color: .green)
                    HeartRateStatItem(label: "Ср", value: Int(avgHR), color: .white)
                    HeartRateStatItem(label: "Макс", value: Int(maxHR), color: .orange)
                }

                // Chart
                Chart {
                    // Area gradient
                    ForEach(samples) { sample in
                        AreaMark(
                            x: .value("Time", sample.date),
                            y: .value("HR", sample.value)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.red.opacity(0.3), .red.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)
                    }

                    // Line
                    ForEach(samples) { sample in
                        LineMark(
                            x: .value("Time", sample.date),
                            y: .value("HR", sample.value)
                        )
                        .foregroundStyle(.red)
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }

                    // Average line
                    RuleMark(y: .value("Average", avgHR))
                        .foregroundStyle(.white.opacity(0.3))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                    // Selection indicator
                    if let selected = selectedSample {
                        PointMark(
                            x: .value("Time", selected.date),
                            y: .value("HR", selected.value)
                        )
                        .foregroundStyle(.white)
                        .symbolSize(100)

                        RuleMark(x: .value("Selected", selected.date))
                            .foregroundStyle(.white.opacity(0.3))
                            .lineStyle(StrokeStyle(lineWidth: 1))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .hour, count: 2)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.white.opacity(0.1))
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(formatTime(date))
                                    .font(.system(size: 9))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.white.opacity(0.05))
                        AxisValueLabel {
                            if let hr = value.as(Double.self) {
                                Text("\(Int(hr))")
                                    .font(.system(size: 9))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                    }
                }
                .chartYScale(domain: max(40, minHR - 5)...min(200, maxHR + 5))
                .chartXScale(domain: startDate...endDate)
                .chartPlotStyle { plotArea in
                    plotArea
                        .clipped()
                }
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
                                            selectedSample = findClosestSample(to: date)
                                        }
                                    }
                                    .onEnded { _ in
                                        selectedSample = nil
                                    }
                            )
                    }
                }
                .frame(height: 150)

                // Selected sample info
                if let selected = selectedSample {
                    SelectedHeartRateInfo(sample: selected)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.08))
        )
    }

    // MARK: - Helpers

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func findClosestSample(to date: Date) -> HeartRateSample? {
        samples.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) })
    }
}

// MARK: - Heart Rate Stat Item

struct HeartRateStatItem: View {
    let label: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(color)

            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Selected Heart Rate Info

struct SelectedHeartRateInfo: View {
    let sample: HeartRateSample

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "heart.fill")
                .foregroundColor(.red)

            Text("\(Int(sample.value)) уд/мин")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white)

            Spacer()

            Text(formatTime(sample.date))
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.5))
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.05))
        )
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Preview

struct HeartRateChartView_Previews: PreviewProvider {
    static var previews: some View {
        let now = Date()
        var samples: [HeartRateSample] = []

        for i in stride(from: 0, to: 8 * 60, by: 5) {
            let date = now.addingTimeInterval(-Double(8 * 60 - i) * 60)
            let baseHR = 55.0
            let variation = sin(Double(i) / 30) * 10 + Double.random(in: -5...5)
            samples.append(HeartRateSample(date: date, value: baseHR + variation))
        }

        return HeartRateChartView(
            samples: samples,
            startDate: now.addingTimeInterval(-8 * 3600),
            endDate: now
        )
        .padding()
        .background(Color.black)
    }
}
