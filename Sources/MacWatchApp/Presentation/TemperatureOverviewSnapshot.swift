import Foundation
import MacWatchCore

struct TemperatureOverviewSnapshot: Equatable {
    struct Row: Identifiable, Equatable {
        let domain: TemperatureDomain
        let metricName: String
        let title: String
        let primaryValueText: String?
        let averageValueText: String?
        let abnormalStatusText: String?
        let sourceText: String
        let reasonText: String?
        let rawKey: String?
        let isStale: Bool
        let primaryThermalLevel: TemperatureThermalLevel?

        init(
            domain: TemperatureDomain,
            metricName: String,
            title: String,
            primaryValueText: String?,
            averageValueText: String?,
            abnormalStatusText: String?,
            sourceText: String,
            reasonText: String?,
            rawKey: String?,
            isStale: Bool,
            primaryThermalLevel: TemperatureThermalLevel? = nil
        ) {
            self.domain = domain
            self.metricName = metricName
            self.title = title
            self.primaryValueText = primaryValueText
            self.averageValueText = averageValueText
            self.abnormalStatusText = abnormalStatusText
            self.sourceText = sourceText
            self.reasonText = reasonText
            self.rawKey = rawKey
            self.isStale = isStale
            self.primaryThermalLevel = primaryThermalLevel
        }

        var id: TemperatureDomain { domain }

        var isNormal: Bool { abnormalStatusText == nil }

        var shortSourceText: String {
            TemperatureFormatter.shortSourceName(for: sourceText)
        }
    }

    let hottestValueText: String
    let hottestDomainTitle: String?
    let hottestThermalLevel: TemperatureThermalLevel?
    let updatedAt: Date?
    let rows: [Row]
    let availableMetricCount: Int
    let unavailableMetricTitles: [String]

    var totalMetricCount: Int { rows.count }

    init(
        liveState: LiveTemperatureState?,
        settings: AppSettings,
        localizer: AppLocalizer = .english
    ) {
        hottestValueText = liveState?.hottestValidSample.flatMap {
            guard let value = $0.valueCelsius else {
                return nil
            }
            return TemperatureFormatter.text(celsius: value, unit: settings.temperatureUnit)
        } ?? TemperatureFormatter.placeholder(unit: settings.temperatureUnit)
        hottestDomainTitle = liveState?.hottestValidSample.map {
            localizer.metricTitle(for: $0.domain)
        }
        if let hottest = liveState?.hottestValidSample, let value = hottest.valueCelsius {
            hottestThermalLevel = TemperatureThermalLevel.resolve(celsius: value, domain: hottest.domain)
        } else {
            hottestThermalLevel = nil
        }
        updatedAt = liveState?.updatedAt

        rows = TemperatureMetricCatalog.overviewMetrics.map { descriptor in
            let sample = liveState?.samplesByMetricName[descriptor.metricName]
            let averageSample = descriptor.averageMetricName.flatMap { liveState?.samplesByMetricName[$0] }
            let capability = liveState?.capabilitiesByDomain[descriptor.domain]
            let lastValidSample = liveState?.lastValidSamplesByMetricName[descriptor.metricName]
            let lastValidAverageSample = descriptor.averageMetricName.flatMap {
                liveState?.lastValidSamplesByMetricName[$0]
            }
            let isNormal = sample?.quality == .valid
            let isAverageValid = averageSample?.quality == .valid

            return Row(
                domain: descriptor.domain,
                metricName: descriptor.metricName,
                title: descriptor.localizedTitle(localizer),
                primaryValueText: isNormal ? TemperatureFormatter.valueText(
                    sample: sample,
                    lastValidSample: lastValidSample,
                    unit: settings.temperatureUnit
                ) : nil,
                averageValueText: isNormal && isAverageValid ? TemperatureFormatter.valueText(
                    sample: averageSample,
                    lastValidSample: lastValidAverageSample,
                    unit: settings.temperatureUnit
                ) : nil,
                abnormalStatusText: isNormal ? nil : TemperatureFormatter.statusText(
                    sample: sample,
                    capability: capability,
                    localizer: localizer
                ),
                sourceText: TemperatureFormatter.sourceText(sample: sample, capability: capability),
                reasonText: isNormal ? nil : TemperatureFormatter.reasonText(
                    sample: sample,
                    capability: capability,
                    localizer: localizer
                ),
                rawKey: TemperatureFormatter.rawKeyText(sample: sample, capability: capability),
                isStale: TemperatureFormatter.isStale(sample: sample),
                primaryThermalLevel: {
                    if isNormal, let valueCelsius = sample?.valueCelsius {
                        return TemperatureThermalLevel.resolve(celsius: valueCelsius, domain: descriptor.domain)
                    }
                    return nil
                }()
            )
        }

        availableMetricCount = rows.filter { row in
            liveState?.samplesByMetricName[row.metricName]?.quality == .valid
        }.count
        unavailableMetricTitles = rows
            .filter { $0.isNormal == false }
            .map(\.title)
    }
}
