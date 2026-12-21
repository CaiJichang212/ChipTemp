import AppKit
import MacWatchCore
import SwiftUI

struct CompatibilityView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var runtime: MacWatchRuntime

    let compact: Bool
    var onSelectMetric: ((TemperatureDomain) -> Void)? = nil

    var body: some View {
        let localizer = runtime.localizer
        let snapshot = CompatibilitySnapshot(
            liveState: runtime.liveState,
            localizer: localizer,
            deviceContext: runtime.firstRunGuideContext
        )

        if compact {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 7) {
                    Image(systemName: "checklist")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.secondary)
                        .symbolRenderingMode(.hierarchical)

                    Text(localizer.string("compatibility.title"))
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    availableBadge(snapshot: snapshot, localizer: localizer, size: .compact)
                }

                CompatibilityOverviewBarView(items: snapshot.overviewItems, compact: true)

                compatibilityTable(snapshot: snapshot, localizer: localizer, compact: true)
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: "checklist")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.secondary)
                            .symbolRenderingMode(.hierarchical)

                        Text(localizer.string("compatibility.title"))
                            .font(.system(size: 20, weight: .semibold))
                            .lineLimit(1)

                        Spacer(minLength: 8)

                        availableBadge(snapshot: snapshot, localizer: localizer, size: .regular)
                    }

                    CompatibilityOverviewBarView(items: snapshot.overviewItems, compact: false)

                    compatibilityTable(snapshot: snapshot, localizer: localizer, compact: false)
                }
                .padding(18)
                .frame(maxWidth: 920)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(localizer.string("compatibility.title"))
        }
    }

    private func availableBadge(
        snapshot: CompatibilitySnapshot,
        localizer: AppLocalizer,
        size: TemperatureStatusBadge.Size
    ) -> some View {
        let isAllHealthy = snapshot.totalCount > 0 && snapshot.healthyCount == snapshot.totalCount
        return TemperatureStatusBadge(
            text: localizer.string("dashboard.available", snapshot.healthyCount, snapshot.totalCount),
            tone: isAllHealthy ? .healthy : .warning,
            size: size
        )
    }

    private func compatibilityTable(
        snapshot: CompatibilitySnapshot,
        localizer: AppLocalizer,
        compact: Bool
    ) -> some View {
        let metrics = CompatibilityTableMetrics(
            compact: compact,
            showsDisclosure: onSelectMetric != nil
        )

        return VStack(spacing: 0) {
            HStack(spacing: metrics.columnSpacing) {
                Text(localizer.string("compatibility.column.device"))
                    .frame(minWidth: metrics.deviceMinWidth, maxWidth: .infinity, alignment: .leading)

                Text(localizer.string("compatibility.column.source"))
                    .frame(minWidth: metrics.sourceMinWidth, maxWidth: .infinity, alignment: .leading)

                Text(localizer.string("compatibility.column.rawKey"))
                    .frame(minWidth: metrics.rawKeyMinWidth, maxWidth: .infinity, alignment: .leading)

                Text(localizer.string("compatibility.column.status"))
                    .frame(width: metrics.statusWidth, alignment: .trailing)
            }
            .font(.system(size: metrics.headerFontSize, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, metrics.horizontalPadding)
            .padding(.vertical, metrics.headerVerticalPadding)
            .background(TemperatureSurfaceTokens.tableHeaderFill(for: colorScheme))

            Divider()

            ForEach(snapshot.rows) { row in
                if row.id != snapshot.rows.first?.id {
                    Divider()
                }

                CompatibilityTableRowView(
                    row: row,
                    compact: compact,
                    metrics: metrics,
                    localizer: localizer,
                    onSelect: onSelectMetric.map { handler in
                        { handler(row.domain) }
                    }
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .temperatureCardSurface(cornerRadius: 10, style: .card)
    }
}

private struct CompatibilityTableMetrics {
    let compact: Bool
    let showsDisclosure: Bool

    var columnSpacing: CGFloat { compact ? 12 : 16 }
    var horizontalPadding: CGFloat { compact ? 12 : 16 }
    var headerVerticalPadding: CGFloat { compact ? 8 : 10 }
    var rowVerticalPadding: CGFloat { compact ? 9 : 12 }
    var headerFontSize: CGFloat { compact ? 11.5 : 12 }

    var deviceMinWidth: CGFloat { compact ? 108 : 126 }
    var sourceMinWidth: CGFloat { compact ? 126 : 148 }
    var rawKeyMinWidth: CGFloat { compact ? 102 : 120 }
    var statusWidth: CGFloat {
        if compact {
            return 92
        }
        return showsDisclosure ? 114 : 98
    }
}

private struct CompatibilityOverviewBarView: View {
    @Environment(\.colorScheme) private var colorScheme

    let items: [CompatibilityOverviewItem]
    let compact: Bool

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                if item.id != items.first?.id {
                    Rectangle()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.11 : 0.08))
                        .frame(width: 1)
                        .padding(.vertical, 8)
                }

                overviewCell(for: item)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .temperatureCardSurface(cornerRadius: 10, style: .prominentBanner)
    }

    private func overviewCell(for item: CompatibilityOverviewItem) -> some View {
        let accent = accentColor(for: item.tone)
        let iconBoxSize: CGFloat = compact ? 24 : 28
        let iconCornerRadius: CGFloat = compact ? 6 : 7
        let iconFontSize: CGFloat = compact ? 12 : 13.5
        let labelFontSize: CGFloat = compact ? 10.5 : 11
        let valueFontSize: CGFloat = compact ? 12 : 13

        return HStack(alignment: .center, spacing: compact ? 8 : 9) {
            ZStack {
                RoundedRectangle(cornerRadius: iconCornerRadius, style: .continuous)
                    .fill(accent.opacity(colorScheme == .dark ? 0.16 : 0.12))
                    .frame(width: iconBoxSize, height: iconBoxSize)

                Image(systemName: item.iconName)
                    .font(.system(size: iconFontSize, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.label)
                    .font(.system(size: labelFontSize, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(item.valueText)
                    .font(.system(size: valueFontSize, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(valueForegroundColor(for: item))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(item.valueText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 8 : 10)
    }

    private func accentColor(for tone: CompatibilityOverviewItem.Tone) -> Color {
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

    private func valueForegroundColor(for item: CompatibilityOverviewItem) -> AnyShapeStyle {
        if item.isPlaceholder {
            return AnyShapeStyle(.tertiary)
        }
        if item.kind == .supportScope {
            switch item.tone {
            case .healthy:
                return AnyShapeStyle(TemperatureThermalPalette.color(for: .normal, colorScheme: colorScheme))
            case .warning:
                return AnyShapeStyle(TemperatureThermalPalette.color(for: .warm, colorScheme: colorScheme))
            case .info, .indigo, .copper, .neutral:
                return AnyShapeStyle(.secondary)
            }
        }
        return AnyShapeStyle(.primary)
    }
}

private struct CompatibilityTableRowView: View {
    @Environment(\.colorScheme) private var colorScheme

    let row: CompatibilitySnapshot.Row
    let compact: Bool
    let metrics: CompatibilityTableMetrics
    let localizer: AppLocalizer
    let onSelect: (() -> Void)?

    @State private var isHovered = false

    var body: some View {
        Group {
            if let onSelect {
                Button(action: onSelect) {
                    rowContent
                }
                .buttonStyle(.plain)
            } else {
                rowContent
            }
        }
        .background(hoverBackgroundColor)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .optionalCompatibilityContextMenu(
            onSelect: onSelect,
            rawKey: row.rawKey,
            localizer: localizer
        )
    }

    private var rowContent: some View {
        let iconBoxSize: CGFloat = compact ? 24 : 28
        let iconCornerRadius: CGFloat = compact ? 6 : 7
        let iconFontSize: CGFloat = compact ? 12.5 : 14
        let iconGap: CGFloat = compact ? 8 : 10
        let iconTint = row.isHealthy
            ? Color.accentColor
            : TemperatureThermalPalette.color(for: .warm, colorScheme: colorScheme)
        let iconFillOpacity: Double = row.isHealthy
            ? (colorScheme == .dark ? 0.16 : 0.11)
            : (colorScheme == .dark ? 0.16 : 0.12)

        return VStack(alignment: .leading, spacing: compact ? 4 : 5) {
            HStack(spacing: metrics.columnSpacing) {
                HStack(spacing: iconGap) {
                    ZStack {
                        RoundedRectangle(cornerRadius: iconCornerRadius, style: .continuous)
                            .fill(iconTint.opacity(iconFillOpacity))
                            .frame(width: iconBoxSize, height: iconBoxSize)

                        Image(systemName: TemperatureDomainIcon.systemName(for: row.domain))
                            .font(.system(size: iconFontSize, weight: .medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(iconTint)
                    }

                    Text(row.title)
                        .font(.system(size: compact ? 13 : 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                .frame(minWidth: metrics.deviceMinWidth, maxWidth: .infinity, alignment: .leading)

                Text(row.sourceText)
                    .font(.system(size: compact ? 12 : 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(minWidth: metrics.sourceMinWidth, maxWidth: .infinity, alignment: .leading)

                Group {
                    if let rawKey = row.rawKey {
                        Text(rawKey)
                            .font(.system(size: compact ? 11.5 : 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.primary.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, compact ? 7 : 8)
                            .padding(.vertical, compact ? 2.5 : 3)
                            .background(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme), in: Capsule())
                            .help(rawKey)
                    } else {
                        Text("—")
                            .font(.system(size: compact ? 12 : 13))
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(minWidth: metrics.rawKeyMinWidth, maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 8) {
                    TemperatureStatusBadge(
                        text: row.statusText,
                        tone: row.isHealthy ? .healthy : .warning,
                        size: compact ? .compact : .regular
                    )

                    if onSelect != nil {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isHovered ? .secondary : .tertiary)
                    }
                }
                .frame(width: metrics.statusWidth, alignment: .trailing)
            }

            if let abnormalReason = row.abnormalReasonText {
                Text(abnormalReason)
                    .font(.system(size: compact ? 11.5 : 12))
                    .foregroundStyle(.secondary)
                    .padding(.leading, compact ? 32 : 38)
            }
        }
        .padding(.horizontal, metrics.horizontalPadding)
        .padding(.vertical, metrics.rowVerticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hoverBackgroundColor: Color {
        guard isHovered else {
            return .clear
        }
        if onSelect != nil {
            return colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)
        }
        return colorScheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.025)
    }
}

private extension View {
    @ViewBuilder
    func optionalCompatibilityContextMenu(
        onSelect: (() -> Void)?,
        rawKey: String?,
        localizer: AppLocalizer
    ) -> some View {
        if onSelect != nil || rawKey != nil {
            contextMenu {
                if let onSelect {
                    Button(localizer.string("compatibility.action.viewDetail")) {
                        onSelect()
                    }
                }
                if let rawKey {
                    Button(localizer.string("compatibility.action.copyRawKey")) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(rawKey, forType: .string)
                    }
                }
            }
        } else {
            self
        }
    }
}
