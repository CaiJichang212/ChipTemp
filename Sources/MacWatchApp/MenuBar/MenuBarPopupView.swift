import MacWatchCore
import SwiftUI

struct MenuBarPopupRowModel: Identifiable, Equatable {
    let id: TemperatureDomain
    let title: String
    let valueText: String?
    let averageValueText: String?
    let statusText: String?
    let reasonText: String?
    let isStale: Bool
    let thermalLevel: TemperatureThermalLevel?

    init(row: TemperatureOverviewSnapshot.Row) {
        id = row.domain
        title = row.title
        valueText = row.primaryValueText
        averageValueText = row.averageValueText
        statusText = row.abnormalStatusText
        reasonText = row.reasonText
        isStale = row.isStale
        thermalLevel = row.primaryThermalLevel
    }
}

struct MenuBarPopupView: View {
    @ObservedObject private var liveStore: LiveTemperatureViewStore
    @ObservedObject private var settingsStore: AppSettingsViewStore
    @Environment(\.colorScheme) private var colorScheme

    let openDashboard: () -> Void
    let openCompatibility: () -> Void
    let openSettings: () -> Void
    let quitApplication: () -> Void
    let openMetricDetail: (TemperatureDomain) -> Void

    init(
        runtime: MacWatchRuntime,
        openDashboard: @escaping () -> Void,
        openCompatibility: @escaping () -> Void,
        openSettings: @escaping () -> Void,
        quitApplication: @escaping () -> Void,
        openMetricDetail: @escaping (TemperatureDomain) -> Void = { _ in }
    ) {
        self._liveStore = ObservedObject(wrappedValue: runtime.liveViewStore)
        self._settingsStore = ObservedObject(wrappedValue: runtime.settingsViewStore)
        self.openDashboard = openDashboard
        self.openCompatibility = openCompatibility
        self.openSettings = openSettings
        self.quitApplication = quitApplication
        self.openMetricDetail = openMetricDetail
    }

    var body: some View {
        let localizer = settingsStore.localizer
        let snapshot = TemperatureOverviewSnapshot(
            liveState: liveStore.liveState,
            settings: settingsStore.settings,
            localizer: localizer
        )
        let rows = snapshot.rows.map(MenuBarPopupRowModel.init)
        let updatedAtText = TemperatureTimestampFormatter.shortTimeText(snapshot.updatedAt, locale: localizer.locale)
        let isChinese = localizer.locale.identifier.lowercased().hasPrefix("zh")
        let popupWidth: CGFloat = isChinese ? 224 : 246

        VStack(alignment: .leading, spacing: 8) {
            headerSection(snapshot: snapshot, updatedAtText: updatedAtText, localizer: localizer)

            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    MenuBarPopupMetricRowView(
                        row: row,
                        localizer: localizer,
                        action: { openMetricDetail(row.id) }
                    )

                    if index < rows.count - 1 {
                        Divider()
                            .opacity(colorScheme == .dark ? 0.75 : 0.85)
                            .padding(.horizontal, 9)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .temperatureCardSurface(cornerRadius: 8, style: .popoverRecessedBlur)

            footerSection(localizer: localizer)
        }
        .padding(10)
        .frame(width: popupWidth)
        .onAppear {
            AcceptanceCoordinator.shared.recordViewAppeared(.popup)
        }
    }

    private func headerSection(
        snapshot: TemperatureOverviewSnapshot,
        updatedAtText: String,
        localizer: AppLocalizer
    ) -> some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TemperatureStyledText(
                    text: snapshot.hottestValueText,
                    numberSize: 25,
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
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

                if let hottestDomainTitle = snapshot.hottestDomainTitle {
                    Text(hottestDomainTitle)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme))
                        )
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 2) {
                Text(localizer.string("popup.currentHottest"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(localizer.string("popup.updated", updatedAtText))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
    }

    private func footerSection(localizer: AppLocalizer) -> some View {
        HStack(spacing: 6) {
            MenuBarPopupActionButton(title: localizer.string("popup.dashboard"), action: openDashboard)
            MenuBarPopupActionButton(title: localizer.string("popup.compatibility"), action: openCompatibility)
            Spacer(minLength: 2)
            MenuBarPopupActionButton(title: localizer.string("popup.settings"), action: openSettings)
            MenuBarPopupActionButton(title: localizer.string("popup.quit"), isDestructive: true, action: quitApplication)
        }
    }
}

private struct MenuBarPopupMetricRowView: View {
    let row: MenuBarPopupRowModel
    let localizer: AppLocalizer
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: TemperatureDomainIcon.systemName(for: row.id))
                        .font(.system(size: 12))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: 15, alignment: .center)

                    HStack(spacing: 5) {
                        Text(row.title)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if let averageValueText = row.averageValueText {
                            TemperatureStyledText(
                                text: localizer.string("popup.averageCompact", averageValueText),
                                numberSize: 10,
                                numberWeight: .medium
                            )
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(TemperatureSurfaceTokens.subtlePillFill(for: colorScheme))
                            )
                        }
                    }

                    Spacer(minLength: 4)

                    if let valueText = row.valueText {
                        TemperatureStyledText(
                            text: valueText,
                            numberSize: 13.5,
                            numberWeight: .semibold,
                            numberDesign: .rounded
                        )
                        .foregroundStyle(
                            TemperatureThermalPalette.foregroundColor(
                                level: row.thermalLevel,
                                colorScheme: colorScheme,
                                isStale: row.isStale,
                                fallback: .primary
                            )
                        )
                        .frame(minWidth: 38, alignment: .trailing)
                        .lineLimit(1)
                    } else if let statusText = row.statusText {
                        TemperatureStatusBadge(
                            text: statusText,
                            tone: row.isStale ? .warning : .neutral
                        )
                    }
                }

                if row.valueText == nil, let reasonText = row.reasonText {
                    Text(reasonText)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.leading, 21)
                        .help(reasonText)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isHovered
                    ? (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
                    : Color.clear
            )
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.12), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct MenuBarPopupActionButton: View {
    let title: String
    var isDestructive: Bool = false
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        Button(role: isDestructive ? .destructive : nil, action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(
                    isDestructive
                        ? Color(nsColor: .systemRed).opacity(isHovered ? 1.0 : 0.88)
                        : (isHovered ? Color.primary : Color.secondary)
                )
                .lineLimit(1)
                .padding(.horizontal, 4.5)
                .padding(.vertical, 3.5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            isHovered
                                ? (
                                    isDestructive
                                        ? Color(nsColor: .systemRed).opacity(colorScheme == .dark ? 0.16 : 0.12)
                                        : (colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06))
                                )
                                : Color.clear
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .animation(.easeOut(duration: 0.12), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
