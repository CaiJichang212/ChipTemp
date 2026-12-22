import Foundation

enum TemperatureTimestampFormatter {
    private static let lock = NSLock()
    private static var formattersByLocaleID: [String: DateFormatter] = [:]

    static func shortTimeText(_ timestamp: Date?, locale: Locale = .autoupdatingCurrent) -> String {
        guard let timestamp else {
            return "--"
        }

        return lock.withLock {
            let key = locale.identifier
            let formatter: DateFormatter
            if let cached = formattersByLocaleID[key] {
                formatter = cached
            } else {
                let created = DateFormatter()
                created.locale = locale
                created.timeStyle = .short
                created.dateStyle = .none
                formattersByLocaleID[key] = created
                formatter = created
            }
            return formatter.string(from: timestamp)
        }
    }
}
