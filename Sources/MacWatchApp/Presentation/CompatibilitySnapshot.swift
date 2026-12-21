import Foundation
import MacWatchCore

struct CompatibilityOverviewItem: Identifiable, Equatable {
    enum Kind: String, CaseIterable, Equatable {
        case model
        case chip
        case supportScope
        case updatedAt
    }

    enum Tone: Equatable {
        case info
        case healthy
        case warning
        case indigo
        case copper
        case neutral
    }

    let kind: Kind
    let iconName: String
    let label: String
    let valueText: String
    let helpText: String
    let isPlaceholder: Bool
    let tone: Tone

    var id: Kind { kind }

    init(
        kind: Kind,
        iconName: String,
        label: String,
        valueText: String,
        helpText: String? = nil,
        isPlaceholder: Bool,
        tone: Tone
    ) {
        self.kind = kind
        self.iconName = iconName
        self.label = label
        self.valueText = valueText
        self.helpText = helpText ?? valueText
        self.isPlaceholder = isPlaceholder
        self.tone = tone
    }
}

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
    let updatedAt: Date?
    let overviewItems: [CompatibilityOverviewItem]

    var healthyCount: Int { rows.filter(\.isHealthy).count }
    var totalCount: Int { rows.count }

    func overviewItem(_ kind: CompatibilityOverviewItem.Kind) -> CompatibilityOverviewItem? {
        overviewItems.first(where: { $0.kind == kind })
    }

    init(
        liveState: LiveTemperatureState?,
        localizer: AppLocalizer = .english,
        deviceContext: FirstRunGuideContext? = nil
    ) {
        let resolvedRows: [Row] = TemperatureMetricCatalog.compatibilityMetrics.map { descriptor in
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
        rows = resolvedRows

        let resolvedUpdatedAt = liveState?.updatedAt ?? resolvedRows.compactMap(\.updatedAt).max()
        updatedAt = resolvedUpdatedAt

        let scopeItem: CompatibilityOverviewItem
        if let deviceContext {
            scopeItem = CompatibilityOverviewItem(
                kind: .supportScope,
                iconName: deviceContext.isSupportedTargetMachine ? "checkmark.seal.fill" : "exclamationmark.triangle.fill",
                label: localizer.string("compatibility.meta.scope"),
                valueText: deviceContext.isSupportedTargetMachine
                    ? localizer.string("firstRun.compatibility.inScope")
                    : localizer.string("firstRun.compatibility.outOfScope"),
                isPlaceholder: false,
                tone: deviceContext.isSupportedTargetMachine ? .healthy : .warning
            )
        } else {
            scopeItem = CompatibilityOverviewItem(
                kind: .supportScope,
                iconName: "checkmark.seal",
                label: localizer.string("compatibility.meta.scope"),
                valueText: "--",
                isPlaceholder: true,
                tone: .neutral
            )
        }

        let modelDisplayText = deviceContext?.readableModelName
        overviewItems = [
            CompatibilityOverviewItem(
                kind: .model,
                iconName: "laptopcomputer",
                label: localizer.string("compatibility.meta.model"),
                valueText: modelDisplayText ?? "--",
                helpText: deviceContext?.modelHelpText ?? "--",
                isPlaceholder: modelDisplayText == nil,
                tone: modelDisplayText != nil ? .info : .neutral
            ),
            CompatibilityOverviewItem(
                kind: .chip,
                iconName: "cpu",
                label: localizer.string("compatibility.meta.chip"),
                valueText: deviceContext?.chipName ?? "--",
                isPlaceholder: deviceContext?.chipName == nil,
                tone: deviceContext?.chipName != nil ? .indigo : .neutral
            ),
            scopeItem,
            CompatibilityOverviewItem(
                kind: .updatedAt,
                iconName: "clock",
                label: localizer.string("compatibility.meta.updatedAt"),
                valueText: TemperatureTimestampFormatter.shortTimeText(resolvedUpdatedAt, locale: localizer.locale),
                isPlaceholder: resolvedUpdatedAt == nil,
                tone: resolvedUpdatedAt != nil ? .copper : .neutral
            ),
        ]
    }
}
