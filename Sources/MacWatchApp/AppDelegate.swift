import AppKit
import MacWatchCore
import StatsAdapter
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let sessionLifecycleService: SessionLifecycleService
    private let platformDetector: ApplePlatformDetector
    private let shouldSetupMenuBarOnLaunch: Bool
    private let shouldRegisterObserversOnLaunch: Bool
    private let shouldStartRuntimeOnLaunch: Bool
    private let shouldOpenMainWindowOnLaunch: Bool
    private let windowCommandCenter: WindowCommandCenter
    private var menuBarController: MenuBarController?
    private var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var observers: [NSObjectProtocol] = []
    let runtime: MacWatchRuntime
    private lazy var appMenuController = AppMenuController(
        commandHandler: MenuBarCommandHandler(
            openMainWindow: { [weak self] in self?.openDashboard() },
            openSettings: { [weak self] in self?.openSettings() },
            quitApplication: { [weak self] in self?.quitApplication() }
        )
    )
    private lazy var lifecycleCoordinator = AppLifecycleCoordinator { [weak self] event in
        self?.handleLifecycleEvent(event)
    }

    override init() {
        let detector = ApplePlatformDetector()
        let parsedScenario = (try? MacWatchCLIArguments(arguments: CommandLine.arguments))?.acceptanceScenario
        let (initialSettings, forceShowFirstRunGuide) = Self.makeAcceptanceAdjustedSettings(scenario: parsedScenario)
        self.platformDetector = detector
        self.sessionLifecycleService = SessionLifecycleService(
            repository: MacWatchSharedDependencies.sessionHistoryRepository,
            appVersion: Self.currentAppVersion,
            model: detector.currentModelIdentifier(),
            chip: detector.currentChipName(),
            osVersion: Self.currentOperatingSystemVersion
        )
        self.shouldSetupMenuBarOnLaunch = true
        self.shouldRegisterObserversOnLaunch = true
        self.shouldStartRuntimeOnLaunch = true
        self.shouldOpenMainWindowOnLaunch = true
        self.windowCommandCenter = .shared
        self.runtime = MacWatchRuntime(
            sessionHistoryRepository: MacWatchSharedDependencies.sessionHistoryRepository,
            settingsStore: MacWatchSharedDependencies.settingsStore,
            initialSettings: initialSettings,
            forceShowFirstRunGuide: forceShowFirstRunGuide
        )
        AcceptanceCoordinator.shared.configure(firstRunGuideContext: runtime.firstRunGuideContext)
        super.init()
    }

    init(
        sessionHistoryRepository: SessionHistoryRepository = MacWatchSharedDependencies.sessionHistoryRepository,
        shouldSetupMenuBarOnLaunch: Bool = true,
        shouldRegisterObserversOnLaunch: Bool = true,
        shouldStartRuntimeOnLaunch: Bool = true,
        shouldOpenMainWindowOnLaunch: Bool = true,
        windowCommandCenter: WindowCommandCenter = .shared,
        platformDetector: ApplePlatformDetector = ApplePlatformDetector()
    ) {
        let parsedScenario = (try? MacWatchCLIArguments(arguments: CommandLine.arguments))?.acceptanceScenario
        let (initialSettings, forceShowFirstRunGuide) = Self.makeAcceptanceAdjustedSettings(scenario: parsedScenario)
        self.platformDetector = platformDetector
        self.sessionLifecycleService = SessionLifecycleService(
            repository: sessionHistoryRepository,
            appVersion: Self.currentAppVersion,
            model: platformDetector.currentModelIdentifier(),
            chip: platformDetector.currentChipName(),
            osVersion: Self.currentOperatingSystemVersion
        )
        self.shouldSetupMenuBarOnLaunch = shouldSetupMenuBarOnLaunch
        self.shouldRegisterObserversOnLaunch = shouldRegisterObserversOnLaunch
        self.shouldStartRuntimeOnLaunch = shouldStartRuntimeOnLaunch
        self.shouldOpenMainWindowOnLaunch = shouldOpenMainWindowOnLaunch
        self.windowCommandCenter = windowCommandCenter
        self.runtime = MacWatchRuntime(
            sessionHistoryRepository: sessionHistoryRepository,
            initialSettings: initialSettings,
            forceShowFirstRunGuide: forceShowFirstRunGuide
        )
        AcceptanceCoordinator.shared.configure(firstRunGuideContext: runtime.firstRunGuideContext)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        lifecycleCoordinator.record(.launched)
        appMenuController.install(localizer: runtime.localizer)
        windowCommandCenter.registerOpenMainWindowAction { [weak self] in
            self?.showMainWindow()
        }
        runtime.settingsDidChange = { [weak self] settings in
            guard let self else {
                return
            }
            self.handleSettingsDidChange(settings)
        }
        if shouldSetupMenuBarOnLaunch {
            menuBarController = MenuBarController(
                runtime: runtime,
                openDashboard: { [weak self] in self?.openDashboard() },
                openCompatibility: { [weak self] in self?.openCompatibility() },
                openSettings: { [weak self] in self?.openSettings() },
                quitApplication: { [weak self] in self?.quitApplication() },
                openMetricDetail: { [weak self] domain in self?.openMetricDetail(domain) }
            )
            runtime.stateDidChange = { [weak self] state in
                guard let self else {
                    return
                }
                self.menuBarController?.update(liveState: state, settings: self.runtime.settings)
            }
            menuBarController?.update(liveState: runtime.liveState, settings: runtime.settings)
        }
        if shouldRegisterObserversOnLaunch {
            registerObservers()
        }
        if shouldStartRuntimeOnLaunch && AcceptanceCoordinator.shared.shouldDeferRuntimeStartForActiveScenario == false {
            runtime.start()
        }
        if shouldOpenMainWindowOnLaunch && (runtime.shouldShowFirstRunGuide || runtime.settings.launchMainWindowOnStart) {
            openDashboard()
        }
        AcceptanceCoordinator.shared.applicationDidFinishLaunching(appDelegate: self)
    }

    private static var currentAppVersion: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }

    private static var currentOperatingSystemVersion: String {
        ProcessInfo.processInfo.operatingSystemVersionString
    }

    private static func makeAcceptanceAdjustedSettings(
        scenario: AcceptanceScenario?
    ) -> (AppSettings, Bool?) {
        let settingsStore = MacWatchSharedDependencies.settingsStore
        var initialSettings = settingsStore.load()
        var forceShowFirstRunGuide: Bool?

        switch scenario {
        case .firstRunGuide:
            initialSettings.launchMainWindowOnStart = true
            forceShowFirstRunGuide = true
        case .launchMainWindowOnStartEnabled:
            initialSettings.launchMainWindowOnStart = true
            forceShowFirstRunGuide = false
        case .launchMainWindowOnStartDisabled:
            initialSettings.launchMainWindowOnStart = false
            forceShowFirstRunGuide = false
        case .dashboardOpen, .popupOpen:
            forceShowFirstRunGuide = false
        case .resourcesSteadyState:
            initialSettings.launchMainWindowOnStart = false
            forceShowFirstRunGuide = false
        default:
            break
        }

        if ProcessInfo.processInfo.environment["MACWATCH_RESOURCE_STEADY_STATE"] == "1" {
            initialSettings.launchMainWindowOnStart = false
            forceShowFirstRunGuide = false
        }

        return (initialSettings, forceShowFirstRunGuide)
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    private func registerObservers() {
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSApplication.willTerminateNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.lifecycleCoordinator.record(.willTerminate)
                }
            }
        )

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        observers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.lifecycleCoordinator.record(.willSleep)
                }
            }
        )
        observers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.lifecycleCoordinator.record(.didWake)
                }
            }
        )
    }

    private func handleLifecycleEvent(_ event: AppLifecycleEvent) {
        do {
            try sessionLifecycleService.handle(event)
        } catch {
            assertionFailure("Failed to handle lifecycle event: \(error)")
        }
        runtime.handleLifecycleEvent(event)
    }

    private func openDashboard() {
        NSApp.activate(ignoringOtherApps: true)
        windowCommandCenter.openMainWindow(route: .dashboard)
    }

    private func openCompatibility() {
        NSApp.activate(ignoringOtherApps: true)
        windowCommandCenter.openMainWindow(route: .compatibility)
    }

    private func openMetricDetail(_ domain: TemperatureDomain) {
        NSApp.activate(ignoringOtherApps: true)
        windowCommandCenter.openMainWindow(route: .detail(domain))
    }

    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        showSettingsWindow()
    }

    private func quitApplication() {
        NSApp.terminate(nil)
    }

    private func handleSettingsDidChange(_ settings: AppSettings) {
        applyAppearance(settings.appearance)
        menuBarController?.update(liveState: runtime.liveState, settings: settings)
        appMenuController.install(localizer: runtime.localizer)
        refreshWindowTitles()
    }

    private func applyAppearance(_ appearance: AppAppearance) {
        AppAppearanceController.apply(appearance, to: mainWindow)
        AppAppearanceController.apply(appearance, to: settingsWindow)
        menuBarController?.applyAppearance(appearance)
    }

    private func refreshWindowTitles() {
        let localizer = runtime.localizer
        mainWindow?.title = localizer.string("window.main.title")
        settingsWindow?.title = localizer.string("window.settings.title")
    }

    private static let mainWindowContentSize = NSSize(width: 780, height: 612)
    private static let settingsWindowContentSize = NSSize(width: 560, height: 496)

    private func showMainWindow() {
        if let mainWindow {
            if mainWindow.contentViewController == nil {
                mountMainWindowContent(into: mainWindow)
            }
            mainWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.mainWindowContentSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = runtime.localizer.string("window.main.title")
        window.collectionBehavior = [.fullScreenNone]
        window.toolbarStyle = .unifiedCompact
        window.isReleasedWhenClosed = false
        mountMainWindowContent(into: window)
        window.center()
        observeWindowClose(window) { [weak self, weak window] in
            self?.windowCommandCenter.unregisterNavigationAction()
            window?.contentViewController = nil
        }
        mainWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func mountMainWindowContent(into window: NSWindow) {
        let hostingController = NSHostingController(
            rootView: RuntimeLocalizedRoot(settingsStore: runtime.settingsViewStore) {
                ContentView(
                    runtime: runtime,
                    initialRoute: windowCommandCenter.currentRoute
                )
            }
        )
        window.contentViewController = hostingController
        window.setContentSize(Self.mainWindowContentSize)
        window.contentMinSize = Self.mainWindowContentSize
        window.contentMaxSize = Self.mainWindowContentSize
        window.title = runtime.localizer.string("window.main.title")
        AppAppearanceController.apply(runtime.settings.appearance, to: window)
    }

    private func showSettingsWindow() {
        if let settingsWindow {
            if settingsWindow.contentViewController == nil {
                mountSettingsWindowContent(into: settingsWindow)
            }
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.settingsWindowContentSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = runtime.localizer.string("window.settings.title")
        window.collectionBehavior = [.fullScreenNone]
        window.isReleasedWhenClosed = false
        mountSettingsWindowContent(into: window)
        window.center()
        observeWindowClose(window) { [weak window] in
            window?.contentViewController = nil
        }
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func mountSettingsWindowContent(into window: NSWindow) {
        let hostingController = NSHostingController(
            rootView: RuntimeLocalizedRoot(settingsStore: runtime.settingsViewStore) {
                SettingsView(runtime: runtime)
            }
        )
        window.contentViewController = hostingController
        window.setContentSize(Self.settingsWindowContentSize)
        window.contentMinSize = Self.settingsWindowContentSize
        window.contentMaxSize = Self.settingsWindowContentSize
        window.title = runtime.localizer.string("window.settings.title")
        AppAppearanceController.apply(runtime.settings.appearance, to: window)
    }

    private func observeWindowClose(_ window: NSWindow, onClose: @escaping @MainActor () -> Void) {
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification,
                object: window,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    onClose()
                }
            }
        )
    }

    func showAcceptancePopup() {
        menuBarController?.showPopoverForAcceptance()
    }
}
