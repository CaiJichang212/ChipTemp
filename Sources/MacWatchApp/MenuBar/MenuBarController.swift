import AppKit
import MacWatchCore
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    private let statusItem: NSStatusItem
    private let runtime: MacWatchRuntime
    private let popover = NSPopover()
    private let openDashboardAction: () -> Void
    private let openCompatibilityAction: () -> Void
    private let openSettingsAction: () -> Void
    private let quitApplicationAction: () -> Void
    private let openMetricDetailAction: (TemperatureDomain) -> Void
    private var hostingController: NSViewController?
    private var effectiveAppearanceObservation: NSKeyValueObservation?
    private var lastAppliedTitle: TemperatureDisplayText?
    private var lastAppliedAppearance: AppAppearance?

    init(
        runtime: MacWatchRuntime,
        openDashboard: @escaping () -> Void,
        openCompatibility: @escaping () -> Void,
        openSettings: @escaping () -> Void,
        quitApplication: @escaping () -> Void,
        openMetricDetail: @escaping (TemperatureDomain) -> Void = { _ in }
    ) {
        self.runtime = runtime
        self.openDashboardAction = openDashboard
        self.openCompatibilityAction = openCompatibility
        self.openSettingsAction = openSettings
        self.quitApplicationAction = quitApplication
        self.openMetricDetailAction = openMetricDetail
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        popover.behavior = .transient
        popover.delegate = self

        configureStatusItem()
        applyAppearance(runtime.settings.appearance)
        effectiveAppearanceObservation = NSApplication.shared.observe(
            \.effectiveAppearance,
            options: [.new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.lastAppliedTitle = nil
                self?.refreshStatusItemTitle()
            }
        }
    }

    func applyAppearance(_ appearance: AppAppearance) {
        lastAppliedAppearance = appearance
        AppAppearanceController.apply(appearance, to: popover, hostingView: hostingController?.view)
        statusItem.button?.appearance = nil
    }

    func update(liveState: LiveTemperatureState?, settings: AppSettings) {
        if lastAppliedAppearance != settings.appearance {
            applyAppearance(settings.appearance)
        }
        let title = MenuBarTitleFormatter.title(liveState: liveState, settings: settings)
        if lastAppliedTitle != title {
            apply(title: title)
        }
        if popover.isShown {
            updatePopoverSize()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
        hostingController = nil
    }

    @objc
    private func togglePopover(_ sender: Any?) {
        guard let button = statusItem.button else {
            return
        }

        if popover.isShown {
            closePopover()
        } else {
            showPopover(relativeTo: button)
        }
    }

    private func closePopover() {
        popover.performClose(nil)
    }

    func showPopoverForAcceptance() {
        guard let button = statusItem.button else {
            return
        }
        showPopover(relativeTo: button)
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else {
            return
        }

        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        refreshStatusItemTitle()
    }

    private func refreshStatusItemTitle() {
        apply(title: MenuBarTitleFormatter.title(liveState: runtime.liveState, settings: runtime.settings))
    }

    private func apply(title: TemperatureDisplayText) {
        guard let button = statusItem.button else {
            return
        }

        lastAppliedTitle = title
        button.attributedTitle = TemperatureUnitTypography.menuBarAttributedString(for: title)
        button.alphaValue = title.isStale ? 0.72 : 1.0
    }

    private func mountPopoverContentIfNeeded() {
        guard hostingController == nil else {
            return
        }

        let popupView = RuntimeLocalizedRoot(settingsStore: runtime.settingsViewStore) {
            MenuBarPopupView(
                runtime: runtime,
                openDashboard: { [weak self] in
                    self?.closePopover()
                    self?.openDashboardAction()
                },
                openCompatibility: { [weak self] in
                    self?.closePopover()
                    self?.openCompatibilityAction()
                },
                openSettings: { [weak self] in
                    self?.closePopover()
                    self?.openSettingsAction()
                },
                quitApplication: { [weak self] in
                    self?.closePopover()
                    self?.quitApplicationAction()
                },
                openMetricDetail: { [weak self] domain in
                    self?.closePopover()
                    self?.openMetricDetailAction(domain)
                }
            )
        }

        let controller = NSHostingController(rootView: popupView)
        controller.sizingOptions = [.preferredContentSize]
        hostingController = controller
        popover.contentViewController = controller
    }

    private func updatePopoverSize() {
        guard let hostingController else {
            return
        }
        hostingController.view.layoutSubtreeIfNeeded()
        let fitting = hostingController.view.fittingSize
        let targetWidth = fitting.width > 0 ? fitting.width : 224
        popover.contentSize = NSSize(width: targetWidth, height: max(206, fitting.height))
    }

    private func showPopover(relativeTo button: NSStatusBarButton) {
        mountPopoverContentIfNeeded()
        updatePopoverSize()
        applyAppearance(runtime.settings.appearance)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }
}
