import Foundation
import MacWatchCore

struct CompatibilitySnapshot: Equatable {
    struct Row: Identifiable, Equatable {
        let domain: TemperatureDomain
        let title: String
        let statusText: String
        let sourceText: String
        let reasonText: String?
        let rawKey: String?
        let updatedAt: Date?
        let isHealthy: Bool

        var id: TemperatureDomain { domain }

        var abnormalReasonText: String? {
            guard isHealthy == false, let reasonText else {
                return nil
            }
            let normalized = reasonText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard normalized.isEmpty == false, normalized != "ok", normalized != "valid" else {
                return nil
            }
            return reasonText
        }
    }

    let rows: [Row]

    var healthyCount: Int { rows.filter(\.isHealthy).count }
    var totalCount: Int { rows.count }

    init(liveState: LiveTemperatureState?, localizer: AppLocalizer = .english) {
        rows = TemperatureMetricCatalog.compatibilityMetrics.map { descriptor in
            let sample = liveState?.samplesByMetricName[descriptor.metricName]
            let capability = liveState?.capabilitiesByDomain[descriptor.domain]
            let isHealthy: Bool
            if let sample {
                isHealthy = sample.quality == .valid
            } else if let capability {
                isHealthy = capability.supported && capability.readable
            } else {
                isHealthy = false
            }

            return Row(
                domain: descriptor.domain,
                title: descriptor.localizedTitle(localizer),
                statusText: TemperatureFormatter.statusText(
                    sample: sample,
                    capability: capability,
                    localizer: localizer
                ),
                sourceText: TemperatureFormatter.sourceText(sample: sample, capability: capability),
                reasonText: TemperatureFormatter.reasonText(
                    sample: sample,
                    capability: capability,
                    localizer: localizer
                ),
                rawKey: TemperatureFormatter.rawKeyText(sample: sample, capability: capability),
                updatedAt: sample?.timestamp ?? capability?.updatedAt,
                isHealthy: isHealthy
            )
        }
    }
}
