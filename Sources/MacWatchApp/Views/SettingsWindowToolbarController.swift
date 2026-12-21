import AppKit
import Foundation

enum SettingsTab: String, CaseIterable {
    case general
    case compatibility
}

@MainActor
final class SettingsWindowToolbarController: NSObject, ObservableObject, NSToolbarDelegate {
    @Published var selectedTab: SettingsTab = .general

    let toolbar: NSToolbar

    private var localizer: AppLocalizer

    private nonisolated static let generalIdentifier = NSToolbarItem.Identifier(SettingsTab.general.rawValue)
    private nonisolated static let compatibilityIdentifier = NSToolbarItem.Identifier(SettingsTab.compatibility.rawValue)

    init(localizer: AppLocalizer) {
        self.localizer = localizer
        self.toolbar = NSToolbar(identifier: "ChipTempSettingsToolbar")
        super.init()

        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        toolbar.selectedItemIdentifier = Self.generalIdentifier
    }

    func refreshLabels(localizer: AppLocalizer) {
        self.localizer = localizer
        for item in toolbar.items {
            let label = label(for: item.itemIdentifier)
            item.label = label
            item.paletteLabel = label
        }
    }

    @objc
    private func selectTab(_ sender: NSToolbarItem) {
        guard let tab = SettingsTab(rawValue: sender.itemIdentifier.rawValue) else {
            return
        }
        selectedTab = tab
        toolbar.selectedItemIdentifier = sender.itemIdentifier
    }

    nonisolated func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.generalIdentifier, Self.compatibilityIdentifier]
    }

    nonisolated func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.generalIdentifier, Self.compatibilityIdentifier]
    }

    nonisolated func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.generalIdentifier, Self.compatibilityIdentifier]
    }

    nonisolated func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        MainActor.assumeIsolated {
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            let title = label(for: itemIdentifier)
            item.label = title
            item.paletteLabel = title
            item.image = image(for: itemIdentifier)
            item.target = self
            item.action = #selector(selectTab(_:))
            return item
        }
    }

    private func label(for identifier: NSToolbarItem.Identifier) -> String {
        switch identifier {
        case Self.compatibilityIdentifier:
            return localizer.string("settings.compatibility")
        default:
            return localizer.string("settings.tab.general")
        }
    }

    static func makeToolbarTemplateIcon(
        systemSymbolName: String,
        pointSize: CGFloat = 14.5,
        canvasSize: CGFloat = 24,
        accessibilityDescription: String?
    ) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        guard let symbol = NSImage(
            systemSymbolName: systemSymbolName,
            accessibilityDescription: accessibilityDescription
        )?.withSymbolConfiguration(config) else {
            return nil
        }
        let symbolSize = symbol.size
        let image = NSImage(size: NSSize(width: canvasSize, height: canvasSize), flipped: false) { canvasRect in
            let drawRect = NSRect(
                x: (canvasRect.width - symbolSize.width) / 2,
                y: (canvasRect.height - symbolSize.height) / 2,
                width: symbolSize.width,
                height: symbolSize.height
            )
            symbol.draw(in: drawRect)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    private func image(for identifier: NSToolbarItem.Identifier) -> NSImage? {
        let symbolName: String
        switch identifier {
        case Self.compatibilityIdentifier:
            symbolName = "checklist"
        default:
            symbolName = "gearshape"
        }
        return Self.makeToolbarTemplateIcon(
            systemSymbolName: symbolName,
            pointSize: 14.5,
            canvasSize: 24,
            accessibilityDescription: label(for: identifier)
        )
    }
}
