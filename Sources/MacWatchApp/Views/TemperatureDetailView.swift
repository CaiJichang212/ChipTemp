import MacWatchCore
import SwiftUI

struct TemperatureDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var runtime: MacWatchRuntime

    let descriptor: TemperatureMetricDescriptor
    @State private var selectedRange: TemperatureHistoryRange = .oneHour
    @State private var selectedMetricName: String
    @State private var hasAppliedDefaultRange = false
    @State private var series: TemperatureSeries?

    init(descriptor: TemperatureMetricDescriptor) {
        self.descriptor = descriptor
        _selectedMetricName = State(initialValue: descriptor.metricName)
    }

    init(domain: TemperatureDomain) {
        self.init(descriptor: TemperatureMetricCatalog.requiredMetric(for: domain))
    }

    var body: some View {
        let localizer = runtime.localizer
        let fallback = TemperatureOverviewSnapshot(
            liveState: runtime.liveState,
            settings: runtime.settings,
            localizer: localizer
        )
        .rows
        .first(where: { $0.domain == descriptor.domain })?
        .abnormalStatusText ?? localizer.string("status.waiting")
        let referenceNow = max(runtime.liveState?.updatedAt ?? Date(), series?.samples.last?.timestamp ?? .distantPast)
        let snapshot = TemperatureDetailSnapshot(
            descriptor: descriptor,
            selectedMetricName: effectiveSelectedMetricName,
            series: series,
            currentSample: runtime.liveState?.samplesByMetricName[effectiveSelectedMetricName],
            currentCapability: runtime.liveState?.capabilitiesByDomain[descriptor.domain],
            lastValidSample: runtime.liveState?.lastValidSamplesByMetricName[effectiveSelectedMetricName],
            fallbackText: fallback,
            settings: runtime.settings,
            localizer: localizer,
            selectedRange: selectedRange,
            referenceNow: referenceNow
        )
        let chartXDomain = TemperatureTrendAxisDomain.xDomain(
            range: selectedRange,
            sessionStartedAt: runtime.currentSession?.startedAt,
            now: referenceNow
        )

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: TemperatureDomainIcon.systemName(for: descriptor.domain))
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.secondary)
                        .symbolRenderingMode(.hierarchical)

                    Text(snapshot.title)
                        .font(.system(size: 20, weight: .semibold))
                        .lineLimit(1)

                    TemperatureStatusBadge(
                        text: snapshot.statusText,
                        tone: snapshot.isHealthy ? .healthy : .warning
                    )
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    if descriptor.detailMetricOptions.count > 1 {
                        Picker(localizer.string("detail.metric"), selection: $selectedMetricName) {
                            ForEach(descriptor.detailMetricOptions) { option in
                                Text(localizedDetailOptionLabel(for: option.metricName, localizer: localizer)).tag(option.metricName)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.regular)
                        .fixedSize()
                    }

                    Picker(localizer.string("detail.range"), selection: $selectedRange) {
                        ForEach(TemperatureHistoryRange.allCases, id: \.self) { range in
                            Text(rangeLabel(range, localizer: localizer)).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.regular)
                    .fixedSize()
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            statGrid(snapshot: snapshot)
                .fixedSize(horizontal: false, vertical: true)

            metaBar(snapshot: snapshot, localizer: localizer)
                .fixedSize(horizontal: false, vertical: true)

            TemperatureTrendView(
                title: localizer.string("detail.trendTitle", snapshot.title),
                series: series,
                fallbackText: snapshot.trendFallbackText,
                unit: runtime.settings.temperatureUnit,
                localizer: localizer,
                fillsAvailableHeight: true,
                xDomain: chartXDomain
            )
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle(descriptor.localizedTitle(localizer))
        .task {
            guard hasAppliedDefaultRange == false else {
                return
            }
            selectedRange = runtime.settings.defaultTrendRange
            hasAppliedDefaultRange = true
        }
        .onChange(of: descriptor) { newDescriptor in
            selectedMetricName = newDescriptor.metricName
            series = nil
        }
        .task(id: detailQueryKey) {
            let expectedKey = detailQueryKey
            let loaded = await runtime.loadSeries(
                domain: descriptor.domain,
                metricName: effectiveSelectedMetricName,
                range: selectedRange,
                maxPoints: 2_000
            )
            guard Task.isCancelled == false, expectedKey == detailQueryKey else {
                return
            }
            series = loaded
        }
    }

    private func statGrid(snapshot: TemperatureDetailSnapshot) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(minimum: 150), spacing: 10), count: 3),
            spacing: 10
        ) {
            ForEach(snapshot.statCards) { card in
                DetailStatCardView(card: card)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func metaBar(snapshot: TemperatureDetailSnapshot, localizer: AppLocalizer) -> some View {
        HStack(spacing: 10) {
            Label(
                localizer.string("detail.intervalShort", Int(runtime.effectiveRealtimeInterval(for: descriptor.domain))),
                systemImage: "timer"
            )
            .lineLimit(1)

            Text("·")

            Text(localizer.string("detail.state", snapshot.statusText))
                .lineLimit(1)

            Text("·")

            Text(localizer.string("detail.samplesInRange", snapshot.sampleSummaryText))
                .lineLimit(1)

            if let rawKeyText = snapshot.rawKeyText {
                Text("·")

                HStack(spacing: 5) {
                    Text(localizer.string("detail.rawKeyLabel"))
                        .lineLimit(1)

                    Text(rawKeyText)
                        .font(.system(size: 12, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .help(rawKeyText)
                }
            }

            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .temperatureCardSurface(cornerRadius: 9, style: .prominentBanner)
    }

    private func rangeLabel(_ range: TemperatureHistoryRange, localizer: AppLocalizer) -> String {
        localizer.shortRangeLabel(range)
    }

    private var detailQueryKey: DetailQueryKey {
        DetailQueryKey(
            sessionID: runtime.currentSession?.id,
            domain: descriptor.domain,
            metricName: effectiveSelectedMetricName,
            range: selectedRange,
            historyRevision: runtime.historyRevision
        )
    }

    private var effectiveSelectedMetricName: String {
        descriptor.resolvedDetailMetricName(selectedMetricName)
    }

    private func localizedDetailOptionLabel(for metricName: String, localizer: AppLocalizer) -> String {
        descriptor.localizedDetailOptionLabel(for: metricName, localizer: localizer)
    }
}

private struct DetailStatCardView: View {
    @Environment(\.colorScheme) private var colorScheme

    let card: TemperatureDetailStatCard

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: card.iconName)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .symbolRenderingMode(.hierarchical)

                Text(card.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let badgeText = card.badgeText {
                    Text(badgeText)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme), in: Capsule())
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TemperatureStyledText(
                    text: card.primaryText,
                    numberSize: card.primaryFontSize,
                    numberWeight: .semibold,
                    numberDesign: .rounded
                )
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                Spacer(minLength: 4)

                if let secondaryText = card.secondaryText {
                    TemperatureStyledText(
                        text: secondaryText,
                        numberSize: 11.5,
                        numberWeight: .regular
                    )
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(secondaryText)
                }
            }
            .frame(minHeight: 24)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .temperatureCardSurface(cornerRadius: 10, style: .card)
    }
}

struct TemperatureDetailStatCard: Identifiable, Equatable {
    enum Kind: String, CaseIterable, Equatable {
        case current
        case maximum
        case minimum
        case average
        case peakTime
        case source
    }

    let kind: Kind
    let iconName: String
    let title: String
    let badgeText: String?
    let primaryText: String
    let primaryFontSize: CGFloat
    let secondaryText: String?

    var id: Kind { kind }
}

struct TemperatureDetailSnapshot: Equatable {
    let title: String
    let currentValueText: String
    let statusText: String
    let isHealthy: Bool
    let sampleSummaryText: String
    let maximumText: String
    let minimumText: String
    let averageText: String
    let peakTimeText: String
    let sourceText: String
    let rawKeyText: String?
    let trendFallbackText: String
    let statCards: [TemperatureDetailStatCard]

    func card(_ kind: TemperatureDetailStatCard.Kind) -> TemperatureDetailStatCard? {
        statCards.first(where: { $0.kind == kind })
    }

    init(
        descriptor: TemperatureMetricDescriptor,
        selectedMetricName: String? = nil,
        series: TemperatureSeries?,
        currentSample: TemperatureSample?,
        currentCapability: TemperatureCapability?,
        lastValidSample: TemperatureSample?,
        fallbackText: String,
        settings: AppSettings,
        localizer: AppLocalizer = .english,
        selectedRange: TemperatureHistoryRange = .oneHour,
        referenceNow: Date? = nil
    ) {
        let canonicalDescriptor = TemperatureMetricCatalog.overviewMetrics.first(where: { $0.domain == descriptor.domain }) ?? descriptor
        let resolvedMetricName = canonicalDescriptor.resolvedDetailMetricName(selectedMetricName ?? descriptor.metricName)
        let metricTitle = canonicalDescriptor.localizedTitle(localizer)
        let optionSuffix = canonicalDescriptor.detailMetricOptions.count > 1
            ? canonicalDescriptor.localizedDetailOptionLabel(for: resolvedMetricName, localizer: localizer)
            : nil
        self.title = optionSuffix.map { "\(metricTitle) \($0)" } ?? metricTitle
        let resolvedCurrentValueText = TemperatureFormatter.valueText(
            sample: currentSample,
            lastValidSample: lastValidSample,
            unit: settings.temperatureUnit
        )
        currentValueText = resolvedCurrentValueText
        let liveStatus = TemperatureFormatter.statusText(
            sample: currentSample,
            capability: currentCapability,
            localizer: localizer
        )
        let resolvedStatusText = liveStatus == localizer.string("status.waiting") ? fallbackText : liveStatus
        statusText = resolvedStatusText
        let resolvedIsHealthy = currentSample?.quality == .valid
        isHealthy = resolvedIsHealthy
        sourceText = TemperatureFormatter.sourceText(sample: currentSample, capability: currentCapability)
        rawKeyText = TemperatureFormatter.rawKeyText(sample: currentSample, capability: currentCapability)

        let resolvedMaximumText: String
        let resolvedMinimumText: String
        let resolvedAverageText: String
        let resolvedPeakTimeText: String

        if let series {
            let validSampleCount = series.statistics.validSampleCount
            sampleSummaryText = Self.sampleSummaryText(
                validSampleCount: validSampleCount,
                localizer: localizer
            )
            resolvedMaximumText = Self.formatValue(series.statistics.maximumCelsius, unit: settings.temperatureUnit)
            resolvedMinimumText = Self.formatValue(series.statistics.minimumCelsius, unit: settings.temperatureUnit)
            resolvedAverageText = Self.formatValue(series.statistics.averageCelsius, unit: settings.temperatureUnit)
            resolvedPeakTimeText = TemperatureTimestampFormatter.shortTimeText(series.statistics.peakAt, locale: localizer.locale)
            trendFallbackText = validSampleCount == 0 ? localizer.string("detail.noSamplesInSelectedRange") : fallbackText
        } else {
            sampleSummaryText = fallbackText
            resolvedMaximumText = "--"
            resolvedMinimumText = "--"
            resolvedAverageText = "--"
            resolvedPeakTimeText = "--"
            trendFallbackText = fallbackText
        }

        maximumText = resolvedMaximumText
        minimumText = resolvedMinimumText
        averageText = resolvedAverageText
        peakTimeText = resolvedPeakTimeText

        let effectiveCurrentSample: TemperatureSample?
        if let currentSample, currentSample.quality == .valid, currentSample.valueCelsius != nil {
            effectiveCurrentSample = currentSample
        } else if let currentSample, currentSample.quality == .stale, let lastValidSample, lastValidSample.valueCelsius != nil {
            effectiveCurrentSample = lastValidSample
        } else {
            effectiveCurrentSample = nil
        }
        let effectiveCurrentCelsius = effectiveCurrentSample?.valueCelsius
        let resolvedReferenceNow = referenceNow ?? [currentSample?.timestamp, series?.samples.last?.timestamp].compactMap { $0 }.max()

        let currentSecondaryText: String? = effectiveCurrentSample.map { sample in
            localizer.string(
                "detail.updatedAt",
                TemperatureTimestampFormatter.shortTimeText(sample.timestamp, locale: localizer.locale)
            )
        }

        let maxBadgeText: String?
        if let maxC = series?.statistics.maximumCelsius, let avgC = series?.statistics.averageCelsius {
            maxBadgeText = TemperatureFormatter.signedDeltaText(
                fromCelsius: avgC,
                toCelsius: maxC,
                unit: settings.temperatureUnit
            )
        } else {
            maxBadgeText = nil
        }

        let maxSecondaryText: String?
        if let maxC = series?.statistics.maximumCelsius {
            if let curC = effectiveCurrentCelsius {
                let diff = TemperatureFormatter.signedDeltaValue(
                    fromCelsius: curC,
                    toCelsius: maxC,
                    unit: settings.temperatureUnit
                )
                maxSecondaryText = diff == 0
                    ? localizer.string("detail.atPeakNow")
                    : localizer.string(
                        "detail.vsCurrent",
                        TemperatureFormatter.signedDeltaText(
                            fromCelsius: curC,
                            toCelsius: maxC,
                            unit: settings.temperatureUnit
                        )
                    )
            } else if let avgC = series?.statistics.averageCelsius {
                maxSecondaryText = localizer.string(
                    "detail.vsAverage",
                    TemperatureFormatter.signedDeltaText(
                        fromCelsius: avgC,
                        toCelsius: maxC,
                        unit: settings.temperatureUnit
                    )
                )
            } else {
                maxSecondaryText = nil
            }
        } else {
            maxSecondaryText = nil
        }

        let minBadgeText: String?
        if let minC = series?.statistics.minimumCelsius, let avgC = series?.statistics.averageCelsius {
            minBadgeText = TemperatureFormatter.signedDeltaText(
                fromCelsius: avgC,
                toCelsius: minC,
                unit: settings.temperatureUnit
            )
        } else {
            minBadgeText = nil
        }

        let minSecondaryText: String? = series?.statistics.minimumAt.map { minAt in
            localizer.string(
                "detail.lowAt",
                TemperatureTimestampFormatter.shortTimeText(minAt, locale: localizer.locale)
            )
        }

        let avgSecondaryText: String?
        if let maxC = series?.statistics.maximumCelsius, let minC = series?.statistics.minimumCelsius {
            avgSecondaryText = localizer.string(
                "detail.spread",
                TemperatureFormatter.spreadText(
                    maximumCelsius: maxC,
                    minimumCelsius: minC,
                    unit: settings.temperatureUnit
                )
            )
        } else {
            avgSecondaryText = nil
        }

        let peakBadgeText: String? = series?.statistics.maximumCelsius != nil
            ? localizer.string("detail.badge.peakValue", resolvedMaximumText)
            : nil

        let peakSecondaryText: String?
        if let peakAt = series?.statistics.peakAt, let now = resolvedReferenceNow {
            let elapsed = max(0, now.timeIntervalSince(peakAt))
            if elapsed < 60 {
                peakSecondaryText = localizer.string("detail.relative.justNow")
            } else if elapsed < 3600 {
                peakSecondaryText = localizer.string("detail.relative.minutesAgo", Int(elapsed / 60))
            } else {
                peakSecondaryText = localizer.string("detail.relative.hoursAgo", Int(elapsed / 3600))
            }
        } else {
            peakSecondaryText = nil
        }

        let sourceBadgeText: String? = (currentSample?.source ?? currentCapability?.source) != nil
            ? localizer.string("detail.badge.readOnly")
            : nil

        statCards = [
            TemperatureDetailStatCard(
                kind: .current,
                iconName: "thermometer.medium",
                title: localizer.string("detail.current"),
                badgeText: resolvedIsHealthy ? localizer.string("detail.badge.live") : resolvedStatusText,
                primaryText: resolvedCurrentValueText,
                primaryFontSize: 19,
                secondaryText: currentSecondaryText
            ),
            TemperatureDetailStatCard(
                kind: .maximum,
                iconName: "thermometer.high",
                title: localizer.string("detail.maximum"),
                badgeText: maxBadgeText,
                primaryText: resolvedMaximumText,
                primaryFontSize: 19,
                secondaryText: maxSecondaryText
            ),
            TemperatureDetailStatCard(
                kind: .minimum,
                iconName: "thermometer.low",
                title: localizer.string("detail.minimum"),
                badgeText: minBadgeText,
                primaryText: resolvedMinimumText,
                primaryFontSize: 19,
                secondaryText: minSecondaryText
            ),
            TemperatureDetailStatCard(
                kind: .average,
                iconName: "chart.line.flattrend.xyaxis",
                title: localizer.string("detail.average"),
                badgeText: localizer.shortRangeLabel(selectedRange),
                primaryText: resolvedAverageText,
                primaryFontSize: 19,
                secondaryText: avgSecondaryText
            ),
            TemperatureDetailStatCard(
                kind: .peakTime,
                iconName: "clock",
                title: localizer.string("detail.peakTime"),
                badgeText: peakBadgeText,
                primaryText: resolvedPeakTimeText,
                primaryFontSize: 19,
                secondaryText: peakSecondaryText
            ),
            TemperatureDetailStatCard(
                kind: .source,
                iconName: "sensor.tag.radiowaves.forward",
                title: localizer.string("detail.source"),
                badgeText: sourceBadgeText,
                primaryText: TemperatureFormatter.shortSourceText(sample: currentSample, capability: currentCapability),
                primaryFontSize: 18,
                secondaryText: TemperatureFormatter.detailedSourceText(sample: currentSample, capability: currentCapability)
            ),
        ]
    }

    init(domainTitle: String, series: TemperatureSeries?, fallbackText: String) {
        self.init(
            descriptor: TemperatureMetricDescriptor(
                id: series?.domain ?? .cpu,
                domain: series?.domain ?? .cpu,
                metricName: series?.metricName ?? TemperatureMetricName.cpuHottest,
                averageMetricName: nil,
                menuBarMetric: nil,
                isMVPCompatibilityRequired: false
            ),
            series: series,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: fallbackText,
            settings: .default,
            localizer: .english
        )
    }

    private static func formatValue(_ value: Double?, unit: TemperatureUnit) -> String {
        guard let value else {
            return "--"
        }
        return TemperatureFormatter.text(celsius: value, unit: unit)
    }

    private static func sampleSummaryText(validSampleCount: Int, localizer: AppLocalizer) -> String {
        let key = validSampleCount == 1 ? "detail.sampleCount.one" : "detail.sampleCount.other"
        return localizer.string(key, validSampleCount)
    }
}

private struct DetailQueryKey: Equatable {
    let sessionID: UUID?
    let domain: TemperatureDomain
    let metricName: String
    let range: TemperatureHistoryRange
    let historyRevision: Int
}
