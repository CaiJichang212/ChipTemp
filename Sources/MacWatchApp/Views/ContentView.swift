import MacWatchCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var runtime: MacWatchRuntime
    @State private var selection: MainWindowRoute? = .dashboard
    @State private var showFirstRunGuide = false
    private let windowCommandCenter = WindowCommandCenter.shared

    var body: some View {
        let localizer = runtime.localizer

        NavigationSplitView {
            List(selection: $selection) {
                Section(localizer.string("navigation.overview")) {
                    Label(localizer.string("dashboard.title"), systemImage: "rectangle.grid.2x2")
                        .symbolRenderingMode(.hierarchical)
                        .tag(MainWindowRoute.dashboard)
                    Label(localizer.string("navigation.compatibility"), systemImage: "checklist")
                        .symbolRenderingMode(.hierarchical)
                        .tag(MainWindowRoute.compatibility)
                }

                Section(localizer.string("navigation.metrics")) {
                    ForEach(TemperatureMetricCatalog.overviewMetrics) { descriptor in
                        Label(
                            descriptor.localizedTitle(localizer),
                            systemImage: TemperatureDomainIcon.systemName(for: descriptor.domain)
                        )
                        .symbolRenderingMode(.hierarchical)
                        .tag(MainWindowRoute.detail(descriptor.domain))
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(174)
        } detail: {
            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 780, height: 612)
        .sheet(isPresented: $showFirstRunGuide) {
            FirstRunGuideView(
                context: runtime.firstRunGuideContext,
                initialSettings: runtime.settings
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
            showFirstRunGuide = runtime.shouldShowFirstRunGuide
        }
        .onChange(of: runtime.shouldShowFirstRunGuide) { showFirstRunGuide = $0 }
    }

    @ViewBuilder
    private var detailView: some View {
        if runtime.shouldShowFirstRunGuide && showFirstRunGuide {
            Color.clear
        } else {
            switch selection ?? .dashboard {
            case .dashboard:
                TemperatureDashboardView(
                    onSelectMetric: { selection = .detail($0) },
                    onOpenCompatibility: { selection = .compatibility }
                )
            case .compatibility:
                CompatibilityView(compact: false)
            case let .detail(domain):
                TemperatureDetailView(descriptor: TemperatureMetricCatalog.requiredMetric(for: domain))
            }
        }
    }
}
