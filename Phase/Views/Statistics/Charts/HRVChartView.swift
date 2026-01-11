import SwiftUI
import Charts
import PhaseShared

/// HRV (Heart Rate Variability) chart view displaying HRV over time during sleep
struct HRVChartView: View {
    let samples: [HRVSample]
    let startDate: Date
    let endDate: Date
    let baseline: Double?

    @State private var selectedSample: HRVSample?

    private var minHRV: Double {
        samples.map(\.value).min() ?? 0
    }

    private var maxHRV: Double {
        samples.map(\.value).max() ?? 100
    }

    private var avgHRV: Double {
        guard !samples.isEmpty else { return 0 }
        return samples.map(\.value).reduce(0, +) / Double(samples.count)
    }

    private var trendIndicator: (symbol: String, color: Color, text: String)? {
        guard let baseline = baseline else { return nil }
        let diff = avgHRV - baseline
        let percentChange = (diff / baseline) * 100

        if percentChange > 5 {
            return ("arrow.up.right", .green, "+\(Int(percentChange))%")
        } else if percentChange < -5 {
            return ("arrow.down.right", .orange, "\(Int(percentChange))%")
        } else {
            return ("equal", .white.opacity(0.5), "норма")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 14))
                    .foregroundColor(.green)

                Text("Вариабельность пульса (HRV)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Spacer()

                if let trend = trendIndicator {
                    HStack(spacing: 4) {
                        Image(systemName: trend.symbol)
                            .font(.system(size: 10))
                        Text(trend.text)
                            .font(.system(size: 11))
                    }
                    .foregroundColor(trend.color)
                }
            }

            if samples.isEmpty {
                EmptyChartView(message: "Нет данных HRV")
            } else if samples.count < 3 {
                // Для малого количества данных показываем упрощенный вид
                LowDataHRVView(samples: samples, avgHRV: avgHRV, baseline: baseline)
            } else {
                // Stats row
                HStack(spacing: 16) {
                    HRVStatItem(label: "Мин", value: Int(minHRV), unit: "мс", color: .orange)
                    HRVStatItem(label: "Ср", value: Int(avgHRV), unit: "мс", color: .green)
                    HRVStatItem(label: "Макс", value: Int(maxHRV), unit: "мс", color: .cyan)
                    if let baseline = baseline {
                        HRVStatItem(label: "Базовый", value: Int(baseline), unit: "мс", color: .white.opacity(0.5))
                    }
                }

                // Chart
                Chart {
                    // Area gradient
                    ForEach(samples) { sample in
                        AreaMark(
                            x: .value("Time", sample.date),
                            y: .value("HRV", sample.value)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.green.opacity(0.3), .green.opacity(0.05)],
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
                            y: .value("HRV", sample.value)
                        )
                        .foregroundStyle(.green)
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }

                    // Baseline line
                    if let baseline = baseline {
                        RuleMark(y: .value("Baseline", baseline))
                            .foregroundStyle(.cyan.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Базовый")
                                    .font(.system(size: 8))
                                    .foregroundColor(.cyan.opacity(0.7))
                                    .padding(.horizontal, 4)
                            }
                    }

                    // Selection indicator
                    if let selected = selectedSample {
                        PointMark(
                            x: .value("Time", selected.date),
                            y: .value("HRV", selected.value)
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
                            if let hrv = value.as(Double.self) {
                                Text("\(Int(hrv))")
                                    .font(.system(size: 9))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                    }
                }
                .chartYScale(domain: max(0, minHRV - 10)...maxHRV + 10)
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

                // Info text
                HRVInfoText()

                // Selected sample info
                if let selected = selectedSample {
                    SelectedHRVInfo(sample: selected)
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

    private func findClosestSample(to date: Date) -> HRVSample? {
        samples.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) })
    }
}

// MARK: - HRV Stat Item

struct HRVStatItem: View {
    let label: String
    let value: Int
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 2) {
                Text("\(value)")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(color)

                Text(unit)
                    .font(.system(size: 9))
                    .foregroundColor(color.opacity(0.7))
            }

            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - HRV Info Text

struct HRVInfoText: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.4))

            Text("Высокий HRV во время сна указывает на хорошее восстановление")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.4))
        }
    }
}

// MARK: - Selected HRV Info

struct SelectedHRVInfo: View {
    let sample: HRVSample

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.path.ecg")
                .foregroundColor(.green)

            Text("\(Int(sample.value)) мс")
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

// MARK: - Low Data HRV View

struct LowDataHRVView: View {
    let samples: [HRVSample]
    let avgHRV: Double
    let baseline: Double?

    var body: some View {
        VStack(spacing: 16) {
            // Основной показатель
            HStack(spacing: 20) {
                VStack(spacing: 4) {
                    Text("\(Int(avgHRV))")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(.green)

                    Text("мс (среднее)")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))
                }

                if let baseline = baseline {
                    VStack(spacing: 4) {
                        Text("\(Int(baseline))")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .foregroundColor(.cyan.opacity(0.7))

                        Text("мс (базовый)")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.05))
            )

            // Индивидуальные измерения
            if !samples.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Измерения:")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.5))

                    ForEach(samples) { sample in
                        HStack {
                            Text(formatTime(sample.date))
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.6))

                            Spacer()

                            Text("\(Int(sample.value)) мс")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.green)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.white.opacity(0.03))
                        )
                    }
                }
            }

            // Пояснение
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))

                Text("Мало данных для построения графика. Носите часы всю ночь для лучшего анализа.")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            }
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Preview

struct HRVChartView_Previews: PreviewProvider {
    static var previews: some View {
        let now = Date()
        var samples: [HRVSample] = []

        for i in stride(from: 0, to: 8 * 60, by: 15) {
            let date = now.addingTimeInterval(-Double(8 * 60 - i) * 60)
            let baseHRV = 45.0
            let variation = sin(Double(i) / 60) * 15 + Double.random(in: -8...8)
            samples.append(HRVSample(date: date, value: max(20, baseHRV + variation)))
        }

        return HRVChartView(
            samples: samples,
            startDate: now.addingTimeInterval(-8 * 3600),
            endDate: now,
            baseline: 42
        )
        .padding()
        .background(Color.black)
    }
}
