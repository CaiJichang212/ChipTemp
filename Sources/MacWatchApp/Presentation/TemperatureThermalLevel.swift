import MacWatchCore

enum TemperatureThermalLevel: String, CaseIterable, Equatable {
    case normal
    case warm
    case hot

    struct Thresholds: Equatable {
        let warmLowerBoundCelsius: Int
        let hotLowerBoundCelsius: Int
    }

    static func thresholds(for domain: TemperatureDomain) -> Thresholds {
        switch domain {
        case .cpu, .gpu, .system, .sensor:
            return Thresholds(warmLowerBoundCelsius: 60, hotLowerBoundCelsius: 80)
        case .ssd:
            return Thresholds(warmLowerBoundCelsius: 50, hotLowerBoundCelsius: 65)
        case .battery:
            return Thresholds(warmLowerBoundCelsius: 36, hotLowerBoundCelsius: 42)
        }
    }

    static func resolve(celsius: Double, domain: TemperatureDomain) -> TemperatureThermalLevel {
        let roundedCelsius = Int(celsius.rounded())
        let limit = thresholds(for: domain)
        if roundedCelsius >= limit.hotLowerBoundCelsius {
            return .hot
        }
        if roundedCelsius >= limit.warmLowerBoundCelsius {
            return .warm
        }
        return .normal
    }
}
