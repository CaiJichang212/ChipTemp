import MacWatchCore
import SwiftUI

struct CompatibilityView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var runtime: MacWatchRuntime

    let compact: Bool

    var body: some View {
        let localizer = runtime.localizer
        let snapshot = CompatibilitySnapshot(liveState: runtime.liveState, localizer: localizer)

        if compact {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(localizer.string("compatibility.title"))
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    availableBadge(snapshot: snapshot, localizer: localizer)
                }

                compatibilityTable(snapshot: snapshot, localizer: localizer)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(localizer.string("compatibility.title"))
                            .font(.title3.weight(.semibold))
                        Spacer()
                        availableBadge(snapshot: snapshot, localizer: localizer)
                    }

                    compatibilityTable(snapshot: snapshot, localizer: localizer)
                }
                .padding(16)
                .frame(maxWidth: 920)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(localizer.string("compatibility.title"))
        }
    }

    private func availableBadge(
        snapshot: CompatibilitySnapshot,
        localizer: AppLocalizer
    ) -> some View {
        let isAllHealthy = snapshot.totalCount > 0 && snapshot.healthyCount == snapshot.totalCount
        return TemperatureStatusBadge(
            text: localizer.string("dashboard.available", snapshot.healthyCount, snapshot.totalCount),
            tone: isAllHealthy ? .healthy : .warning
        )
    }

    private func compatibilityTable(
        snapshot: CompatibilitySnapshot,
        localizer: AppLocalizer
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Text(localizer.string("compatibility.column.device"))
                    .frame(minWidth: 110, maxWidth: .infinity, alignment: .leading)

                Text(localizer.string("compatibility.column.source"))
                    .frame(minWidth: 136, maxWidth: .infinity, alignment: .leading)

                Text(localizer.string("compatibility.column.rawKey"))
                    .frame(minWidth: 116, maxWidth: .infinity, alignment: .leading)

                Text(localizer.string("compatibility.column.status"))
                    .frame(width: 92, alignment: .trailing)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(TemperatureSurfaceTokens.tableHeaderFill(for: colorScheme))

            Divider()

            ForEach(Array(snapshot.rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Divider()
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 16) {
                        HStack(spacing: 6) {
                            Image(systemName: TemperatureDomainIcon.systemName(for: row.domain))
                                .font(.system(size: 13))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.secondary)
                                .frame(width: 16, alignment: .center)

                            Text(row.title)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                        }
                        .frame(minWidth: 110, maxWidth: .infinity, alignment: .leading)

                        Text(row.sourceText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(minWidth: 136, maxWidth: .infinity, alignment: .leading)

                        Group {
                            if let rawKey = row.rawKey {
                                Text(rawKey)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme), in: Capsule())
                                    .help(rawKey)
                            } else {
                                Text("—")
                                    .font(.footnote)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .frame(minWidth: 116, maxWidth: .infinity, alignment: .leading)

                        TemperatureStatusBadge(
                            text: row.statusText,
                            tone: row.isHealthy ? .healthy : .warning
                        )
                        .frame(width: 92, alignment: .trailing)
                    }

                    if let abnormalReason = row.abnormalReasonText {
                        Text(abnormalReason)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 22)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .temperatureCardSurface(cornerRadius: 10, style: .card)
    }
}
