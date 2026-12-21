import Foundation
import MacWatchCore

struct TemperatureDisplayText: Equatable {
    let text: String
    let statusSuffix: String?
    let isStale: Bool

    var fullText: String {
        guard let statusSuffix, statusSuffix.isEmpty == false else {
            return text
        }
        return "\(text) \(statusSuffix)"
    }
}

enum TemperatureFormatter {
    static func displayedIntegerValue(celsius: Double, unit: TemperatureUnit) -> Int {
        switch unit {
        case .celsius:
            return Int(celsius.rounded())
        case .fahrenheit:
            return Int((celsius * 9 / 5 + 32).rounded())
        }
    }

    static func unitSuffix(for unit: TemperatureUnit) -> String {
        switch unit {
        case .celsius:
            return "°C"
        case .fahrenheit:
            return "°F"
        }
    }

    static func text(celsius: Double, unit: TemperatureUnit) -> String {
        "\(displayedIntegerValue(celsius: celsius, unit: unit))\(unitSuffix(for: unit))"
    }

    static func signedDeltaValue(fromCelsius: Double, toCelsius: Double, unit: TemperatureUnit) -> Int {
        displayedIntegerValue(celsius: toCelsius, unit: unit) - displayedIntegerValue(celsius: fromCelsius, unit: unit)
    }

    static func signedDeltaText(fromCelsius: Double, toCelsius: Double, unit: TemperatureUnit) -> String {
        let delta = signedDeltaValue(fromCelsius: fromCelsius, toCelsius: toCelsius, unit: unit)
        let suffix = unitSuffix(for: unit)
        if delta > 0 {
            return "+\(delta)\(suffix)"
        }
        if delta < 0 {
            return "\(delta)\(suffix)"
        }
        return "±0\(suffix)"
    }

    static func spreadText(maximumCelsius: Double, minimumCelsius: Double, unit: TemperatureUnit) -> String {
        let spread = max(
            0,
            displayedIntegerValue(celsius: maximumCelsius, unit: unit)
                - displayedIntegerValue(celsius: minimumCelsius, unit: unit)
        )
        return "\(spread)\(unitSuffix(for: unit))"
    }

    static func placeholder(unit: TemperatureUnit) -> String {
        switch unit {
        case .celsius:
            return "--°C"
        case .fahrenheit:
            return "--°F"
        }
    }

    static func valueText(
        sample: TemperatureSample?,
        lastValidSample: TemperatureSample? = nil,
        unit: TemperatureUnit
    ) -> String {
        if let sample,
           sample.quality == .valid,
           let valueCelsius = sample.valueCelsius {
            return text(celsius: valueCelsius, unit: unit)
        }

        if let sample,
           sample.quality == .stale,
           let lastValidSample,
           let valueCelsius = lastValidSample.valueCelsius {
            return text(celsius: valueCelsius, unit: unit)
        }

        return placeholder(unit: unit)
    }

    static func statusText(
        sample: TemperatureSample?,
        capability: TemperatureCapability?,
        localizer: AppLocalizer = .english
    ) -> String {
        if let sample {
            switch sample.quality {
            case .valid:
                return localizer.string("status.valid")
            case .unsupported:
                return localizer.string("status.unsupported")
            case .readFailed:
                return localizer.string("status.readFailed")
            case .stale:
                return localizer.string("status.stale")
            }
        }

        if let capability {
            if capability.supported == false {
                return localizer.string("status.unsupported")
            }
            if capability.readable == false {
                return localizer.string("status.readFailed")
            }
        }

        return localizer.string("status.waiting")
    }

    static func reasonText(
        sample: TemperatureSample?,
        capability: TemperatureCapability?,
        localizer: AppLocalizer = .english
    ) -> String? {
        let reasonCode = sample?.errorCode ?? capability?.reasonCode
        guard let reasonCode else {
            return nil
        }

        let key = "reason.\(reasonCode)"
        let localized = localizer.string(key)
        if localized != key {
            return localized
        }

        if let message = capability?.reasonMessage, message.isEmpty == false, message != reasonCode {
            return message
        }

        return reasonCode
    }

    static func sourceText(sample: TemperatureSample?, capability: TemperatureCapability?) -> String {
        sample?.source.rawValue ?? capability?.source.rawValue ?? "--"
    }

    static func shortSourceName(for rawSourceText: String) -> String {
        switch rawSourceText {
        case "Battery IORegistry":
            return "IORegistry"
        case "NVMe SMART":
            return "SMART"
        case "HID Sensors":
            return "HID"
        case "IOReport Candidate":
            return "IOReport"
        default:
            return rawSourceText
        }
    }

    static func shortSourceText(sample: TemperatureSample?, capability: TemperatureCapability?) -> String {
        shortSourceName(for: sourceText(sample: sample, capability: capability))
    }

    static func detailedSourceText(sample: TemperatureSample?, capability: TemperatureCapability?) -> String? {
        guard let source = sample?.source ?? capability?.source else {
            return nil
        }
        switch source {
        case .smc:
            return "Apple SMC"
        case .hidSensors, .batteryIORegistry, .nvmeSMART, .ioReportCandidate:
            return source.rawValue
        }
    }

    static func rawKeyText(sample: TemperatureSample?, capability: TemperatureCapability?) -> String? {
        if let rawKey = sample?.rawKey, rawKey.isEmpty == false {
            return rawKey
        }

        if let sample {
            if let rawKeys = sample.attributes["rawKeys"], rawKeys.isEmpty == false {
                return rawKeys
            }
            if let attemptedRawKeys = sample.attributes["attemptedRawKeys"], attemptedRawKeys.isEmpty == false {
                return attemptedRawKeys
            }
        }

        return capability?.rawKey
    }

    static func isStale(sample: TemperatureSample?) -> Bool {
        sample?.quality == .stale
    }
}

enum MenuBarTitleFormatter {
    static func title(
        liveState: LiveTemperatureState?,
        settings: AppSettings
    ) -> TemperatureDisplayText {
        let sample: TemperatureSample?
        let lastValidSample: TemperatureSample?

        if settings.menuBarDisplayMetric == .hottest {
            let staleHottest = staleHottestSamples(in: liveState)
            sample = liveState?.hottestValidSample ?? staleHottest.sample
            lastValidSample = liveState?.hottestValidSample ?? staleHottest.lastValidSample
        } else if let descriptor = TemperatureMetricCatalog.menuBarMetric(for: settings.menuBarDisplayMetric) {
            sample = liveState?.samplesByMetricName[descriptor.metricName]
            lastValidSample = liveState?.lastValidSamplesByMetricName[descriptor.metricName]
        } else {
            sample = nil
            lastValidSample = nil
        }

        let isStale = TemperatureFormatter.isStale(sample: sample)
        let text = TemperatureFormatter.valueText(
            sample: sample,
            lastValidSample: lastValidSample,
            unit: settings.temperatureUnit
        )
        let suffix = isStale ? AppLocalizer.resolve(language: settings.language).string("status.menuBar.stale") : nil
        let rawText = TemperatureDisplayText(text: text, statusSuffix: suffix, isStale: isStale)

        if rawText.fullText.count <= 30 {
            return rawText
        }

        return TemperatureDisplayText(text: text, statusSuffix: nil, isStale: isStale)
    }

    private static func staleHottestSamples(
        in liveState: LiveTemperatureState?
    ) -> (sample: TemperatureSample?, lastValidSample: TemperatureSample?) {
        guard let liveState else {
            return (nil, nil)
        }

        let lastValidSample = liveState.lastValidSamplesByMetricName.values.max { lhs, rhs in
            (lhs.valueCelsius ?? -.infinity) < (rhs.valueCelsius ?? -.infinity)
        }
        guard let lastValidSample,
              let sample = liveState.samplesByMetricName[lastValidSample.metricName],
              sample.quality == .stale else {
            return (nil, nil)
        }

        return (sample, lastValidSample)
    }
}
