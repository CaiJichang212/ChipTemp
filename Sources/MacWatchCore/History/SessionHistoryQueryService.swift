import Foundation

public struct SessionHistoryQueryService: Sendable {
    private let downsampler: TemperatureSeriesDownsampler

    public init(
        downsampler: TemperatureSeriesDownsampler = TemperatureSeriesDownsampler()
    ) {
        self.downsampler = downsampler
    }

    public func makeSeries(
        session: MonitoringSession,
        domain: TemperatureDomain,
        metricName: String,
        range: TemperatureHistoryRange,
        now: Date,
        maxPoints: Int,
        samples: [TemperatureSample],
        timelineEvents: [TimelineEvent]
    ) throws -> TemperatureSeries {
        guard maxPoints > 0 else {
            throw TemperatureModelError.invalidQuery
        }
        guard now >= session.startedAt else {
            return TemperatureSeries(
                metricName: metricName,
                domain: domain,
                samples: [],
                gaps: [],
                statistics: .empty
            )
        }

        let start = range.resolveStart(sessionStartedAt: session.startedAt, now: now)
        return try makeSeries(
            sessionID: session.id,
            domain: domain,
            metricName: metricName,
            start: start,
            end: now,
            maxPoints: maxPoints,
            samples: samples,
            timelineEvents: timelineEvents
        )
    }

    public func makeSeries(
        sessionID: UUID,
        domain: TemperatureDomain,
        metricName: String,
        start: Date,
        end: Date,
        maxPoints: Int,
        samples: [TemperatureSample],
        timelineEvents: [TimelineEvent]
    ) throws -> TemperatureSeries {
        guard maxPoints > 0, start <= end else {
            throw TemperatureModelError.invalidQuery
        }

        let matchingSamples = samples.filter { sample in
            sample.sessionID == sessionID &&
            sample.domain == domain &&
            sample.metricName == metricName &&
            sample.timestamp >= start &&
            sample.timestamp <= end
        }
        let filteredSamples = Self.isSamplesOrdered(matchingSamples)
            ? matchingSamples
            : matchingSamples.sorted(by: Self.sampleOrder)

        let matchingGaps = timelineEvents.filter { event in
            event.sessionID == sessionID &&
            event.eventType != .historyCleared &&
            overlaps(event: event, start: start, end: end) &&
            (event.domain == nil || event.domain == domain) &&
            (event.metricName == nil || event.metricName == metricName) &&
            isGapEvent(event)
        }
        let filteredGaps = Self.isGapsOrdered(matchingGaps)
            ? matchingGaps
            : matchingGaps.sorted(by: Self.gapOrder)

        let statistics = TemperatureSeriesStatistics.compute(samples: filteredSamples)
        let reducedSamples = downsampler.reduce(samples: filteredSamples, gaps: filteredGaps, maxPoints: maxPoints)

        return TemperatureSeries(
            metricName: metricName,
            domain: domain,
            samples: reducedSamples,
            gaps: filteredGaps,
            statistics: statistics
        )
    }

    private func overlaps(event: TimelineEvent, start: Date, end: Date) -> Bool {
        let eventEnd = event.endedAt ?? event.startedAt
        return event.startedAt <= end && eventEnd >= start
    }

    private func isGapEvent(_ event: TimelineEvent) -> Bool {
        switch event.eventType {
        case .appStarted,
             .appTerminating,
             .systemSleepEnded,
             .historyCleared:
            return false
        case .systemSleepStarted,
             .probeReadFailed,
             .probeUnsupported,
             .probeStale,
             .historyWriteFailed:
            return true
        }
    }

    private static func sampleOrder(_ lhs: TemperatureSample, _ rhs: TemperatureSample) -> Bool {
        if lhs.timestamp == rhs.timestamp {
            return lhs.id.uuidString < rhs.id.uuidString
        }
        return lhs.timestamp < rhs.timestamp
    }

    private static func isSamplesOrdered(_ samples: [TemperatureSample]) -> Bool {
        guard samples.count > 1 else { return true }
        for index in 1..<samples.count {
            let previous = samples[index - 1]
            let current = samples[index]
            if previous.timestamp > current.timestamp {
                return false
            }
            if previous.timestamp == current.timestamp && previous.id.uuidString > current.id.uuidString {
                return false
            }
        }
        return true
    }

    private static func gapOrder(_ lhs: TimelineEvent, _ rhs: TimelineEvent) -> Bool {
        if lhs.startedAt == rhs.startedAt {
            return lhs.id.uuidString < rhs.id.uuidString
        }
        return lhs.startedAt < rhs.startedAt
    }

    private static func isGapsOrdered(_ gaps: [TimelineEvent]) -> Bool {
        guard gaps.count > 1 else { return true }
        for index in 1..<gaps.count {
            let previous = gaps[index - 1]
            let current = gaps[index]
            if previous.startedAt > current.startedAt {
                return false
            }
            if previous.startedAt == current.startedAt && previous.id.uuidString > current.id.uuidString {
                return false
            }
        }
        return true
    }
}
