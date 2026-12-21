import AppKit
import MacWatchCore

enum AppAppearanceController {
    static func nsAppearance(for appearance: AppAppearance) -> NSAppearance? {
        switch appearance {
        case .system:
            return nil
        case .light:
            return NSAppearance(named: .aqua)
        case .dark:
            return NSAppearance(named: .darkAqua)
        }
    }

    @MainActor
    static func apply(_ appearance: AppAppearance, to window: NSWindow?) {
        window?.appearance = nsAppearance(for: appearance)
    }

    @MainActor
    static func apply(
        _ appearance: AppAppearance,
        to popover: NSPopover,
        hostingView: NSView?
    ) {
        let resolved = nsAppearance(for: appearance)
        popover.appearance = resolved
        hostingView?.appearance = resolved
    }
}
