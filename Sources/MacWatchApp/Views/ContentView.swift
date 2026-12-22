import AppKit
import MacWatchCore
import SwiftUI

struct ContentView: View {
    private let runtime: MacWatchRuntime
    @ObservedObject private var settingsStore: AppSettingsViewStore
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var selection: MainWindowRoute?
    @State private var showFirstRunGuide = false
    private let windowCommandCenter = WindowCommandCenter.shared

    init(runtime: MacWatchRuntime, initialRoute: MainWindowRoute = .dashboard) {
        self.runtime = runtime
        self._settingsStore = ObservedObject(wrappedValue: runtime.settingsViewStore)
        self._selection = State(initialValue: initialRoute)
    }

    var body: some View {
        let localizer = settingsStore.localizer
        let isChinese = localizer.locale.identifier.lowercased().hasPrefix("zh")
        let sidebarWidth: CGFloat = isChinese ? 120 : 136
        let activeRoute = selection ?? .dashboard

        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(localizer.string("navigation.overview"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 2)

                    SidebarNavigationRow(
                        title: localizer.string("dashboard.title"),
                        systemImage: "rectangle.grid.2x2",
                        isSelected: activeRoute == .dashboard
                    ) {
                        selection = .dashboard
                    }

                    SidebarNavigationRow(
                        title: localizer.string("navigation.compatibility"),
                        systemImage: "checklist",
                        isSelected: activeRoute == .compatibility
                    ) {
                        selection = .compatibility
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(localizer.string("navigation.metrics"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 2)

                    ForEach(TemperatureMetricCatalog.overviewMetrics) { descriptor in
                        let route = MainWindowRoute.detail(descriptor.domain)
                        SidebarNavigationRow(
                            title: descriptor.localizedTitle(localizer),
                            systemImage: TemperatureDomainIcon.systemName(for: descriptor.domain),
                            isSelected: activeRoute == route
                        ) {
                            selection = route
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
            .frame(minWidth: sidebarWidth, maxWidth: sidebarWidth, maxHeight: .infinity, alignment: .topLeading)
            .background {
                if reduceTransparency {
                    Color(nsColor: .windowBackgroundColor)
                } else {
                    SidebarVisualEffectView()
                }
            }

            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(width: 1)

            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: 780, height: 612)
        .sheet(isPresented: $showFirstRunGuide) {
            FirstRunGuideView(
                context: runtime.firstRunGuideContext,
                initialSettings: settingsStore.settings
            ) { configuration in
                runtime.completeFirstRunGuide(configuration: configuration)
                showFirstRunGuide = false
            }
            .interactiveDismissDisabled(true)
        }
        .task {
            windowCommandCenter.registerNavigationAction { route in
                selection = route
            }
        }
        .task {
            showFirstRunGuide = settingsStore.shouldShowFirstRunGuide
        }
        .onChange(of: settingsStore.shouldShowFirstRunGuide) { showFirstRunGuide = $0 }
        .onChange(of: selection) { newRoute in
            if let newRoute {
                windowCommandCenter.recordActiveRoute(newRoute)
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        if settingsStore.shouldShowFirstRunGuide && showFirstRunGuide {
            Color.clear
        } else {
            switch selection ?? .dashboard {
            case .dashboard:
                TemperatureDashboardView(
                    runtime: runtime,
                    onSelectMetric: { selection = .detail($0) },
                    onOpenCompatibility: { selection = .compatibility }
                )
            case .compatibility:
                CompatibilityView(runtime: runtime) { domain in
                    selection = .detail(domain)
                }
            case let .detail(domain):
                TemperatureDetailView(
                    runtime: runtime,
                    descriptor: TemperatureMetricCatalog.requiredMetric(for: domain)
                )
            }
        }
    }
}

private struct SidebarNavigationRow: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 13.5, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(isSelected ? Color.white : Color.accentColor)
                    .frame(width: 17, alignment: .center)

                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        isSelected
                            ? Color.accentColor
                            : (isHovered ? Color.primary.opacity(0.06) : Color.clear)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

private struct SidebarVisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .sidebar
        nsView.blendingMode = .behindWindow
        nsView.state = .followsWindowActiveState
    }
}
