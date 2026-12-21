import Foundation
import StatsAdapter

struct FirstRunGuideContext {
    private static let knownMacBookAirModelIdentifiers: Set<String> = [
        "MacBookAir10,1",
        "Mac14,2",
        "Mac14,15",
        "Mac15,12",
        "Mac15,13",
        "Mac16,12",
        "Mac16,13",
        "Mac17,3",
        "Mac17,4",
    ]

    private static let knownModelDisplayNames: [String: String] = [
        // MacBook Air
        "MacBookAir10,1": "MacBook Air 13\"",
        "Mac14,2": "MacBook Air 13\"",
        "Mac14,15": "MacBook Air 15\"",
        "Mac15,12": "MacBook Air 13\"",
        "Mac15,13": "MacBook Air 15\"",
        "Mac16,12": "MacBook Air 13\"",
        "Mac16,13": "MacBook Air 15\"",
        "Mac17,3": "MacBook Air 13\"",
        "Mac17,4": "MacBook Air 15\"",

        // MacBook Pro
        "MacBookPro17,1": "MacBook Pro 13\"",
        "MacBookPro18,1": "MacBook Pro 16\"",
        "MacBookPro18,2": "MacBook Pro 16\"",
        "MacBookPro18,3": "MacBook Pro 14\"",
        "MacBookPro18,4": "MacBook Pro 14\"",
        "Mac14,5": "MacBook Pro 14\"",
        "Mac14,6": "MacBook Pro 16\"",
        "Mac14,7": "MacBook Pro 13\"",
        "Mac14,9": "MacBook Pro 14\"",
        "Mac14,10": "MacBook Pro 16\"",
        "Mac15,3": "MacBook Pro 14\"",
        "Mac15,6": "MacBook Pro 14\"",
        "Mac15,7": "MacBook Pro 16\"",
        "Mac15,8": "MacBook Pro 14\"",
        "Mac15,9": "MacBook Pro 16\"",
        "Mac15,10": "MacBook Pro 14\"",
        "Mac15,11": "MacBook Pro 16\"",
        "Mac16,1": "MacBook Pro 14\"",
        "Mac16,5": "MacBook Pro 16\"",
        "Mac16,6": "MacBook Pro 14\"",
        "Mac16,7": "MacBook Pro 16\"",
        "Mac16,8": "MacBook Pro 14\"",
        "Mac17,2": "MacBook Pro 14\"",
        "Mac17,6": "MacBook Pro 16\"",
        "Mac17,7": "MacBook Pro 14\"",
        "Mac17,8": "MacBook Pro 16\"",
        "Mac17,9": "MacBook Pro 14\"",

        // MacBook Neo
        "Mac17,5": "MacBook Neo",

        // Mac mini
        "Macmini9,1": "Mac mini",
        "Mac14,3": "Mac mini",
        "Mac14,12": "Mac mini",
        "Mac16,10": "Mac mini",
        "Mac16,11": "Mac mini",

        // Mac Studio
        "Mac13,1": "Mac Studio",
        "Mac13,2": "Mac Studio",
        "Mac14,13": "Mac Studio",
        "Mac14,14": "Mac Studio",
        "Mac15,14": "Mac Studio",
        "Mac16,9": "Mac Studio",

        // Mac Pro
        "Mac14,8": "Mac Pro",

        // iMac
        "iMac21,1": "iMac 24\"",
        "iMac21,2": "iMac 24\"",
        "Mac15,4": "iMac 24\"",
        "Mac15,5": "iMac 24\"",
        "Mac16,2": "iMac 24\"",
        "Mac16,3": "iMac 24\"",
    ]

    let modelIdentifier: String?
    let chipName: String?
    let isAppleSilicon: Bool
    let isMacBookAir: Bool

    var isSupportedTargetMachine: Bool {
        isAppleSilicon && isMacBookAir
    }

    var displayModel: String {
        modelIdentifier ?? "未知"
    }

    var readableModelName: String? {
        Self.friendlyModelName(for: modelIdentifier)
    }

    var modelHelpText: String? {
        guard let modelIdentifier else {
            return nil
        }
        guard let readable = readableModelName, readable != modelIdentifier else {
            return modelIdentifier
        }
        return "\(readable) (\(modelIdentifier))"
    }

    var displayChip: String {
        chipName ?? "未知"
    }

    var supportMessage: String {
        if isSupportedTargetMachine {
            return "当前设备在 MVP 覆盖范围内。"
        }

        if isAppleSilicon {
            return "未识别为 MacBook Air（M 系列）。MVP 默认只保证 MacBook Air 系列。"
        }

        return "当前非 Apple Silicon。MVP 默认面向 Apple Silicon 的 MacBook Air。"
    }

    static func detect() -> FirstRunGuideContext {
        let detector = ApplePlatformDetector()
        let modelIdentifier = detector.currentModelIdentifier()
        return FirstRunGuideContext(
            modelIdentifier: modelIdentifier,
            chipName: detector.currentChipName(),
            isAppleSilicon: detector.isAppleSilicon,
            isMacBookAir: isMacBookAirModelIdentifier(modelIdentifier)
        )
    }

    static func isMacBookAirModelIdentifier(_ modelIdentifier: String?) -> Bool {
        guard let modelIdentifier else {
            return false
        }

        if modelIdentifier.localizedCaseInsensitiveContains("MacBookAir") {
            return true
        }

        return knownMacBookAirModelIdentifiers.contains(modelIdentifier)
    }

    static func friendlyModelName(for modelIdentifier: String?) -> String? {
        guard let raw = modelIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
              raw.isEmpty == false else {
            return nil
        }

        if let mapped = knownModelDisplayNames[raw] {
            return mapped
        }

        let lowered = raw.lowercased()
        if lowered.hasPrefix("macbookair") {
            return "MacBook Air"
        }
        if lowered.hasPrefix("macbookpro") {
            return "MacBook Pro"
        }
        if lowered.hasPrefix("macmini") {
            return "Mac mini"
        }
        if lowered.hasPrefix("imacpro") {
            return "iMac Pro"
        }
        if lowered.hasPrefix("imac") {
            return "iMac"
        }
        if lowered.hasPrefix("macpro") {
            return "Mac Pro"
        }

        return raw
    }
}
