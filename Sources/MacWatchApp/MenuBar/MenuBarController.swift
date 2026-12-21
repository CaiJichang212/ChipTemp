import AppKit
import MacWatchCore
import SwiftUI

@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let runtime: MacWatchRuntime
    private let popover = NSPopover()
    private var hostingController: NSViewController?
    private var effectiveAppearanceObservation: NSKeyValueObservation?

    init(
        runtime: MacWatchRuntime,
        openDashboard: @escaping () -> Void,
        openCompatibility: @escaping () -> Void,
        openSettings: @escaping () -> Void,
        quitApplication: @escaping () -> Void,
        openMetricDetail: @escaping (TemperatureDomain) -> Void = { _ in }
    ) {
        self.runtime = runtime
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        let popupView = RuntimeLocalizedRoot {
            MenuBarPopupView(
                openDashboard: { [weak self] in
                    self?.closePopover()
                    openDashboard()
                },
                openCompatibility: { [weak self] in
                    self?.closePopover()
                    openCompatibility()
                },
                openSettings: { [weak self] in
                    self?.closePopover()
                    openSettings()
                },
                quitApplication: { [weak self] in
                    self?.closePopover()
                    quitApplication()
                },
                openMetricDetail: { [weak self] domain in
                    self?.closePopover()
                    openMetricDetail(domain)
                }
            )
        }
        .environmentObject(runtime)

        let hostingController = NSHostingController(rootView: popupView)
        hostingController.sizingOptions = [.preferredContentSize]
        self.hostingController = hostingController

        popover.behavior = .transient
        popover.contentViewController = hostingController
        updatePopoverSize()

        configureStatusItem()
        applyAppearance(runtime.settings.appearance)
        effectiveAppearanceObservation = NSApplication.shared.observe(
            \.effectiveAppearance,
            options: [.new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshStatusItemTitle()
            }
        }
    }

    func applyAppearance(_ appearance: AppAppearance) {
        AppAppearanceController.apply(appearance, to: popover, hostingView: hostingController?.view)
        statusItem.button?.appearance = nil
    }

    func update(liveState: LiveTemperatureState?, settings: AppSettings) {
        applyAppearance(settings.appearance)
        let title = MenuBarTitleFormatter.title(liveState: liveState, settings: settings)
        apply(title: title)
        if popover.isShown {
            updatePopoverSize()
        }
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

        button.attributedTitle = TemperatureUnitTypography.menuBarAttributedString(for: title)
        button.alphaValue = title.isStale ? 0.72 : 1.0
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
        updatePopoverSize()
        applyAppearance(runtime.settings.appearance)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }
}
