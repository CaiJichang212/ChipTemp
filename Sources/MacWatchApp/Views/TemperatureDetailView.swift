import MacWatchCore
import SwiftUI

struct TemperatureDetailView: View {
    private static let detailChartMaxPoints = 300

    private let runtime: MacWatchRuntime
    @ObservedObject private var settingsStore: AppSettingsViewStore
    @ObservedObject private var historyStore: HistoryRevisionViewStore

    let descriptor: TemperatureMetricDescriptor
    @State private var selectedRange: TemperatureHistoryRange = .oneHour
    @State private var selectedMetricName: String
    @State private var hasAppliedDefaultRange = false
    @State private var series: TemperatureSeries?
    @State private var loadedXDomain: ClosedRange<Date>?

    init(runtime: MacWatchRuntime, descriptor: TemperatureMetricDescriptor) {
        self.runtime = runtime
        self._settingsStore = ObservedObject(wrappedValue: runtime.settingsViewStore)
        self._historyStore = ObservedObject(wrappedValue: runtime.historyViewStore)
        self.descriptor = descriptor
        _selectedMetricName = State(initialValue: descriptor.metricName)
    }

    init(runtime: MacWatchRuntime, domain: TemperatureDomain) {
        self.init(runtime: runtime, descriptor: TemperatureMetricCatalog.requiredMetric(for: domain))
    }

    var body: some View {
        let localizer = settingsStore.localizer
        let settings = settingsStore.settings
        let chartTitle = descriptor.localizedTitle(localizer)
        let chartFallbackText = localizer.string("detail.noHistoryInRange")

        VStack(alignment: .leading, spacing: 14) {
            TemperatureDetailLiveSection(
                runtime: runtime,
                liveStore: runtime.liveViewStore,
                settings: settings,
                localizer: localizer,
                descriptor: descriptor,
                selectedMetricName: $selectedMetricName,
                selectedRange: $selectedRange,
                series: series
            )

            TemperatureTrendView(
                title: localizer.string("detail.trendTitle", chartTitle),
                series: series,
                fallbackText: chartFallbackText,
                unit: settings.temperatureUnit,
                localizer: localizer,
                fillsAvailableHeight: true,
                xDomain: loadedXDomain,
                domain: descriptor.domain,
                thermalLevel: resolvedSeriesThermalLevel(for: series)
            )
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle(chartTitle)
        .task {
            guard hasAppliedDefaultRange == false else {
                return
            }
            selectedRange = settingsStore.settings.defaultTrendRange
            hasAppliedDefaultRange = true
        }
        .onChange(of: descriptor) { newDescriptor in
            selectedMetricName = newDescriptor.metricName
            series = nil
            loadedXDomain = nil
        }
        .task(id: detailQueryKey) {
            let expectedKey = detailQueryKey
            let queryNow = Date()
            let loaded = await runtime.loadSeries(
                domain: descriptor.domain,
                metricName: effectiveSelectedMetricName,
                range: selectedRange,
                maxPoints: Self.detailChartMaxPoints
            )
            guard Task.isCancelled == false, expectedKey == detailQueryKey else {
                return
            }
            series = loaded
            let anchorNow = max(queryNow, loaded?.samples.last?.timestamp ?? .distantPast)
            loadedXDomain = TemperatureTrendAxisDomain.xDomain(
                range: selectedRange,
                sessionStartedAt: runtime.currentSession?.startedAt,
                now: anchorNow
            )
        }
    }

    private func resolvedSeriesThermalLevel(for series: TemperatureSeries?) -> TemperatureThermalLevel? {
        if let latestCelsius = series?.samples.last(where: { $0.quality == .valid && $0.valueCelsius != nil })?.valueCelsius {
            return TemperatureThermalLevel.resolve(celsius: latestCelsius, domain: descriptor.domain)
        }
        return nil
    }

    private var detailQueryKey: DetailQueryKey {
        DetailQueryKey(
            sessionID: runtime.currentSession?.id,
            domain: descriptor.domain,
            metricName: effectiveSelectedMetricName,
            range: selectedRange,
            historyRevision: historyStore.revision(for: descriptor.domain)
        )
    }

    private var effectiveSelectedMetricName: String {
        descriptor.resolvedDetailMetricName(selectedMetricName)
    }
}

private struct TemperatureDetailLiveSection: View {
    let runtime: MacWatchRuntime
    @ObservedObject var liveStore: LiveTemperatureViewStore
    let settings: AppSettings
    let localizer: AppLocalizer
    let descriptor: TemperatureMetricDescriptor
    @Binding var selectedMetricName: String
    @Binding var selectedRange: TemperatureHistoryRange
    let series: TemperatureSeries?

    var body: some View {
        let effectiveSelectedMetricName = descriptor.resolvedDetailMetricName(selectedMetricName)
        let fallback = TemperatureOverviewSnapshot(
            liveState: liveStore.liveState,
            settings: settings,
            localizer: localizer
        )
        .rows
        .first(where: { $0.domain == descriptor.domain })?
        .abnormalStatusText ?? localizer.string("status.waiting")
        let referenceNow = max(liveStore.liveState?.updatedAt ?? Date(), series?.samples.last?.timestamp ?? .distantPast)
        let snapshot = TemperatureDetailSnapshot(
            descriptor: descriptor,
            selectedMetricName: effectiveSelectedMetricName,
            series: series,
            currentSample: liveStore.liveState?.samplesByMetricName[effectiveSelectedMetricName],
            currentCapability: liveStore.liveState?.capabilitiesByDomain[descriptor.domain],
            lastValidSample: liveStore.liveState?.lastValidSamplesByMetricName[effectiveSelectedMetricName],
            fallbackText: fallback,
            settings: settings,
            localizer: localizer,
            selectedRange: selectedRange,
            referenceNow: referenceNow,
            realtimeIntervalSeconds: Int(runtime.effectiveRealtimeInterval(for: descriptor.domain))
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
                                Text(descriptor.localizedDetailOptionLabel(for: option.metricName, localizer: localizer))
                                    .tag(option.metricName)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .controlSize(.regular)
                        .fixedSize()
                    }

                    Picker(localizer.string("detail.range"), selection: $selectedRange) {
                        ForEach(TemperatureHistoryRange.allCases, id: \.self) { range in
                            Text(localizer.shortRangeLabel(range)).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.regular)
                    .fixedSize()
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(minimum: 150), spacing: 10), count: 3),
                spacing: 10
            ) {
                ForEach(snapshot.statCards) { card in
                    DetailStatCardView(card: card)
                }
            }
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)

            DetailMetaBarView(items: snapshot.metaItems)
        }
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
                .foregroundStyle(
                    TemperatureThermalPalette.foregroundColor(
                        level: card.thermalLevel,
                        colorScheme: colorScheme,
                        isStale: card.isStaleValue,
                        fallback: card.primaryText.hasPrefix("--") ? .secondary : .primary
                    )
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

private struct DetailMetaBarView: View {
    @Environment(\.colorScheme) private var colorScheme

    let items: [TemperatureDetailMetaItem]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.11 : 0.08))
                        .frame(width: 1)
                        .padding(.vertical, 8)
                }

                metaCell(for: item)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .temperatureCardSurface(cornerRadius: 10, style: .prominentBanner)
    }

    private func metaCell(for item: TemperatureDetailMetaItem) -> some View {
        let accent = accentColor(for: item.tone)

        return HStack(alignment: .center, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(accent.opacity(colorScheme == .dark ? 0.16 : 0.12))
                    .frame(width: 26, height: 26)

                Image(systemName: item.iconName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if item.isMonospacedCode {
                    Text(item.valueText)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            TemperatureSurfaceTokens.subtlePillFill(for: colorScheme),
                            in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                        )
                        .help(item.valueText)
                } else if item.kind == .status {
                    Text(item.valueText)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(statusTextColor(for: item.tone))
                        .lineLimit(1)
                } else {
                    Text(item.valueText)
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(item.isPlaceholder ? HierarchicalShapeStyle.tertiary : .primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private func accentColor(for tone: TemperatureDetailMetaItem.Tone) -> Color {
        switch tone {
        case .info:
            return colorScheme == .dark
                ? Color(red: 0.30, green: 0.72, blue: 0.98)
                : Color(red: 0.05, green: 0.48, blue: 0.80)
        case .healthy:
            return TemperatureThermalPalette.color(for: .normal, colorScheme: colorScheme)
        case .warning:
            return TemperatureThermalPalette.color(for: .warm, colorScheme: colorScheme)
        case .indigo:
            return colorScheme == .dark
                ? Color(red: 0.56, green: 0.58, blue: 1.00)
                : Color(red: 0.36, green: 0.34, blue: 0.82)
        case .copper:
            return colorScheme == .dark
                ? Color(red: 1.00, green: 0.48, blue: 0.25)
                : Color(red: 0.88, green: 0.36, blue: 0.16)
        case .neutral:
            return .secondary
        }
    }

    private func statusTextColor(for tone: TemperatureDetailMetaItem.Tone) -> Color {
        switch tone {
        case .healthy:
            return TemperatureThermalPalette.color(for: .normal, colorScheme: colorScheme)
        case .warning:
            return TemperatureThermalPalette.color(for: .warm, colorScheme: colorScheme)
        case .info, .indigo, .copper, .neutral:
            return .secondary
        }
    }
}

struct TemperatureDetailMetaItem: Identifiable, Equatable {
    enum Kind: String, CaseIterable, Equatable {
        case samplingInterval
        case status
        case samplesInRange
        case rawKey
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
    let isMonospacedCode: Bool
    let isPlaceholder: Bool
    let tone: Tone

    var id: Kind { kind }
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
    let thermalLevel: TemperatureThermalLevel?
    let isStaleValue: Bool

    var id: Kind { kind }

    init(
        kind: Kind,
        iconName: String,
        title: String,
        badgeText: String?,
        primaryText: String,
        primaryFontSize: CGFloat,
        secondaryText: String?,
        thermalLevel: TemperatureThermalLevel? = nil,
        isStaleValue: Bool = false
    ) {
        self.kind = kind
        self.iconName = iconName
        self.title = title
        self.badgeText = badgeText
        self.primaryText = primaryText
        self.primaryFontSize = primaryFontSize
        self.secondaryText = secondaryText
        self.thermalLevel = thermalLevel
        self.isStaleValue = isStaleValue
    }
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
    let currentThermalLevel: TemperatureThermalLevel?
    let chartThermalLevel: TemperatureThermalLevel?
    let statCards: [TemperatureDetailStatCard]
    let metaItems: [TemperatureDetailMetaItem]

    func card(_ kind: TemperatureDetailStatCard.Kind) -> TemperatureDetailStatCard? {
        statCards.first(where: { $0.kind == kind })
    }

    func metaItem(_ kind: TemperatureDetailMetaItem.Kind) -> TemperatureDetailMetaItem? {
        metaItems.first(where: { $0.kind == kind })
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
        referenceNow: Date? = nil,
        realtimeIntervalSeconds: Int = 5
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
        let resolvedRawKeyText = TemperatureFormatter.rawKeyText(sample: currentSample, capability: currentCapability)
        rawKeyText = resolvedRawKeyText

        let resolvedSampleSummaryText: String
        let resolvedMaximumText: String
        let resolvedMinimumText: String
        let resolvedAverageText: String
        let resolvedPeakTimeText: String

        if let series {
            let validSampleCount = series.statistics.validSampleCount
            resolvedSampleSummaryText = Self.sampleSummaryText(
                validSampleCount: validSampleCount,
                localizer: localizer
            )
            resolvedMaximumText = Self.formatValue(series.statistics.maximumCelsius, unit: settings.temperatureUnit)
            resolvedMinimumText = Self.formatValue(series.statistics.minimumCelsius, unit: settings.temperatureUnit)
            resolvedAverageText = Self.formatValue(series.statistics.averageCelsius, unit: settings.temperatureUnit)
            resolvedPeakTimeText = TemperatureTimestampFormatter.shortTimeText(series.statistics.peakAt, locale: localizer.locale)
            trendFallbackText = validSampleCount == 0 ? localizer.string("detail.noSamplesInSelectedRange") : fallbackText
        } else {
            resolvedSampleSummaryText = fallbackText
            resolvedMaximumText = "--"
            resolvedMinimumText = "--"
            resolvedAverageText = "--"
            resolvedPeakTimeText = "--"
            trendFallbackText = fallbackText
        }

        sampleSummaryText = resolvedSampleSummaryText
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
        let resolvedCurrentThermalLevel = effectiveCurrentCelsius.map {
            TemperatureThermalLevel.resolve(celsius: $0, domain: canonicalDescriptor.domain)
        }
        currentThermalLevel = resolvedCurrentThermalLevel
        chartThermalLevel = resolvedCurrentThermalLevel
            ?? series?.samples.last(where: { $0.quality == .valid && $0.valueCelsius != nil })?.valueCelsius.map {
                TemperatureThermalLevel.resolve(celsius: $0, domain: canonicalDescriptor.domain)
            }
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
                secondaryText: currentSecondaryText,
                thermalLevel: resolvedCurrentThermalLevel,
                isStaleValue: currentSample?.quality == .stale
            ),
            TemperatureDetailStatCard(
                kind: .maximum,
                iconName: "thermometer.high",
                title: localizer.string("detail.maximum"),
                badgeText: maxBadgeText,
                primaryText: resolvedMaximumText,
                primaryFontSize: 19,
                secondaryText: maxSecondaryText,
                thermalLevel: series?.statistics.maximumCelsius.map {
                    TemperatureThermalLevel.resolve(celsius: $0, domain: canonicalDescriptor.domain)
                }
            ),
            TemperatureDetailStatCard(
                kind: .minimum,
                iconName: "thermometer.low",
                title: localizer.string("detail.minimum"),
                badgeText: minBadgeText,
                primaryText: resolvedMinimumText,
                primaryFontSize: 19,
                secondaryText: minSecondaryText,
                thermalLevel: series?.statistics.minimumCelsius.map {
                    TemperatureThermalLevel.resolve(celsius: $0, domain: canonicalDescriptor.domain)
                }
            ),
            TemperatureDetailStatCard(
                kind: .average,
                iconName: "chart.line.flattrend.xyaxis",
                title: localizer.string("detail.average"),
                badgeText: localizer.shortRangeLabel(selectedRange),
                primaryText: resolvedAverageText,
                primaryFontSize: 19,
                secondaryText: avgSecondaryText,
                thermalLevel: series?.statistics.averageCelsius.map {
                    TemperatureThermalLevel.resolve(celsius: $0, domain: canonicalDescriptor.domain)
                }
            ),
            TemperatureDetailStatCard(
                kind: .peakTime,
                iconName: "clock",
                title: localizer.string("detail.peakTime"),
                badgeText: peakBadgeText,
                primaryText: resolvedPeakTimeText,
                primaryFontSize: 19,
                secondaryText: peakSecondaryText,
                thermalLevel: nil,
                isStaleValue: false
            ),
            TemperatureDetailStatCard(
                kind: .source,
                iconName: "rectangle.connected.to.line.below",
                title: localizer.string("detail.source"),
                badgeText: sourceBadgeText,
                primaryText: TemperatureFormatter.shortSourceText(sample: currentSample, capability: currentCapability),
                primaryFontSize: 18,
                secondaryText: TemperatureFormatter.detailedSourceText(sample: currentSample, capability: currentCapability),
                thermalLevel: nil,
                isStaleValue: false
            ),
        ]

        let statusIconName: String
        let statusTone: TemperatureDetailMetaItem.Tone
        if currentSample?.quality == .valid {
            statusIconName = "checkmark.circle.fill"
            statusTone = .healthy
        } else if currentSample?.quality == .stale {
            statusIconName = "clock.badge.exclamationmark"
            statusTone = .warning
        } else if currentSample?.quality == .readFailed
            || (currentSample == nil && currentCapability?.supported == true && currentCapability?.readable == false)
        {
            statusIconName = "exclamationmark.triangle.fill"
            statusTone = .warning
        } else if currentSample?.quality == .unsupported
            || (currentSample == nil && currentCapability?.supported == false)
        {
            statusIconName = "minus.circle.fill"
            statusTone = .neutral
        } else {
            statusIconName = "ellipsis.circle"
            statusTone = .neutral
        }

        let validCount = series?.statistics.validSampleCount ?? 0
        metaItems = [
            TemperatureDetailMetaItem(
                kind: .samplingInterval,
                iconName: "timer",
                label: localizer.string("detail.meta.interval"),
                valueText: localizer.string("detail.meta.intervalValue", realtimeIntervalSeconds),
                isMonospacedCode: false,
                isPlaceholder: false,
                tone: .info
            ),
            TemperatureDetailMetaItem(
                kind: .status,
                iconName: statusIconName,
                label: localizer.string("detail.meta.status"),
                valueText: resolvedStatusText,
                isMonospacedCode: false,
                isPlaceholder: false,
                tone: statusTone
            ),
            TemperatureDetailMetaItem(
                kind: .samplesInRange,
                iconName: "waveform.path.ecg",
                label: localizer.string("detail.meta.samples"),
                valueText: resolvedSampleSummaryText,
                isMonospacedCode: false,
                isPlaceholder: validCount == 0,
                tone: validCount > 0 ? .indigo : .neutral
            ),
            TemperatureDetailMetaItem(
                kind: .rawKey,
                iconName: "tag",
                label: localizer.string("detail.rawKeyLabel"),
                valueText: resolvedRawKeyText ?? "—",
                isMonospacedCode: resolvedRawKeyText != nil,
                isPlaceholder: resolvedRawKeyText == nil,
                tone: resolvedRawKeyText != nil ? .copper : .neutral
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
