import Foundation
import MacWatchCore

struct SessionHistoryWriteResult: Sendable {
    let didWriteHistory: Bool
    let writtenDomains: Set<TemperatureDomain>
    let errorMessage: String?

    static let noWrite = SessionHistoryWriteResult(
        didWriteHistory: false,
        writtenDomains: [],
        errorMessage: nil
    )

    static func wrote(domains: Set<TemperatureDomain>) -> SessionHistoryWriteResult {
        SessionHistoryWriteResult(
            didWriteHistory: true,
            writtenDomains: domains,
            errorMessage: nil
        )
    }
}

actor SessionHistoryWriter {
    private static let strippedValidHistoryAttributeKeys: Set<String> = [
        "rawKeys",
        "sourceSet",
        "sourcePriority",
        "smartField",
        "ioRegistryProperty",
    ]

    private final class RepositoryBox: @unchecked Sendable {
        let repository: SessionHistoryRepository

        init(repository: SessionHistoryRepository) {
            self.repository = repository
        }
    }

    private let repositoryBox: RepositoryBox

    init(repository: SessionHistoryRepository) {
        self.repositoryBox = RepositoryBox(repository: repository)
    }

    func writeSamples(
        _ samples: [TemperatureSample],
        context: SampleContext
    ) -> SessionHistoryWriteResult {
        writeTickBatch(
            sampleBatches: [(samples: samples, context: context)],
            gapEvents: []
        )
    }

    func writeTickBatch(
        sampleBatches: [(samples: [TemperatureSample], context: SampleContext)],
        gapEvents: [TimelineEvent]
    ) -> SessionHistoryWriteResult {
        var persistedSamples: [(sample: TemperatureSample, context: SampleContext)] = []
        for batch in sampleBatches where batch.context.shouldWriteHistory {
            for sample in batch.samples {
                persistedSamples.append((compactForHistory(sample), batch.context))
            }
        }

        var wroteHistory = false
        var writtenDomains: Set<TemperatureDomain> = []
        var lastErrorMessage: String?

        if persistedSamples.isEmpty == false {
            do {
                try repositoryBox.repository.insertSamples(persistedSamples.map(\.sample))
                wroteHistory = true
                for item in persistedSamples {
                    writtenDomains.insert(item.sample.domain)
                }
            } catch {
                for item in persistedSamples {
                    do {
                        try repositoryBox.repository.insertSample(item.sample)
                        wroteHistory = true
                        writtenDomains.insert(item.sample.domain)
                    } catch {
                        lastErrorMessage = error.localizedDescription
                        recordHistoryWriteFailure(
                            sessionID: item.context.sessionID,
                            timestamp: item.context.sampledAt,
                            domain: item.sample.domain,
                            metricName: item.sample.metricName,
                            message: error.localizedDescription
                        )
                    }
                }
            }
        }

        for event in gapEvents {
            do {
                try repositoryBox.repository.insertTimelineEvent(event)
                wroteHistory = true
                if let domain = event.domain {
                    writtenDomains.insert(domain)
                } else {
                    writtenDomains.formUnion(TemperatureDomain.allCases)
                }
            } catch {
                lastErrorMessage = error.localizedDescription
                recordHistoryWriteFailure(
                    sessionID: event.sessionID,
                    timestamp: event.startedAt,
                    domain: event.domain,
                    metricName: event.metricName,
                    message: error.localizedDescription
                )
            }
        }

        return SessionHistoryWriteResult(
            didWriteHistory: wroteHistory,
            writtenDomains: writtenDomains,
            errorMessage: lastErrorMessage
        )
    }

    func writeTimelineEvent(_ event: TimelineEvent) -> SessionHistoryWriteResult {
        writeTickBatch(sampleBatches: [], gapEvents: [event])
    }

    private func compactForHistory(_ sample: TemperatureSample) -> TemperatureSample {
        guard sample.quality == .valid, sample.attributes.isEmpty == false else {
            return sample
        }

        let filtered = sample.attributes.filter { key, _ in
            Self.strippedValidHistoryAttributeKeys.contains(key) == false
        }
        guard filtered.count != sample.attributes.count else {
            return sample
        }

        return (try? TemperatureSample(
            id: sample.id,
            sessionID: sample.sessionID,
            timestamp: sample.timestamp,
            metricName: sample.metricName,
            domain: sample.domain,
            deviceID: sample.deviceID,
            displayName: sample.displayName,
            valueCelsius: sample.valueCelsius,
            source: sample.source,
            quality: sample.quality,
            rawKey: sample.rawKey,
            errorCode: sample.errorCode,
            attributes: filtered
        )) ?? sample
    }

    private func recordHistoryWriteFailure(
        sessionID: UUID,
        timestamp: Date,
        domain: TemperatureDomain?,
        metricName: String?,
        message: String
    ) {
        try? repositoryBox.repository.insertTimelineEvent(
            TimelineEvent(
                id: UUID(),
                sessionID: sessionID,
                eventType: .historyWriteFailed,
                startedAt: timestamp,
                endedAt: nil,
                domain: domain,
                metricName: metricName,
                reasonCode: "historyWriteFailed",
                message: message
            )
        )
    }
}
