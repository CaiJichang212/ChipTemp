import Foundation
import XCTest
@testable import MacWatchCore
@testable import StatsAdapter

final class TemperatureSensorSnapshotProviderTests: XCTestCase {
    func testSnapshotProviderReusesHIDReadingsWithinCacheWindowAndInvalidatesOnDemand() {
        let reader = CountingHIDSnapshotReader(values: ["pACC MTR Temp Sensor0": 61])
        let clock = MutableSnapshotClock(now: Date(timeIntervalSince1970: 100))
        let provider = TemperatureSensorSnapshotProvider(
            reader: reader,
            cacheDuration: 5,
            clock: { clock.now }
        )

        XCTAssertEqual(provider.readTemperatureValues()["pACC MTR Temp Sensor0"], 61)
        XCTAssertEqual(provider.readTemperatureValues()["pACC MTR Temp Sensor0"], 61)
        XCTAssertEqual(reader.readCount, 1)

        provider.invalidateSnapshot()
        XCTAssertEqual(provider.readTemperatureValues()["pACC MTR Temp Sensor0"], 61)

        XCTAssertEqual(reader.readCount, 2)
    }

    func testStatsSnapshotProviderClassifiesHIDAndSMCReadingsLikeStatsSensors() {
        let provider = StatsTemperatureSensorSnapshotProvider(
            platformDetector: FakeSnapshotPlatformDetector(platform: .m4),
            hidReader: StaticSnapshotHIDReader(values: [
                "pACC MTR Temp Sensor0": 61,
                "GPU MTR Temp Sensor0": 55,
                "NAND CH0 temp": 38,
                "gas gauge battery": 30,
                "PMU2 tcal": 52,
                "SOC MTR Temp Sensor0": 49,
                "mystery thermal": 44,
            ]),
            smcReader: StaticSnapshotSMCReader(values: [
                "Te05": 47,
                "Tg0G": 53,
                "TH0x": 41,
                "TB1T": 31,
                "TW0P": 42,
                "TL0P": 37,
                "TZZZ": 45,
            ]),
            catalog: AppleSiliconSensorCatalog(),
            cacheDuration: 0,
            clock: { Date(timeIntervalSince1970: 100) }
        )

        let snapshot = provider.readSnapshot()

        XCTAssertEqual(snapshot.detectedPlatform, .m4)
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .cpu }.map(\.rawKey).sorted(), [
            "Te05",
            "pACC MTR Temp Sensor0",
        ])
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .gpu }.map(\.rawKey).sorted(), [
            "GPU MTR Temp Sensor0",
            "Tg0G",
        ])
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .ssd }.map(\.rawKey).sorted(), [
            "NAND CH0 temp",
            "TH0x",
        ])
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .battery }.map(\.rawKey).sorted(), [
            "TB1T",
            "gas gauge battery",
        ])
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .system }.map(\.rawKey).sorted(), [
            "TL0P",
            "TW0P",
        ])
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .sensor }.map(\.rawKey).sorted(), [
            "PMU2 tcal",
            "SOC MTR Temp Sensor0",
            "mystery thermal",
        ])
        XCTAssertTrue(snapshot.readings.first { $0.rawKey == "pACC MTR Temp Sensor0" }?.averageCandidate == true)
        XCTAssertTrue(snapshot.readings.first { $0.rawKey == "GPU MTR Temp Sensor0" }?.averageCandidate == true)
        XCTAssertFalse(snapshot.readings.first { $0.rawKey == "PMU2 tcal" }?.averageCandidate ?? true)
    }

    func testStatsSnapshotProviderFiltersZeroTemperatureSentinels() {
        let provider = StatsTemperatureSensorSnapshotProvider(
            platformDetector: FakeSnapshotPlatformDetector(platform: .m4),
            hidReader: StaticSnapshotHIDReader(values: [
                "GPU MTR Temp Sensor0": 0,
                "pACC MTR Temp Sensor0": 63,
            ]),
            smcReader: StaticSnapshotSMCReader(values: [
                "Tg0G": 0,
                "Te05": 48,
            ]),
            catalog: AppleSiliconSensorCatalog(),
            cacheDuration: 0,
            clock: { Date(timeIntervalSince1970: 100) }
        )

        let snapshot = provider.readSnapshot()

        XCTAssertFalse(snapshot.readings.contains { $0.rawKey == "GPU MTR Temp Sensor0" })
        XCTAssertFalse(snapshot.readings.contains { $0.rawKey == "Tg0G" })
        XCTAssertEqual(snapshot.readings.filter { $0.domain == .cpu }.map(\.rawKey).sorted(), [
            "Te05",
            "pACC MTR Temp Sensor0",
        ])
    }

    func testStatsSnapshotProviderUsesCandidateDiscoveryAndCachesDiscoveredKeysAcrossPolls() {
        let clock = MutableSnapshotClock(now: Date(timeIntervalSince1970: 100))
        let smcReader = CountingCandidateSMCReader(
            existingKeys: ["Te05", "Tg0G"],
            values: ["Te05": 0, "Tg0G": 52]
        )
        let provider = StatsTemperatureSensorSnapshotProvider(
            platformDetector: FakeSnapshotPlatformDetector(platform: .m4),
            hidReader: StaticSnapshotHIDReader(values: [:]),
            smcReader: smcReader,
            catalog: AppleSiliconSensorCatalog(),
            cacheDuration: 1,
            clock: { clock.now }
        )

        // First poll: Te05 transiently reads 0°C (e.g. right after wake), must stay in discovered key cache
        let first = provider.readSnapshot()
        XCTAssertEqual(smcReader.getAllKeysCount, 0)
        XCTAssertEqual(smcReader.discoverCallCount, 1)
        XCTAssertEqual(first.readings.map(\.rawKey), ["Tg0G"])

        // Second poll after cache expiry: Te05 recovers to 54°C without re-running discovery
        smcReader.setValue(54, for: "Te05")
        clock.now = Date(timeIntervalSince1970: 105)
        let second = provider.readSnapshot()
        XCTAssertEqual(smcReader.discoverCallCount, 1)
        XCTAssertEqual(smcReader.getAllKeysCount, 0)
        XCTAssertEqual(second.readings.map(\.rawKey).sorted(), ["Te05", "Tg0G"])
    }
}

private final class CountingCandidateSMCReader: SMCValueReading, @unchecked Sendable {
    private let lock = NSLock()
    private let existingKeys: Set<String>
    private var values: [String: Double]
    private var _getAllKeysCount = 0
    private var _discoverCallCount = 0

    init(existingKeys: Set<String>, values: [String: Double]) {
        self.existingKeys = existingKeys
        self.values = values
    }

    var getAllKeysCount: Int { lock.withLock { _getAllKeysCount } }
    var discoverCallCount: Int { lock.withLock { _discoverCallCount } }

    func setValue(_ value: Double, for key: String) {
        lock.withLock { values[key] = value }
    }

    func getAllKeys() -> [String] {
        lock.withLock { _getAllKeysCount += 1 }
        return Array(existingKeys)
    }

    func discoverCandidateKeys(_ candidates: [String]) -> [String] {
        lock.withLock { _discoverCallCount += 1 }
        return candidates.filter { existingKeys.contains($0) }
    }

    func getValue(_ key: String) -> Double? {
        lock.withLock { values[key] }
    }
}

private final class CountingHIDSnapshotReader: AppleSiliconTemperatureReading, @unchecked Sendable {
    private let values: [String: Double]
    private let lock = NSLock()
    private var _readCount = 0

    init(values: [String: Double]) {
        self.values = values
    }

    var readCount: Int {
        lock.withLock { _readCount }
    }

    func readTemperatureValues() -> [String: Double] {
        lock.withLock {
            _readCount += 1
        }
        return values
    }
}

private final class MutableSnapshotClock: @unchecked Sendable {
    var now: Date

    init(now: Date) {
        self.now = now
    }
}

private struct FakeSnapshotPlatformDetector: ApplePlatformDetecting {
    let platform: ApplePlatform?

    func detect() -> ApplePlatform? {
        platform
    }
}

private struct StaticSnapshotHIDReader: AppleSiliconTemperatureReading {
    let values: [String: Double]

    func readTemperatureValues() -> [String: Double] {
        values
    }
}

private struct StaticSnapshotSMCReader: SMCValueReading {
    let values: [String: Double]

    func getAllKeys() -> [String] {
        Array(values.keys)
    }

    func getValue(_ key: String) -> Double? {
        values[key]
    }
}
