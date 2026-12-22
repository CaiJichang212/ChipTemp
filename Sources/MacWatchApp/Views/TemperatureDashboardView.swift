import MacWatchCore
import SwiftUI

struct TemperatureDashboardView: View {
    @Environment(\.colorScheme) private var colorScheme
    private let runtime: MacWatchRuntime
    @ObservedObject private var liveStore: LiveTemperatureViewStore
    @ObservedObject private var settingsStore: AppSettingsViewStore
    @ObservedObject private var historyStore: HistoryRevisionViewStore

    let onSelectMetric: (TemperatureDomain) -> Void
    let onOpenCompatibility: () -> Void

    @State private var trendDomain: TemperatureDomain = .cpu
    @State private var trendSeries: TemperatureSeries?

    init(
        runtime: MacWatchRuntime,
        onSelectMetric: @escaping (TemperatureDomain) -> Void,
        onOpenCompatibility: @escaping () -> Void
    ) {
        self.runtime = runtime
        self._liveStore = ObservedObject(wrappedValue: runtime.liveViewStore)
        self._settingsStore = ObservedObject(wrappedValue: runtime.settingsViewStore)
        self._historyStore = ObservedObject(wrappedValue: runtime.historyViewStore)
        self.onSelectMetric = onSelectMetric
        self.onOpenCompatibility = onOpenCompatibility
    }

    var body: some View {
        let localizer = settingsStore.localizer
        let snapshot = TemperatureOverviewSnapshot(
            liveState: liveStore.liveState,
            settings: settingsStore.settings,
            localizer: localizer
        )

        VStack(alignment: .leading, spacing: 12) {
            summaryBanner(snapshot: snapshot, localizer: localizer)
                .fixedSize(horizontal: false, vertical: true)
            metricGrid(snapshot: snapshot, localizer: localizer)
                .fixedSize(horizontal: false, vertical: true)
            trendSummary(
                snapshot: snapshot,
                descriptor: selectedDescriptor,
                localizer: localizer
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            unavailableCard(snapshot: snapshot, localizer: localizer)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle(localizer.string("dashboard.title"))
        .onAppear {
            AcceptanceCoordinator.shared.recordViewAppeared(.dashboard)
        }
        .task(id: trendQueryKey) {
            let expectedKey = trendQueryKey
            let loaded = await runtime.loadSeries(
                domain: selectedDescriptor.domain,
                metricName: selectedDescriptor.metricName,
                range: .oneHour,
                maxPoints: 240
            )
            guard Task.isCancelled == false, expectedKey == trendQueryKey else {
                return
            }
            trendSeries = loaded
        }
    }

    private func summaryBanner(snapshot: TemperatureOverviewSnapshot, localizer: AppLocalizer) -> some View {
        let updatedText = localizer.string(
            "dashboard.updated",
            formattedTimestamp(snapshot.updatedAt, locale: localizer.locale)
        )

        return HStack(alignment: .center, spacing: 12) {
            TemperatureStyledText(
                text: snapshot.hottestValueText,
                numberSize: 30,
                numberWeight: .bold,
                numberDesign: .rounded
            )
            .foregroundStyle(
                TemperatureThermalPalette.foregroundColor(
                    level: snapshot.hottestThermalLevel,
                    colorScheme: colorScheme,
                    fallback: .secondary
                )
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(localizer.string("dashboard.currentHottestTemperature"))
                    .font(.system(size: 12.5, weight: .semibold))
                if let hottestDomainTitle = snapshot.hottestDomainTitle {
                    Text(hottestDomainTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme), in: Capsule())
                } else {
                    Text(updatedText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            Spacer(minLength: 8)

            TemperatureStatusBadge(
                text: localizer.string("dashboard.available", snapshot.availableMetricCount, snapshot.totalMetricCount),
                tone: snapshot.unavailableMetricTitles.isEmpty ? .healthy : .warning
            )

            Text(updatedText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .temperatureCardSurface(cornerRadius: 10, style: .prominentBanner)
    }

    private func metricGrid(snapshot: TemperatureOverviewSnapshot, localizer: AppLocalizer) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(minimum: 150), spacing: 10), count: 3),
            spacing: 10
        ) {
            ForEach(snapshot.rows) { row in
                Button {
                    onSelectMetric(row.domain)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: TemperatureDomainIcon.systemName(for: row.domain))
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .symbolRenderingMode(.hierarchical)

                            Text(row.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)

                            Spacer(minLength: 4)

                            Text(row.shortSourceText)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme), in: Capsule())
                        }

                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            if let primaryValueText = row.primaryValueText {
                                TemperatureStyledText(
                                    text: primaryValueText,
                                    numberSize: 20,
                                    numberWeight: .semibold,
                                    numberDesign: .rounded
                                )
                                .foregroundStyle(
                                    TemperatureThermalPalette.foregroundColor(
                                        level: row.primaryThermalLevel,
                                        colorScheme: colorScheme,
                                        isStale: row.isStale,
                                        fallback: .primary
                                    )
                                )
                                .lineLimit(1)

                                Spacer(minLength: 4)

                                if let averageValueText = row.averageValueText {
                                    TemperatureStyledText(
                                        text: localizer.string("popup.average", averageValueText),
                                        numberSize: 11.5,
                                        numberWeight: .regular
                                    )
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                }
                            } else if let statusText = row.abnormalStatusText {
                                TemperatureStatusBadge(text: statusText, tone: .warning)

                                if let reasonText = row.reasonText {
                                    Text(reasonText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .help(reasonText)
                                }

                                Spacer(minLength: 0)
                            }
                        }
                        .frame(minHeight: 26)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .temperatureCardSurface(cornerRadius: 10, style: .card, isInteractive: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func trendSummary(
        snapshot: TemperatureOverviewSnapshot,
        descriptor: TemperatureMetricDescriptor,
        localizer: AppLocalizer
    ) -> some View {
        let fallbackText = snapshot.rows.first(where: { $0.domain == descriptor.domain })?.abnormalStatusText
            ?? localizer.string("status.waiting")

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(localizer.string("dashboard.recentTrend1Hour"))
                    .font(.subheadline.weight(.semibold))

                Spacer()

                ViewThatFits(in: .horizontal) {
                    Picker(localizer.string("dashboard.metric"), selection: $trendDomain) {
                        ForEach(TemperatureMetricCatalog.overviewMetrics) { metric in
                            Text(metric.localizedTitle(localizer)).tag(metric.domain)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                    .fixedSize()

                    Picker(localizer.string("dashboard.metric"), selection: $trendDomain) {
                        ForEach(TemperatureMetricCatalog.overviewMetrics) { metric in
                            Text(metric.localizedTitle(localizer)).tag(metric.domain)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .controlSize(.small)
                    .fixedSize()
                }

                Button {
                    onSelectMetric(descriptor.domain)
                } label: {
                    HStack(spacing: 4) {
                        Text(localizer.string("dashboard.details"))
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                }
                .controlSize(.small)
            }

            TemperatureTrendView(
                title: descriptor.localizedTitle(localizer),
                series: trendSeries,
                fallbackText: fallbackText,
                unit: settingsStore.settings.temperatureUnit,
                localizer: localizer,
                fillsAvailableHeight: true,
                domain: descriptor.domain,
                thermalLevel: snapshot.rows.first(where: { $0.domain == descriptor.domain })?.primaryThermalLevel
            )
        }
    }

    @ViewBuilder
    private func unavailableCard(snapshot: TemperatureOverviewSnapshot, localizer: AppLocalizer) -> some View {
        if snapshot.unavailableMetricTitles.isEmpty == false {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                    .symbolRenderingMode(.hierarchical)

                Text(localizer.string("dashboard.unavailableMetrics"))
                    .font(.subheadline.weight(.medium))

                Text(snapshot.unavailableMetricTitles.joined(separator: ", "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 8)

                Button(localizer.string("navigation.compatibility")) {
                    onOpenCompatibility()
                }
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .temperatureCardSurface(cornerRadius: 10, style: .prominentBanner)
        }
    }

    private var selectedDescriptor: TemperatureMetricDescriptor {
        TemperatureMetricCatalog.requiredMetric(for: trendDomain)
    }

    private var trendQueryKey: TrendQueryKey {
        TrendQueryKey(
            sessionID: runtime.currentSession?.id,
            domain: selectedDescriptor.domain,
            metricName: selectedDescriptor.metricName,
            historyRevision: historyStore.revision(for: selectedDescriptor.domain)
        )
    }

    private func formattedTimestamp(_ timestamp: Date?, locale: Locale) -> String {
        TemperatureTimestampFormatter.shortTimeText(timestamp, locale: locale)
    }
}

private struct TrendQueryKey: Equatable {
    let sessionID: UUID?
    let domain: TemperatureDomain
    let metricName: String
    let historyRevision: Int
}
