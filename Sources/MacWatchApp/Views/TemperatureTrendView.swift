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
                    let timeText = TemperatureTimestampFormatter.shortTimeText(
                        highlightedSample.timestamp,
                        locale: localizer.locale
                    )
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
                    let lowerText = TemperatureTimestampFormatter.shortTimeText(xDomain.lowerBound, locale: localizer.locale)
                    let upperText = TemperatureTimestampFormatter.shortTimeText(xDomain.upperBound, locale: localizer.locale)
                    Text("\(lowerText) – \(upperText)")
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            if let series, validSamples(series).isEmpty == false {
                let valid = validSamples(series)
                let segments = TemperatureTrendSegments.renderSegments(for: series)
                let yDomain = TemperatureTrendAxisDomain.yDomain(
                    celsiusValues: valid.compactMap(\.valueCelsius),
                    unit: unit
                )
                let lineColor = resolvedLineColor(for: series, validSamples: valid)
                let resolvedDomain = domain ?? series.domain
                let canvas = TemperatureTrendChartCanvas(
                    segments: segments,
                    validSamples: valid,
                    yDomain: yDomain,
                    xDomain: xDomain,
                    unit: unit,
                    lineColor: lineColor,
                    colorScheme: colorScheme,
                    domain: resolvedDomain,
                    onHighlightChanged: { nextSample in
                        if highlightedSample?.id != nextSample?.id {
                            highlightedSample = nextSample
                        }
                    }
                )
                .equatable()

                if fillsAvailableHeight {
                    canvas
                        .frame(minHeight: 130, maxHeight: .infinity)
                } else {
                    canvas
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

    private func resolvedLineColor(
        for series: TemperatureSeries,
        validSamples: [TemperatureSample]
    ) -> Color {
        if let thermalLevel {
            return TemperatureThermalPalette.color(for: thermalLevel, colorScheme: colorScheme)
        }
        if let latestCelsius = validSamples.last?.valueCelsius {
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
}

private struct TemperatureTrendChartCanvas: View, Equatable {
    private static let timeAxisLabel: String = "Time"
    private static let baselineAxisLabel: String = "Baseline"
    private static let temperatureAxisLabel: String = "Temperature"
    private static let segmentSeriesLabel: String = "Segment"

    let segments: [TemperatureTrendRenderSegment]
    let validSamples: [TemperatureSample]
    let yDomain: ClosedRange<Double>
    let xDomain: ClosedRange<Date>?
    let unit: TemperatureUnit
    let lineColor: Color
    let colorScheme: ColorScheme
    let domain: TemperatureDomain
    let onHighlightChanged: (TemperatureSample?) -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.segments == rhs.segments
            && lhs.yDomain == rhs.yDomain
            && lhs.xDomain == rhs.xDomain
            && lhs.unit == rhs.unit
            && lhs.lineColor == rhs.lineColor
            && lhs.colorScheme == rhs.colorScheme
            && lhs.domain == rhs.domain
    }

    var body: some View {
        let areaGradient = LinearGradient(
            colors: [
                lineColor.opacity(colorScheme == .dark ? 0.22 : 0.14),
                lineColor.opacity(0.0),
            ],
            startPoint: .top,
            endPoint: .bottom
        )

        Chart {
            ForEach(segments) { segment in
                ForEach(segment.samples) { sample in
                    if let valueCelsius = sample.valueCelsius {
                        let yValue = Self.chartValue(valueCelsius, unit: unit)
                        AreaMark(
                            x: .value(Self.timeAxisLabel, sample.timestamp),
                            yStart: .value(Self.baselineAxisLabel, yDomain.lowerBound),
                            yEnd: .value(Self.temperatureAxisLabel, yValue),
                            series: .value(Self.segmentSeriesLabel, segment.id)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(areaGradient)
                        .accessibilityHidden(true)

                        LineMark(
                            x: .value(Self.timeAxisLabel, sample.timestamp),
                            y: .value(Self.temperatureAxisLabel, yValue),
                            series: .value(Self.segmentSeriesLabel, segment.id)
                        )
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(lineColor)
                        .interpolationMethod(.catmullRom)
                    }
                }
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
            TemperatureTrendHoverOverlay(
                proxy: proxy,
                validSamples: validSamples,
                unit: unit,
                domain: domain,
                colorScheme: colorScheme,
                onHighlightChanged: onHighlightChanged
            )
        }
    }

    static func chartValue(_ celsius: Double, unit: TemperatureUnit) -> Double {
        switch unit {
        case .celsius:
            return celsius
        case .fahrenheit:
            return celsius * 9 / 5 + 32
        }
    }
}

private struct TemperatureTrendHoverOverlay: View {
    let proxy: ChartProxy
    let validSamples: [TemperatureSample]
    let unit: TemperatureUnit
    let domain: TemperatureDomain
    let colorScheme: ColorScheme
    let onHighlightChanged: (TemperatureSample?) -> Void

    @State private var hoveredSample: TemperatureSample?

    var body: some View {
        GeometryReader { geometry in
            let plotFrame = geometry[proxy.plotAreaFrame]

            ZStack(alignment: .topLeading) {
                if let hoveredSample,
                   let valueCelsius = hoveredSample.valueCelsius,
                   let plotX = proxy.position(forX: hoveredSample.timestamp),
                   let plotY = proxy.position(forY: TemperatureTrendChartCanvas.chartValue(valueCelsius, unit: unit)) {
                    let pointLevel = TemperatureThermalLevel.resolve(celsius: valueCelsius, domain: domain)
                    let pointColor = TemperatureThermalPalette.color(for: pointLevel, colorScheme: colorScheme)
                    let x = plotFrame.origin.x + plotX
                    let y = plotFrame.origin.y + plotY

                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.28 : 0.22))
                        .frame(width: 1, height: plotFrame.height)
                        .position(x: x, y: plotFrame.midY)
                        .allowsHitTesting(false)

                    Circle()
                        .fill(colorScheme == .dark ? Color.black.opacity(0.85) : Color.white.opacity(0.95))
                        .frame(width: 9, height: 9)
                        .position(x: x, y: y)
                        .allowsHitTesting(false)

                    Circle()
                        .fill(pointColor)
                        .frame(width: 6.5, height: 6.5)
                        .position(x: x, y: y)
                        .allowsHitTesting(false)
                }

                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case let .active(location):
                            let relativeX = location.x - plotFrame.origin.x
                            guard relativeX >= 0,
                                  relativeX <= proxy.plotAreaSize.width,
                                  let date: Date = proxy.value(atX: relativeX) else {
                                updateHoveredSample(nil)
                                return
                            }
                            let nearest = TemperatureTrendHoverResolver.nearestSample(
                                to: date,
                                in: validSamples
                            )
                            updateHoveredSample(nearest)
                        case .ended:
                            updateHoveredSample(nil)
                        }
                    }
            }
        }
    }

    private func updateHoveredSample(_ next: TemperatureSample?) {
        guard hoveredSample?.id != next?.id else {
            return
        }
        hoveredSample = next
        onHighlightChanged(next)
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
        guard samples.isEmpty == false else {
            return nil
        }
        guard samples.count > 1 else {
            return samples[0]
        }

        // Fast O(log N) binary search for chronologically sorted series
        if samples[0].timestamp <= samples[samples.count - 1].timestamp {
            var low = 0
            var high = samples.count - 1
            while low < high {
                let mid = (low + high) / 2
                if samples[mid].timestamp < timestamp {
                    low = mid + 1
                } else {
                    high = mid
                }
            }

            if low == 0 {
                return samples[0]
            }
            let prev = samples[low - 1]
            let curr = samples[low]
            let prevDelta = abs(prev.timestamp.timeIntervalSince(timestamp))
            let currDelta = abs(curr.timestamp.timeIntervalSince(timestamp))
            return prevDelta <= currDelta ? prev : curr
        }

        return samples.min(by: { lhs, rhs in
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
