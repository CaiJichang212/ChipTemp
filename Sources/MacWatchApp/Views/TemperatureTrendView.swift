import Charts
import Foundation
import MacWatchCore
import SwiftUI

struct TemperatureTrendView: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let series: TemperatureSeries?
    let fallbackText: String
    let unit: TemperatureUnit
    let localizer: AppLocalizer
    var chartHeight: CGFloat = 200
    var fillsAvailableHeight: Bool = false
    var xDomain: ClosedRange<Date>? = nil
    var domain: TemperatureDomain? = nil
    var thermalLevel: TemperatureThermalLevel? = nil

    @State private var highlightedSample: TemperatureSample?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))

                Spacer()

                if let highlightedSample {
                    let timeText = Self.timeFormatter(locale: localizer.locale).string(from: highlightedSample.timestamp)
                    if let valueCelsius = highlightedSample.valueCelsius {
                        let valueText = TemperatureFormatter.text(celsius: valueCelsius, unit: unit)
                        let hoverLevel = TemperatureThermalLevel.resolve(
                            celsius: valueCelsius,
                            domain: domain ?? series?.domain ?? .cpu
                        )
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(timeText) ·")
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            TemperatureStyledText(
                                text: valueText,
                                numberSize: 12,
                                numberWeight: .semibold
                            )
                            .foregroundStyle(
                                TemperatureThermalPalette.color(for: hoverLevel, colorScheme: colorScheme)
                            )
                        }
                    } else {
                        Text(timeText)
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                } else if let xDomain {
                    let formatter = Self.timeFormatter(locale: localizer.locale)
                    Text("\(formatter.string(from: xDomain.lowerBound)) – \(formatter.string(from: xDomain.upperBound))")
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            if let series, validSamples(series).isEmpty == false {
                if fillsAvailableHeight {
                    chartView(for: series)
                        .frame(minHeight: 130, maxHeight: .infinity)
                } else {
                    chartView(for: series)
                        .frame(height: chartHeight)
                }

                if series.gaps.isEmpty == false {
                    Text(localizer.string("trend.gaps"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else if fillsAvailableHeight {
                Text(fallbackText)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 130, maxHeight: .infinity, alignment: .center)
            } else {
                Text(fallbackText)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: max(140, chartHeight), alignment: .center)
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: fillsAvailableHeight ? .infinity : nil,
            alignment: fillsAvailableHeight ? .topLeading : .leading
        )
        .padding(15)
        .temperatureCardSurface(cornerRadius: 10, style: .card)
    }

    private func chartView(for series: TemperatureSeries) -> some View {
        let yDomain = TemperatureTrendAxisDomain.yDomain(
            celsiusValues: validSamples(series).compactMap(\.valueCelsius),
            unit: unit
        )
        let lineColor = resolvedLineColor(for: series)
        return Chart {
            ForEach(TemperatureTrendSegments.renderSegments(for: series)) { segment in
                ForEach(segment.samples) { sample in
                    if let valueCelsius = sample.valueCelsius {
                        AreaMark(
                            x: .value("Time", sample.timestamp),
                            yStart: .value("Baseline", yDomain.lowerBound),
                            yEnd: .value("Temperature", chartValue(valueCelsius)),
                            series: .value("Segment", segment.id)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    lineColor.opacity(colorScheme == .dark ? 0.22 : 0.14),
                                    lineColor.opacity(0.0),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Time", sample.timestamp),
                            y: .value("Temperature", chartValue(valueCelsius)),
                            series: .value("Segment", segment.id)
                        )
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(lineColor)
                        .interpolationMethod(.catmullRom)
                    }
                }
            }

            if let highlightedSample,
               let valueCelsius = highlightedSample.valueCelsius {
                let pointLevel = TemperatureThermalLevel.resolve(
                    celsius: valueCelsius,
                    domain: domain ?? series.domain
                )
                let pointColor = TemperatureThermalPalette.color(
                    for: pointLevel,
                    colorScheme: colorScheme
                )
                RuleMark(x: .value("Selected Time", highlightedSample.timestamp))
                    .foregroundStyle(Color.primary.opacity(colorScheme == .dark ? 0.28 : 0.22))
                PointMark(
                    x: .value("Selected Time", highlightedSample.timestamp),
                    y: .value("Selected Temperature", chartValue(valueCelsius))
                )
                .foregroundStyle(colorScheme == .dark ? Color.black.opacity(0.85) : Color.white.opacity(0.95))
                .symbolSize(76)
                PointMark(
                    x: .value("Selected Time", highlightedSample.timestamp),
                    y: .value("Selected Temperature", chartValue(valueCelsius))
                )
                .foregroundStyle(pointColor)
                .symbolSize(44)
            }
        }
        .chartLegend(.hidden)
        .chartYScale(domain: yDomain)
        .optionalChartXScale(domain: xDomain)
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                    .foregroundStyle(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.08))
                AxisValueLabel()
                    .foregroundStyle(.secondary)
                    .font(.system(size: 10.5).monospacedDigit())
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.75))
                    .foregroundStyle(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.09))
                AxisValueLabel()
                    .foregroundStyle(.secondary)
                    .font(.system(size: 10.5).monospacedDigit())
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case let .active(location):
                            let frame = geometry[proxy.plotAreaFrame]
                            let relativeX = location.x - frame.origin.x
                            guard relativeX >= 0,
                                  relativeX <= proxy.plotAreaSize.width,
                                  let date: Date = proxy.value(atX: relativeX) else {
                                highlightedSample = nil
                                return
                            }
                            highlightedSample = TemperatureTrendHoverResolver.nearestSample(
                                to: date,
                                in: validSamples(series)
                            )
                        case .ended:
                            highlightedSample = nil
                        }
                    }
            }
        }
    }

    private func resolvedLineColor(for series: TemperatureSeries) -> Color {
        if let thermalLevel {
            return TemperatureThermalPalette.color(for: thermalLevel, colorScheme: colorScheme)
        }
        if let latestCelsius = validSamples(series).last?.valueCelsius {
            let level = TemperatureThermalLevel.resolve(
                celsius: latestCelsius,
                domain: domain ?? series.domain
            )
            return TemperatureThermalPalette.color(for: level, colorScheme: colorScheme)
        }
        return Color.accentColor
    }

    private func validSamples(_ series: TemperatureSeries) -> [TemperatureSample] {
        series.samples.filter { $0.quality == .valid && $0.valueCelsius != nil }
    }

    private func chartValue(_ celsius: Double) -> Double {
        switch unit {
        case .celsius:
            return celsius
        case .fahrenheit:
            return celsius * 9 / 5 + 32
        }
    }

    private static func timeFormatter(locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }
}

enum TemperatureTrendSegments {
    static func segments(for series: TemperatureSeries) -> [[TemperatureSample]] {
        TemperatureSeriesDownsampler().validSegments(
            samples: series.samples,
            gaps: series.gaps
        )
    }

    static func renderSegments(for series: TemperatureSeries) -> [TemperatureTrendRenderSegment] {
        segments(for: series).enumerated().map { offset, samples in
            TemperatureTrendRenderSegment(
                id: "\(series.metricName)-segment-\(offset)",
                samples: samples
            )
        }
    }
}

struct TemperatureTrendRenderSegment: Identifiable, Equatable {
    let id: String
    let samples: [TemperatureSample]
}

enum TemperatureTrendHoverResolver {
    static func nearestSample(to timestamp: Date, in samples: [TemperatureSample]) -> TemperatureSample? {
        samples.min(by: { lhs, rhs in
            abs(lhs.timestamp.timeIntervalSince(timestamp)) < abs(rhs.timestamp.timeIntervalSince(timestamp))
        })
    }
}

enum TemperatureTrendAxisDomain {
    static func xDomain(range: TemperatureHistoryRange, sessionStartedAt: Date?, now: Date) -> ClosedRange<Date> {
        switch range {
        case .fifteenMinutes:
            return now.addingTimeInterval(-15 * 60) ... now
        case .oneHour:
            return now.addingTimeInterval(-60 * 60) ... now
        case .sixHours:
            return now.addingTimeInterval(-6 * 60 * 60) ... now
        case .allSession:
            let start = min(sessionStartedAt ?? now.addingTimeInterval(-60), now)
            let end = max(now, start.addingTimeInterval(60))
            return start ... end
        }
    }

    static func yDomain(celsiusValues: [Double], unit: TemperatureUnit) -> ClosedRange<Double> {
        let converted = celsiusValues.map { celsius in
            switch unit {
            case .celsius:
                return celsius
            case .fahrenheit:
                return celsius * 9 / 5 + 32
            }
        }

        guard let rawMin = converted.min(), let rawMax = converted.max() else {
            switch unit {
            case .celsius:
                return 20.0 ... 60.0
            case .fahrenheit:
                return 68.0 ... 140.0
            }
        }

        let padding: Double
        let minimumSpan: Double
        let step: Double
        switch unit {
        case .celsius:
            padding = 6.0
            minimumSpan = 20.0
            step = 5.0
        case .fahrenheit:
            padding = 10.0
            minimumSpan = 35.0
            step = 10.0
        }

        let center = (rawMin + rawMax) / 2.0
        let halfSpan = max((rawMax - rawMin) / 2.0 + padding, minimumSpan / 2.0)
        let unalignedLower = max(0.0, center - halfSpan)
        let unalignedUpper = max(unalignedLower + minimumSpan, center + halfSpan)
        let lower = floor(unalignedLower / step) * step
        let upper = max(lower + minimumSpan, ceil(unalignedUpper / step) * step)
        return lower ... upper
    }
}

private extension View {
    @ViewBuilder
    func optionalChartXScale(domain: ClosedRange<Date>?) -> some View {
        if let domain {
            self.chartXScale(domain: domain)
        } else {
            self
        }
    }
}
