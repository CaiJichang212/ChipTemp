import AppKit
import XCTest
import MacWatchCore
@testable import MacWatchApp

final class TemperaturePresentationTests: XCTestCase {
    func testTemperatureFormatterFormatsRoundedCelsiusAndFahrenheit() {
        XCTAssertEqual(TemperatureFormatter.text(celsius: 72.4, unit: .celsius), "72°C")
        XCTAssertEqual(TemperatureFormatter.text(celsius: 72.6, unit: .celsius), "73°C")
        XCTAssertEqual(TemperatureFormatter.text(celsius: 72.4, unit: .fahrenheit), "162°F")
    }

    func testAppLocalizerSystemModeResolvesSupportedLanguage() {
        XCTAssertEqual(
            AppLocalizer(language: .system, preferredLanguages: ["zh-Hans-CN"]).string("dashboard.title"),
            "总览"
        )
        XCTAssertEqual(
            AppLocalizer(language: .system, preferredLanguages: ["fr-FR"]).string("dashboard.title"),
            "Dashboard"
        )
    }

    func testAppLocalizerExplicitLanguageOverridesPreferredLanguage() {
        XCTAssertEqual(
            AppLocalizer(language: .zhHans, preferredLanguages: ["en-US"]).string("dashboard.title"),
            "总览"
        )
        XCTAssertEqual(
            AppLocalizer(language: .english, preferredLanguages: ["zh-Hans-CN"]).string("dashboard.title"),
            "Dashboard"
        )
    }

    func testTemperatureFormatterLocalizesAbnormalStatusAndReason() {
        let sample = try! TemperatureSample.makeInvalid(
            sessionID: UUID(),
            timestamp: Date(timeIntervalSince1970: 10),
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            quality: .stale,
            source: .hidSensors,
            errorCode: "stale"
        )

        XCTAssertEqual(
            TemperatureFormatter.statusText(sample: sample, capability: nil, localizer: .chinese),
            "数据已过期"
        )
        XCTAssertEqual(
            TemperatureFormatter.reasonText(sample: sample, capability: nil, localizer: .chinese),
            "最新读数已经过期。"
        )
    }

    func testTemperatureMetricCatalogIncludesExpectedOverviewMetrics() {
        XCTAssertEqual(
            TemperatureMetricCatalog.overviewMetrics.map(\.domain),
            [.cpu, .gpu, .ssd, .battery, .system, .sensor]
        )
        XCTAssertEqual(
            TemperatureMetricCatalog.compatibilityMetrics.map(\.domain),
            [.cpu, .gpu, .ssd, .battery, .system, .sensor]
        )
        XCTAssertEqual(TemperatureMetricCatalog.menuBarMetric(for: .hottest), nil)
        XCTAssertEqual(TemperatureMetricCatalog.menuBarMetric(for: .cpu)?.metricName, TemperatureMetricName.cpuHottest)
        XCTAssertEqual(TemperatureMetricCatalog.menuBarMetric(for: .cpu)?.averageMetricName, TemperatureMetricName.cpuAverage)
        XCTAssertEqual(TemperatureMetricCatalog.menuBarMetric(for: .gpu)?.averageMetricName, TemperatureMetricName.gpuAverage)
    }

    func testMetricDescriptorFallsBackWhenDetailSelectionBelongsToPreviousDomain() {
        let gpu = TemperatureMetricCatalog.requiredMetric(for: .gpu)
        let ssd = TemperatureMetricCatalog.requiredMetric(for: .ssd)

        XCTAssertEqual(
            gpu.resolvedDetailMetricName(TemperatureMetricName.cpuHottest),
            TemperatureMetricName.gpuHottest
        )
        XCTAssertEqual(
            ssd.resolvedDetailMetricName(TemperatureMetricName.gpuAverage),
            TemperatureMetricName.ssdInternal
        )
        XCTAssertEqual(
            gpu.resolvedDetailMetricName(TemperatureMetricName.gpuAverage),
            TemperatureMetricName.gpuAverage
        )
    }

    func testOverviewSnapshotShowsAllSupportedDomainsAndOnlyUsesValidHottest() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 120)
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU Hottest",
                    valueCelsius: 68.0,
                    source: .hidSensors,
                    rawKey: "pACC MTR Temp Sensor0"
                ),
                TemperatureMetricName.cpuAverage: try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.cpuAverage,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU Average",
                    valueCelsius: 62.0,
                    source: .hidSensors
                ),
                TemperatureMetricName.gpuHottest: try TemperatureSample.makeInvalid(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.gpuHottest,
                    domain: .gpu,
                    deviceID: "gpu",
                    displayName: "GPU Hottest",
                    quality: .readFailed,
                    source: .smc,
                    errorCode: "temperatureUnavailable"
                ),
                TemperatureMetricName.ssdInternal: try TemperatureSample.makeInvalid(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.ssdInternal,
                    domain: .ssd,
                    deviceID: "ssd",
                    displayName: "Internal SSD",
                    quality: .unsupported,
                    source: .nvmeSMART,
                    errorCode: "unsupported"
                ),
                TemperatureMetricName.battery: try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.battery,
                    domain: .battery,
                    deviceID: "battery",
                    displayName: "Battery",
                    valueCelsius: 32.0,
                    source: .batteryIORegistry
                ),
            ],
            capabilitiesByDomain: [
                .cpu: capability(sessionID: sessionID, domain: .cpu, source: .hidSensors, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .gpu: capability(sessionID: sessionID, domain: .gpu, source: .smc, supported: false, readable: false, reasonCode: "readFailed", timestamp: timestamp),
                .ssd: capability(sessionID: sessionID, domain: .ssd, source: .nvmeSMART, supported: false, readable: false, reasonCode: "unsupported", timestamp: timestamp),
                .battery: capability(sessionID: sessionID, domain: .battery, source: .batteryIORegistry, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
            ],
            hottestValidSample: try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: timestamp,
                metricName: TemperatureMetricName.cpuHottest,
                domain: .cpu,
                deviceID: "cpu",
                displayName: "CPU Hottest",
                valueCelsius: 68.0,
                source: .hidSensors,
                rawKey: "pACC MTR Temp Sensor0"
            )
        )

        let snapshot = TemperatureOverviewSnapshot(liveState: state, settings: .default, localizer: .english)

        XCTAssertEqual(snapshot.hottestValueText, "68°C")
        XCTAssertEqual(snapshot.rows.map(\.domain), [.cpu, .gpu, .ssd, .battery, .system, .sensor])
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .cpu })?.averageValueText, "62°C")
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .gpu })?.abnormalStatusText, "Read failed")
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .battery })?.primaryValueText, "32°C")
        XCTAssertEqual(snapshot.availableMetricCount, 2)
    }

    func testOverviewSnapshotMarksStaleAndUnavailableStates() {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 200)
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: staleSample(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.cpuHottest
                )
            ],
            capabilitiesByDomain: [
                .cpu: capability(sessionID: sessionID, domain: .cpu, source: .hidSensors, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .ssd: capability(sessionID: sessionID, domain: .ssd, source: .nvmeSMART, supported: false, readable: false, reasonCode: "readFailed", timestamp: timestamp),
            ],
            hottestValidSample: nil
        )

        let snapshot = TemperatureOverviewSnapshot(liveState: state, settings: .default, localizer: .english)

        XCTAssertEqual(snapshot.hottestValueText, "--°C")
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .cpu })?.abnormalStatusText, "Stale")
        XCTAssertNil(snapshot.rows.first(where: { $0.domain == .cpu })?.primaryValueText)
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .cpu })?.isStale, true)
    }

    func testCompatibilitySnapshotIncludesUnavailableReasons() {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 300)
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [:],
            capabilitiesByDomain: [
                .gpu: capability(sessionID: sessionID, domain: .gpu, source: .smc, supported: false, readable: false, reasonCode: "unsupported", timestamp: timestamp),
            ],
            hottestValidSample: nil
        )

        let snapshot = CompatibilitySnapshot(liveState: state, localizer: .english)

        XCTAssertEqual(snapshot.rows.map(\.domain), [.cpu, .gpu, .ssd, .battery, .system, .sensor])
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .gpu })?.statusText, "Unsupported")
        XCTAssertEqual(
            snapshot.rows.first(where: { $0.domain == .gpu })?.reasonText,
            "This temperature metric is not supported on this Mac."
        )
    }

    func testMenuBarTitleFormatterUsesConfiguredMetricAndKeepsTitleShort() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 400)
        let cpu = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            valueCelsius: 72.4,
            source: .hidSensors
        )
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [TemperatureMetricName.cpuHottest: cpu],
            capabilitiesByDomain: [.cpu: capability(sessionID: sessionID, domain: .cpu, source: .hidSensors, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp)],
            hottestValidSample: cpu
        )

        let title = MenuBarTitleFormatter.title(
            liveState: state,
            settings: AppSettings.default
        )

        XCTAssertEqual(title.text, "72°C")
        XCTAssertLessThanOrEqual(title.fullText.count, 30)
    }

    func testMenuBarTitleFormatterUsesLastHottestValueWhenAllMetricsAreStale() throws {
        let sessionID = UUID()
        let staleAt = Date(timeIntervalSince1970: 420)
        let staleCPU = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: staleAt,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            quality: .stale,
            source: .hidSensors,
            errorCode: "stale"
        )
        let staleGPU = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: staleAt,
            metricName: TemperatureMetricName.gpuHottest,
            domain: .gpu,
            deviceID: "gpu",
            displayName: "GPU",
            quality: .stale,
            source: .smc,
            errorCode: "stale"
        )
        let lastCPU = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: staleAt.addingTimeInterval(-10),
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            valueCelsius: 72,
            source: .hidSensors
        )
        let lastGPU = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: staleAt.addingTimeInterval(-12),
            metricName: TemperatureMetricName.gpuHottest,
            domain: .gpu,
            deviceID: "gpu",
            displayName: "GPU",
            valueCelsius: 68,
            source: .smc
        )
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: staleAt,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: staleCPU,
                TemperatureMetricName.gpuHottest: staleGPU,
            ],
            capabilitiesByDomain: [:],
            hottestValidSample: nil,
            lastValidSamplesByMetricName: [
                TemperatureMetricName.cpuHottest: lastCPU,
                TemperatureMetricName.gpuHottest: lastGPU,
            ]
        )

        var settings = AppSettings.default
        settings.language = .english

        let title = MenuBarTitleFormatter.title(
            liveState: state,
            settings: settings
        )

        XCTAssertEqual(title.text, "72°C")
        XCTAssertEqual(title.statusSuffix, "stale")
        XCTAssertEqual(title.isStale, true)
    }

    func testTemperatureFormatterFallsBackToRawAttributeKeysWhenRawKeyMissing() {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1000)
        let sample = try! TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.systemHottest,
            domain: .system,
            deviceID: "system",
            displayName: "System Hottest",
            quality: .readFailed,
            source: .smc,
            errorCode: "readFailed",
            attributes: ["rawKeys": "A, B, C"]
        )

        let row = TemperatureOverviewSnapshot.Row(
            domain: .system,
            metricName: TemperatureMetricName.systemHottest,
            title: "System",
            primaryValueText: nil,
            averageValueText: nil,
            abnormalStatusText: TemperatureFormatter.statusText(sample: sample, capability: nil),
            sourceText: TemperatureFormatter.sourceText(sample: sample, capability: nil),
            reasonText: TemperatureFormatter.reasonText(sample: sample, capability: nil),
            rawKey: TemperatureFormatter.rawKeyText(sample: sample, capability: nil),
            isStale: false
        )

        XCTAssertEqual(row.rawKey, "A, B, C")
        XCTAssertEqual(row.reasonText, "ChipTemp could not read the latest temperature.")
        XCTAssertEqual(
            TemperatureFormatter.reasonText(sample: sample, capability: nil, localizer: .chinese),
            "芯温无法读取最新温度。"
        )
        XCTAssertEqual(row.abnormalStatusText, "Read failed")
    }

    func testDetailSnapshotFormatsStatisticsAndDoesNotFabricateZeroValues() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 100)
        let first = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: base,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            valueCelsius: 60,
            source: .hidSensors
        )
        let latest = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: base.addingTimeInterval(5),
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            valueCelsius: 72,
            source: .hidSensors
        )
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [first, latest],
            gaps: [],
            statistics: TemperatureSeriesStatistics.compute(samples: [first, latest])
        )

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .cpu),
            series: series,
            currentSample: latest,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .cpu,
                source: .hidSensors,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: latest.timestamp
            ),
            lastValidSample: latest,
            fallbackText: "Read failed",
            settings: .default
        )

        XCTAssertEqual(snapshot.currentValueText, "72°C")
        XCTAssertEqual(snapshot.maximumText, "72°C")
        XCTAssertEqual(snapshot.minimumText, "60°C")
        XCTAssertEqual(snapshot.averageText, "66°C")
        XCTAssertEqual(snapshot.statusText, "Valid")
        XCTAssertEqual(snapshot.sampleSummaryText, "2 samples")
    }

    func testDetailSnapshotShowsFallbackWhenNoValidSamplesExist() throws {
        let sessionID = UUID()
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [
                try TemperatureSample.makeInvalid(
                    sessionID: sessionID,
                    timestamp: Date(timeIntervalSince1970: 100),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    quality: .readFailed,
                    source: .hidSensors,
                    errorCode: "readFailed"
                ),
            ],
            gaps: [],
            statistics: .empty
        )

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .cpu),
            series: series,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "Read failed",
            settings: .default
        )

        XCTAssertEqual(snapshot.currentValueText, "--°C")
        XCTAssertEqual(snapshot.statusText, "Read failed")
        XCTAssertEqual(snapshot.sampleSummaryText, "0 samples")
        XCTAssertEqual(snapshot.trendFallbackText, "No samples in selected range")
        XCTAssertEqual(snapshot.maximumText, "--")
        XCTAssertEqual(snapshot.averageText, "--")
    }

    func testDetailSnapshotUsesCurrentLiveStateForStatusAndSource() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 800)
        let lastValid = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: base,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            valueCelsius: 74,
            source: .hidSensors
        )
        let stale = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: base.addingTimeInterval(30),
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            quality: .stale,
            source: .hidSensors,
            errorCode: "stale"
        )
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [lastValid],
            gaps: [],
            statistics: TemperatureSeriesStatistics.compute(samples: [lastValid])
        )

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .cpu),
            series: series,
            currentSample: stale,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .cpu,
                source: .hidSensors,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: stale.timestamp
            ),
            lastValidSample: lastValid,
            fallbackText: "Waiting",
            settings: .default
        )

        XCTAssertEqual(snapshot.currentValueText, "74°C")
        XCTAssertEqual(snapshot.statusText, "Stale")
        XCTAssertEqual(snapshot.sourceText, "HID Sensors")
        XCTAssertEqual(snapshot.sampleSummaryText, "1 sample")
    }

    func testPopupRowModelOmitsNormalStatusAndReason() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 900)
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: timestamp,
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 67,
                    source: .hidSensors
                ),
            ],
            capabilitiesByDomain: [:],
            hottestValidSample: try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: timestamp,
                metricName: TemperatureMetricName.cpuHottest,
                domain: .cpu,
                deviceID: "cpu",
                displayName: "CPU",
                valueCelsius: 67,
                source: .hidSensors
            )
        )

        let snapshot = TemperatureOverviewSnapshot(liveState: state, settings: .default, localizer: .english)
        let row = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .cpu }))
        let model = MenuBarPopupRowModel(row: row)

        XCTAssertEqual(model.valueText, "67°C")
        XCTAssertNil(model.statusText)
        XCTAssertNil(model.reasonText)
    }

    func testTrendSegmentsBreakAtGapBoundaries() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 100)
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base,
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 60,
                    source: .hidSensors
                ),
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base.addingTimeInterval(5),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 62,
                    source: .hidSensors
                ),
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base.addingTimeInterval(20),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 68,
                    source: .hidSensors
                ),
            ],
            gaps: [
                TimelineEvent(
                    id: UUID(),
                    sessionID: sessionID,
                    eventType: .systemSleepStarted,
                    startedAt: base.addingTimeInterval(8),
                    endedAt: base.addingTimeInterval(18),
                    domain: .cpu,
                    metricName: TemperatureMetricName.cpuHottest,
                    reasonCode: "sleep",
                    message: "sleep"
                )
            ]
        )

        let segments = TemperatureTrendSegments.segments(for: series)

        XCTAssertEqual(segments.count, 2)
        XCTAssertEqual(segments[0].count, 2)
        XCTAssertEqual(segments[1].count, 1)
    }

    func testTrendSegmentsSplitAtGapEndBoundary() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 100)
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base,
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 60,
                    source: .hidSensors
                ),
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base.addingTimeInterval(18),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 62,
                    source: .hidSensors
                ),
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base.addingTimeInterval(20),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 68,
                    source: .hidSensors
                ),
            ],
            gaps: [
                TimelineEvent(
                    id: UUID(),
                    sessionID: sessionID,
                    eventType: .systemSleepStarted,
                    startedAt: base.addingTimeInterval(8),
                    endedAt: base.addingTimeInterval(18),
                    domain: .cpu,
                    metricName: TemperatureMetricName.cpuHottest,
                    reasonCode: "sleep",
                    message: "sleep"
                )
            ]
        )

        let segments = TemperatureTrendSegments.segments(for: series)

        XCTAssertEqual(segments.count, 2)
        XCTAssertEqual(segments[0].map(\.timestamp), [base])
        XCTAssertEqual(segments[1].map(\.timestamp), [base.addingTimeInterval(18), base.addingTimeInterval(20)])
    }

    func testTrendRenderSegmentsExposeStableSeriesIDs() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 200)
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base,
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 60,
                    source: .hidSensors
                ),
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base.addingTimeInterval(5),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 62,
                    source: .hidSensors
                ),
                try TemperatureSample.makeValid(
                    sessionID: sessionID,
                    timestamp: base.addingTimeInterval(20),
                    metricName: TemperatureMetricName.cpuHottest,
                    domain: .cpu,
                    deviceID: "cpu",
                    displayName: "CPU",
                    valueCelsius: 68,
                    source: .hidSensors
                ),
            ],
            gaps: [
                TimelineEvent(
                    id: UUID(),
                    sessionID: sessionID,
                    eventType: .systemSleepStarted,
                    startedAt: base.addingTimeInterval(8),
                    endedAt: base.addingTimeInterval(18),
                    domain: .cpu,
                    metricName: TemperatureMetricName.cpuHottest,
                    reasonCode: "sleep",
                    message: "sleep"
                )
            ]
        )

        let renderSegments = TemperatureTrendSegments.renderSegments(for: series)

        XCTAssertEqual(renderSegments.map(\.id), ["cpu.temperature.hottest-segment-0", "cpu.temperature.hottest-segment-1"])
        XCTAssertEqual(renderSegments.map(\.samples.count), [2, 1])
    }

    func testOverviewSnapshotExposesHottestDomainTitleTotalCountAndShortSourceText() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_200)
        let cpuSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU Hottest",
            valueCelsius: 71.0,
            source: .hidSensors
        )
        let gpuSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.gpuHottest,
            domain: .gpu,
            deviceID: "gpu",
            displayName: "GPU Hottest",
            valueCelsius: 58.0,
            source: .smc
        )
        let ssdSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.ssdInternal,
            domain: .ssd,
            deviceID: "ssd",
            displayName: "Internal SSD",
            valueCelsius: 41.0,
            source: .nvmeSMART
        )
        let batterySample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.battery,
            domain: .battery,
            deviceID: "battery",
            displayName: "Battery",
            valueCelsius: 33.0,
            source: .batteryIORegistry
        )

        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: cpuSample,
                TemperatureMetricName.gpuHottest: gpuSample,
                TemperatureMetricName.ssdInternal: ssdSample,
                TemperatureMetricName.battery: batterySample,
            ],
            capabilitiesByDomain: [
                .cpu: capability(sessionID: sessionID, domain: .cpu, source: .hidSensors, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .gpu: capability(sessionID: sessionID, domain: .gpu, source: .smc, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .ssd: capability(sessionID: sessionID, domain: .ssd, source: .nvmeSMART, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .battery: capability(sessionID: sessionID, domain: .battery, source: .batteryIORegistry, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
            ],
            hottestValidSample: cpuSample
        )

        let snapshot = TemperatureOverviewSnapshot(liveState: state, settings: .default, localizer: .english)

        XCTAssertEqual(snapshot.hottestDomainTitle, AppLocalizer.english.metricTitle(for: .cpu))
        XCTAssertEqual(snapshot.totalMetricCount, 6)
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .battery })?.shortSourceText, "IORegistry")
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .ssd })?.shortSourceText, "SMART")
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .cpu })?.shortSourceText, "HID")
        XCTAssertEqual(snapshot.rows.first(where: { $0.domain == .gpu })?.shortSourceText, "SMC")
    }

    func testCompatibilitySnapshotSuppressesHealthyOkReasonAndKeepsAbnormalReason() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_300)
        let cpuSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU Hottest",
            valueCelsius: 64.0,
            source: .hidSensors
        )
        let ssdFailed = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.ssdInternal,
            domain: .ssd,
            deviceID: "ssd",
            displayName: "Internal SSD",
            quality: .readFailed,
            source: .nvmeSMART,
            errorCode: "readFailed"
        )

        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: cpuSample,
                TemperatureMetricName.ssdInternal: ssdFailed,
            ],
            capabilitiesByDomain: [
                .cpu: capability(sessionID: sessionID, domain: .cpu, source: .hidSensors, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .battery: capability(sessionID: sessionID, domain: .battery, source: .batteryIORegistry, supported: true, readable: true, reasonCode: "valid", timestamp: timestamp),
                .gpu: capability(sessionID: sessionID, domain: .gpu, source: .smc, supported: false, readable: false, reasonCode: "unsupported", timestamp: timestamp),
                .ssd: capability(sessionID: sessionID, domain: .ssd, source: .nvmeSMART, supported: false, readable: false, reasonCode: "readFailed", timestamp: timestamp),
            ],
            hottestValidSample: cpuSample
        )

        let snapshot = CompatibilitySnapshot(liveState: state, localizer: .english)

        let cpuRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .cpu }))
        XCTAssertTrue(cpuRow.isHealthy)
        XCTAssertNil(cpuRow.abnormalReasonText)

        let batteryRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .battery }))
        XCTAssertTrue(batteryRow.isHealthy)
        XCTAssertNil(batteryRow.abnormalReasonText)

        let gpuRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .gpu }))
        XCTAssertFalse(gpuRow.isHealthy)
        XCTAssertEqual(gpuRow.reasonText, "This temperature metric is not supported on this Mac.")
        XCTAssertEqual(gpuRow.abnormalReasonText, gpuRow.reasonText)

        let ssdRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .ssd }))
        XCTAssertFalse(ssdRow.isHealthy)
        XCTAssertEqual(ssdRow.reasonText, "ChipTemp could not read the latest temperature.")
        XCTAssertEqual(ssdRow.abnormalReasonText, ssdRow.reasonText)
    }

    func testCompatibilitySnapshotPopulatesOverviewItemsForSupportedAndUnsupportedDevices() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_500)
        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [:],
            capabilitiesByDomain: [:],
            hottestValidSample: nil
        )
        let supportedContext = FirstRunGuideContext(
            modelIdentifier: "Mac15,12",
            chipName: "Apple M3",
            isAppleSilicon: true,
            isMacBookAir: true
        )

        let englishSnapshot = CompatibilitySnapshot(
            liveState: state,
            localizer: .english,
            deviceContext: supportedContext
        )
        XCTAssertEqual(englishSnapshot.overviewItems.map(\.kind), [.model, .chip, .supportScope, .updatedAt])
        XCTAssertEqual(englishSnapshot.overviewItem(.model)?.valueText, "MacBook Air 13\"")
        XCTAssertEqual(englishSnapshot.overviewItem(.model)?.helpText, "MacBook Air 13\" (Mac15,12)")
        XCTAssertEqual(englishSnapshot.overviewItem(.model)?.tone, .info)
        XCTAssertEqual(englishSnapshot.overviewItem(.chip)?.valueText, "Apple M3")
        XCTAssertEqual(englishSnapshot.overviewItem(.chip)?.tone, .indigo)
        XCTAssertEqual(englishSnapshot.overviewItem(.supportScope)?.valueText, "In Scope")
        XCTAssertEqual(englishSnapshot.overviewItem(.supportScope)?.tone, .healthy)
        XCTAssertEqual(englishSnapshot.overviewItem(.updatedAt)?.isPlaceholder, false)
        XCTAssertEqual(englishSnapshot.overviewItem(.updatedAt)?.tone, .copper)

        let unsupportedContext = FirstRunGuideContext(
            modelIdentifier: "Mac14,9",
            chipName: "Apple M2 Pro",
            isAppleSilicon: true,
            isMacBookAir: false
        )
        let chineseSnapshot = CompatibilitySnapshot(
            liveState: state,
            localizer: .chinese,
            deviceContext: unsupportedContext
        )
        XCTAssertEqual(chineseSnapshot.overviewItem(.model)?.label, "机型")
        XCTAssertEqual(chineseSnapshot.overviewItem(.model)?.valueText, "MacBook Pro 14\"")
        XCTAssertEqual(chineseSnapshot.overviewItem(.model)?.helpText, "MacBook Pro 14\" (Mac14,9)")
        XCTAssertEqual(chineseSnapshot.overviewItem(.chip)?.label, "芯片")
        XCTAssertEqual(chineseSnapshot.overviewItem(.supportScope)?.label, "兼容范围")
        XCTAssertEqual(chineseSnapshot.overviewItem(.supportScope)?.valueText, "不在范围内")
        XCTAssertEqual(chineseSnapshot.overviewItem(.supportScope)?.tone, .warning)
        XCTAssertEqual(chineseSnapshot.overviewItem(.updatedAt)?.label, "最近更新")
    }

    func testCompatibilitySnapshotWithoutDeviceContextUsesNeutralPlaceholders() {
        let snapshot = CompatibilitySnapshot(liveState: nil, localizer: .english)

        XCTAssertEqual(snapshot.overviewItems.map(\.kind), [.model, .chip, .supportScope, .updatedAt])
        for item in snapshot.overviewItems {
            XCTAssertEqual(item.valueText, "--")
            XCTAssertTrue(item.isPlaceholder)
            XCTAssertEqual(item.tone, .neutral)
        }
    }

    func testNewUILocalizationKeysResolveInChineseAndEnglish() {
        let keys = [
            "compatibility.column.device",
            "compatibility.column.source",
            "compatibility.column.rawKey",
            "compatibility.column.status",
            "detail.intervalShort",
            "detail.rawKeyLabel",
            "detail.badge.live",
            "detail.badge.readOnly",
            "detail.badge.peakValue",
            "detail.updatedAt",
            "detail.vsCurrent",
            "detail.atPeakNow",
            "detail.vsAverage",
            "detail.lowAt",
            "detail.spread",
            "detail.relative.justNow",
            "detail.relative.minutesAgo",
            "detail.relative.hoursAgo",
            "popup.averageCompact",
            "detail.meta.interval",
            "detail.meta.intervalValue",
            "detail.meta.status",
            "detail.meta.samples",
            "compatibility.meta.model",
            "compatibility.meta.chip",
            "compatibility.meta.scope",
            "compatibility.meta.updatedAt",
            "compatibility.action.viewDetail",
            "compatibility.action.copyRawKey",
        ]

        for key in keys {
            let chinese = AppLocalizer.chinese.string(key)
            let english = AppLocalizer.english.string(key)
            XCTAssertFalse(chinese.isEmpty, "Chinese localization should not be empty for \(key)")
            XCTAssertNotEqual(chinese, key, "Chinese localization should resolve for \(key)")
            XCTAssertFalse(english.isEmpty, "English localization should not be empty for \(key)")
            XCTAssertNotEqual(english, key, "English localization should resolve for \(key)")
        }

        XCTAssertEqual(AppLocalizer.chinese.metricTitle(for: .ssd), "SSD")
        XCTAssertEqual(AppLocalizer.english.metricTitle(for: .ssd), "SSD")
    }

    func testTemperatureUnitTypographySplitsUnitsAndScalesDownSystemFont() throws {
        XCTAssertEqual(
            TemperatureUnitTypography.segments(in: "52°C"),
            [.text("52"), .unit("°C")]
        )
        XCTAssertEqual(
            TemperatureUnitTypography.segments(in: "--°F"),
            [.text("--"), .unit("°F")]
        )
        XCTAssertEqual(
            TemperatureUnitTypography.segments(in: "平均 38°C"),
            [.text("平均 38"), .unit("°C")]
        )
        XCTAssertEqual(
            TemperatureUnitTypography.segments(in: "10:27 · 39℉"),
            [.text("10:27 · 39"), .unit("°F")]
        )
        XCTAssertEqual(
            TemperatureUnitTypography.segments(in: "SMC"),
            [.text("SMC")]
        )

        XCTAssertEqual(TemperatureUnitTypography.unitPointSize(for: 30), 24)
        XCTAssertEqual(TemperatureUnitTypography.unitPointSize(for: 20), 16)
        XCTAssertEqual(TemperatureUnitTypography.unitPointSize(for: 15), 13)
        XCTAssertEqual(TemperatureUnitTypography.unitPointSize(for: 13), 11)

        let title = TemperatureDisplayText(text: "52°C", statusSuffix: nil, isStale: false)
        let attributed = TemperatureUnitTypography.menuBarAttributedString(for: title)
        XCTAssertEqual(attributed.string, "52°C")

        let numberFont = try XCTUnwrap(attributed.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        let unitFont = try XCTUnwrap(attributed.attribute(.font, at: 2, effectiveRange: nil) as? NSFont)
        XCTAssertNotEqual(unitFont.familyName, "Times New Roman")
        XCTAssertEqual(unitFont.familyName, numberFont.familyName)
        XCTAssertLessThan(unitFont.pointSize, numberFont.pointSize)
    }

    func testAppLocalizerResolvesAppearanceLabels() {
        XCTAssertEqual(AppLocalizer.chinese.appearanceLabel(.system), "跟随系统")
        XCTAssertEqual(AppLocalizer.chinese.appearanceLabel(.light), "浅色")
        XCTAssertEqual(AppLocalizer.chinese.appearanceLabel(.dark), "深色")

        XCTAssertEqual(AppLocalizer.english.appearanceLabel(.system), "Follow System")
        XCTAssertEqual(AppLocalizer.english.appearanceLabel(.light), "Light")
        XCTAssertEqual(AppLocalizer.english.appearanceLabel(.dark), "Dark")
    }

    func testAppAppearanceControllerMapsNSAppearance() {
        XCTAssertNil(AppAppearanceController.nsAppearance(for: .system))
        XCTAssertEqual(AppAppearanceController.nsAppearance(for: .light)?.name, .aqua)
        XCTAssertEqual(AppAppearanceController.nsAppearance(for: .dark)?.name, .darkAqua)
    }

    func testDetailSnapshotTitleReflectsSelectedHottestOrAverageMetric() {
        let cpuDescriptor = TemperatureMetricCatalog.requiredMetric(for: .cpu)
        let gpuDescriptor = TemperatureMetricCatalog.requiredMetric(for: .gpu)
        let ssdDescriptor = TemperatureMetricCatalog.requiredMetric(for: .ssd)

        let cpuHottestZh = TemperatureDetailSnapshot(
            descriptor: cpuDescriptor,
            selectedMetricName: TemperatureMetricName.cpuHottest,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese
        )
        let cpuAverageZh = TemperatureDetailSnapshot(
            descriptor: cpuDescriptor,
            selectedMetricName: TemperatureMetricName.cpuAverage,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese
        )
        let cpuHottestEn = TemperatureDetailSnapshot(
            descriptor: cpuDescriptor,
            selectedMetricName: TemperatureMetricName.cpuHottest,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "Waiting",
            settings: .default,
            localizer: .english
        )
        let cpuAverageEn = TemperatureDetailSnapshot(
            descriptor: cpuDescriptor,
            selectedMetricName: TemperatureMetricName.cpuAverage,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "Waiting",
            settings: .default,
            localizer: .english
        )
        let gpuHottestZh = TemperatureDetailSnapshot(
            descriptor: gpuDescriptor,
            selectedMetricName: TemperatureMetricName.gpuHottest,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese
        )
        let gpuAverageZh = TemperatureDetailSnapshot(
            descriptor: gpuDescriptor,
            selectedMetricName: TemperatureMetricName.gpuAverage,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese
        )
        let ssdZh = TemperatureDetailSnapshot(
            descriptor: ssdDescriptor,
            selectedMetricName: TemperatureMetricName.ssdInternal,
            series: nil,
            currentSample: nil,
            currentCapability: nil,
            lastValidSample: nil,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese
        )

        XCTAssertEqual(cpuHottestZh.title, "CPU 最高温")
        XCTAssertEqual(cpuAverageZh.title, "CPU 平均")
        XCTAssertEqual(cpuHottestEn.title, "CPU Hottest")
        XCTAssertEqual(cpuAverageEn.title, "CPU Average")
        XCTAssertEqual(gpuHottestZh.title, "GPU 最高温")
        XCTAssertEqual(gpuAverageZh.title, "GPU 平均")
        XCTAssertEqual(ssdZh.title, "SSD")
    }

    func testTrendAxisDomainComputesFixedWindowAndSafeSessionSpan() {
        let now = Date(timeIntervalSince1970: 1_700_010_000)

        let fifteenMinutes = TemperatureTrendAxisDomain.xDomain(
            range: .fifteenMinutes,
            sessionStartedAt: now.addingTimeInterval(-300),
            now: now
        )
        XCTAssertEqual(fifteenMinutes.upperBound, now)
        XCTAssertEqual(fifteenMinutes.upperBound.timeIntervalSince(fifteenMinutes.lowerBound), 900, accuracy: 0.001)

        let oneHour = TemperatureTrendAxisDomain.xDomain(
            range: .oneHour,
            sessionStartedAt: now.addingTimeInterval(-300),
            now: now
        )
        XCTAssertEqual(oneHour.upperBound, now)
        XCTAssertEqual(oneHour.upperBound.timeIntervalSince(oneHour.lowerBound), 3_600, accuracy: 0.001)

        let sixHours = TemperatureTrendAxisDomain.xDomain(
            range: .sixHours,
            sessionStartedAt: now.addingTimeInterval(-300),
            now: now
        )
        XCTAssertEqual(sixHours.upperBound, now)
        XCTAssertEqual(sixHours.upperBound.timeIntervalSince(sixHours.lowerBound), 21_600, accuracy: 0.001)

        let zeroDurationSession = TemperatureTrendAxisDomain.xDomain(
            range: .allSession,
            sessionStartedAt: now,
            now: now
        )
        XCTAssertEqual(zeroDurationSession.lowerBound, now)
        XCTAssertEqual(zeroDurationSession.upperBound.timeIntervalSince(zeroDurationSession.lowerBound), 60, accuracy: 0.001)

        let sixMinuteSession = TemperatureTrendAxisDomain.xDomain(
            range: .allSession,
            sessionStartedAt: now.addingTimeInterval(-360),
            now: now
        )
        XCTAssertEqual(sixMinuteSession.lowerBound, now.addingTimeInterval(-360))
        XCTAssertEqual(sixMinuteSession.upperBound, now)
    }

    func testTrendAxisDomainComputesPaddedNonZeroYDomain() {
        let celsiusDomain = TemperatureTrendAxisDomain.yDomain(celsiusValues: [36.0, 44.0], unit: .celsius)
        XCTAssertEqual(celsiusDomain, 30.0 ... 50.0)
        XCTAssertGreaterThan(celsiusDomain.lowerBound, 0)

        let fahrenheitDomain = TemperatureTrendAxisDomain.yDomain(celsiusValues: [36.0, 44.0], unit: .fahrenheit)
        XCTAssertGreaterThan(fahrenheitDomain.lowerBound, 0)
        XCTAssertGreaterThanOrEqual(fahrenheitDomain.upperBound - fahrenheitDomain.lowerBound, 35.0)
        XCTAssertLessThanOrEqual(fahrenheitDomain.lowerBound, 36.0 * 9 / 5 + 32)
        XCTAssertGreaterThanOrEqual(fahrenheitDomain.upperBound, 44.0 * 9 / 5 + 32)

        XCTAssertEqual(TemperatureTrendAxisDomain.yDomain(celsiusValues: [], unit: .celsius), 20.0 ... 60.0)
        XCTAssertEqual(TemperatureTrendAxisDomain.yDomain(celsiusValues: [], unit: .fahrenheit), 68.0 ... 140.0)
    }

    func testDetailSnapshotBuildsSixBalancedStatCardsInChinese() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_020_000)
        let samples = [
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base,
                metricName: TemperatureMetricName.gpuHottest,
                domain: .gpu,
                deviceID: "gpu",
                displayName: "GPU",
                valueCelsius: 31,
                source: .smc
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(15),
                metricName: TemperatureMetricName.gpuHottest,
                domain: .gpu,
                deviceID: "gpu",
                displayName: "GPU",
                valueCelsius: 31,
                source: .smc
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(30),
                metricName: TemperatureMetricName.gpuHottest,
                domain: .gpu,
                deviceID: "gpu",
                displayName: "GPU",
                valueCelsius: 31,
                source: .smc
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(45),
                metricName: TemperatureMetricName.gpuHottest,
                domain: .gpu,
                deviceID: "gpu",
                displayName: "GPU",
                valueCelsius: 31,
                source: .smc
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(60),
                metricName: TemperatureMetricName.gpuHottest,
                domain: .gpu,
                deviceID: "gpu",
                displayName: "GPU",
                valueCelsius: 56,
                source: .smc
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(125),
                metricName: TemperatureMetricName.gpuHottest,
                domain: .gpu,
                deviceID: "gpu",
                displayName: "GPU",
                valueCelsius: 42,
                source: .smc
            ),
        ]
        let latest = try XCTUnwrap(samples.last)
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.gpuHottest,
            domain: .gpu,
            samples: samples,
            gaps: [],
            statistics: TemperatureSeriesStatistics.compute(samples: samples)
        )

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .gpu),
            selectedMetricName: TemperatureMetricName.gpuHottest,
            series: series,
            currentSample: latest,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .gpu,
                source: .smc,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: latest.timestamp
            ),
            lastValidSample: latest,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese,
            selectedRange: .fifteenMinutes,
            referenceNow: base.addingTimeInterval(125)
        )

        XCTAssertEqual(
            snapshot.statCards.map(\.kind),
            [.current, .maximum, .minimum, .average, .peakTime, .source]
        )

        let currentCard = try XCTUnwrap(snapshot.card(.current))
        XCTAssertEqual(currentCard.iconName, "thermometer.medium")
        XCTAssertEqual(currentCard.primaryFontSize, 19)
        XCTAssertEqual(currentCard.badgeText, "实时")
        XCTAssertEqual(currentCard.primaryText, "42°C")
        XCTAssertTrue(try XCTUnwrap(currentCard.secondaryText).hasPrefix("更新于 "))

        let maximumCard = try XCTUnwrap(snapshot.card(.maximum))
        XCTAssertEqual(maximumCard.iconName, "thermometer.high")
        XCTAssertEqual(maximumCard.primaryFontSize, 19)
        XCTAssertEqual(maximumCard.badgeText, "+19°C")
        XCTAssertEqual(maximumCard.primaryText, "56°C")
        XCTAssertEqual(maximumCard.secondaryText, "较当前 +14°C")

        let minimumCard = try XCTUnwrap(snapshot.card(.minimum))
        XCTAssertEqual(minimumCard.iconName, "thermometer.low")
        XCTAssertEqual(minimumCard.primaryFontSize, 19)
        XCTAssertEqual(minimumCard.badgeText, "-6°C")
        XCTAssertEqual(minimumCard.primaryText, "31°C")
        XCTAssertTrue(try XCTUnwrap(minimumCard.secondaryText).hasPrefix("谷值 "))

        let averageCard = try XCTUnwrap(snapshot.card(.average))
        XCTAssertEqual(averageCard.iconName, "chart.line.flattrend.xyaxis")
        XCTAssertEqual(averageCard.primaryFontSize, 19)
        XCTAssertEqual(averageCard.badgeText, "15 分钟")
        XCTAssertEqual(averageCard.primaryText, "37°C")
        XCTAssertEqual(averageCard.secondaryText, "温差 25°C")

        let peakTimeCard = try XCTUnwrap(snapshot.card(.peakTime))
        XCTAssertEqual(peakTimeCard.iconName, "clock")
        XCTAssertEqual(peakTimeCard.primaryFontSize, 19)
        XCTAssertEqual(peakTimeCard.badgeText, "最高 56°C")
        XCTAssertNotEqual(peakTimeCard.primaryText, "--")
        XCTAssertEqual(peakTimeCard.secondaryText, "1 分钟前")

        let sourceCard = try XCTUnwrap(snapshot.card(.source))
        XCTAssertEqual(sourceCard.iconName, "rectangle.connected.to.line.below")
        XCTAssertEqual(sourceCard.primaryFontSize, 18)
        XCTAssertEqual(sourceCard.badgeText, "只读")
        XCTAssertEqual(sourceCard.primaryText, "SMC")
        XCTAssertEqual(sourceCard.secondaryText, "Apple SMC")
    }

    func testDetailSnapshotStatCardsFormatBatterySourceAndFahrenheitDeltasConsistently() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_030_000)
        let lowSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: base,
            metricName: TemperatureMetricName.battery,
            domain: .battery,
            deviceID: "battery",
            displayName: "Battery",
            valueCelsius: 30,
            source: .batteryIORegistry
        )
        let peakSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: base.addingTimeInterval(30),
            metricName: TemperatureMetricName.battery,
            domain: .battery,
            deviceID: "battery",
            displayName: "Battery",
            valueCelsius: 40,
            source: .batteryIORegistry
        )
        let samples = [lowSample, peakSample]
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.battery,
            domain: .battery,
            samples: samples,
            gaps: [],
            statistics: TemperatureSeriesStatistics.compute(samples: samples)
        )

        var settings = AppSettings.default
        settings.temperatureUnit = .fahrenheit

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .battery),
            selectedMetricName: TemperatureMetricName.battery,
            series: series,
            currentSample: peakSample,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .battery,
                source: .batteryIORegistry,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: peakSample.timestamp
            ),
            lastValidSample: peakSample,
            fallbackText: "Waiting",
            settings: settings,
            localizer: .english,
            selectedRange: .oneHour,
            referenceNow: peakSample.timestamp
        )

        let sourceCard = try XCTUnwrap(snapshot.card(.source))
        XCTAssertEqual(sourceCard.primaryText, "IORegistry")
        XCTAssertEqual(sourceCard.secondaryText, "Battery IORegistry")
        XCTAssertEqual(sourceCard.badgeText, "READ-ONLY")

        let maximumCard = try XCTUnwrap(snapshot.card(.maximum))
        XCTAssertEqual(maximumCard.primaryText, "104°F")
        XCTAssertEqual(maximumCard.badgeText, "+9°F")
        XCTAssertEqual(maximumCard.secondaryText, "At peak now")

        let minimumCard = try XCTUnwrap(snapshot.card(.minimum))
        XCTAssertEqual(minimumCard.primaryText, "86°F")
        XCTAssertEqual(minimumCard.badgeText, "-9°F")

        let averageCard = try XCTUnwrap(snapshot.card(.average))
        XCTAssertEqual(averageCard.primaryText, "95°F")
        XCTAssertEqual(averageCard.badgeText, "1h")
        XCTAssertEqual(averageCard.secondaryText, "Spread 18°F")
    }

    func testDetailSnapshotStatCardsOmitDynamicMetadataWhenUnsupportedOrEmpty() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_700_040_000)
        let unsupportedSample = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.ssdInternal,
            domain: .ssd,
            deviceID: "ssd",
            displayName: "Internal SSD",
            quality: .unsupported,
            source: .nvmeSMART,
            errorCode: "unsupported"
        )

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .ssd),
            selectedMetricName: TemperatureMetricName.ssdInternal,
            series: nil,
            currentSample: unsupportedSample,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .ssd,
                source: .nvmeSMART,
                supported: false,
                readable: false,
                reasonCode: "unsupported",
                timestamp: timestamp
            ),
            lastValidSample: nil,
            fallbackText: "Unsupported",
            settings: .default,
            localizer: .english,
            selectedRange: .oneHour,
            referenceNow: timestamp
        )

        let currentCard = try XCTUnwrap(snapshot.card(.current))
        XCTAssertEqual(currentCard.badgeText, "Unsupported")
        XCTAssertEqual(currentCard.primaryText, "--°C")
        XCTAssertNil(currentCard.secondaryText)

        for kind in [TemperatureDetailStatCard.Kind.maximum, .minimum, .peakTime] {
            let card = try XCTUnwrap(snapshot.card(kind))
            XCTAssertNil(card.badgeText)
            XCTAssertEqual(card.primaryText, "--")
            XCTAssertNil(card.secondaryText)
        }

        let averageCard = try XCTUnwrap(snapshot.card(.average))
        XCTAssertEqual(averageCard.primaryText, "--")
        XCTAssertNil(averageCard.secondaryText)

        for card in snapshot.statCards {
            XCTAssertFalse(card.primaryText.contains("0°C"))
            XCTAssertFalse((card.secondaryText ?? "").contains("0°C"))
        }
    }

    func testTemperatureDomainIconsMatchHardwareSemantics() {
        XCTAssertEqual(TemperatureDomainIcon.systemName(for: .cpu), "cpu")
        XCTAssertEqual(TemperatureDomainIcon.systemName(for: .gpu), "memorychip")
        XCTAssertEqual(TemperatureDomainIcon.systemName(for: .ssd), "internaldrive")
        XCTAssertEqual(TemperatureDomainIcon.systemName(for: .battery), "battery.100")
        XCTAssertEqual(TemperatureDomainIcon.systemName(for: .system), "laptopcomputer")
        XCTAssertEqual(TemperatureDomainIcon.systemName(for: .sensor), "sensor.tag.radiowaves.forward")
    }

    func testTemperatureThermalLevelResolvesDomainSpecificThresholdsAndRoundingBoundaries() {
        for domain in [TemperatureDomain.cpu, .gpu, .system, .sensor] {
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 45.0, domain: domain), .normal)
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 59.4, domain: domain), .normal)
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 59.5, domain: domain), .warm)
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 60.0, domain: domain), .warm)
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 79.4, domain: domain), .warm)
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 79.5, domain: domain), .hot)
            XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 80.0, domain: domain), .hot)
        }

        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 40.0, domain: .ssd), .normal)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 49.4, domain: .ssd), .normal)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 49.5, domain: .ssd), .warm)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 64.4, domain: .ssd), .warm)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 64.5, domain: .ssd), .hot)

        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 32.0, domain: .battery), .normal)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 35.4, domain: .battery), .normal)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 35.5, domain: .battery), .warm)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 41.4, domain: .battery), .warm)
        XCTAssertEqual(TemperatureThermalLevel.resolve(celsius: 41.5, domain: .battery), .hot)
    }

    func testOverviewAndPopupSnapshotsExposeThermalLevels() throws {
        let sessionID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_700_050_000)
        let cpuSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU Hottest",
            valueCelsius: 82.0,
            source: .hidSensors
        )
        let batterySample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.battery,
            domain: .battery,
            deviceID: "battery",
            displayName: "Battery",
            valueCelsius: 38.0,
            source: .batteryIORegistry
        )
        let ssdSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.ssdInternal,
            domain: .ssd,
            deviceID: "ssd",
            displayName: "Internal SSD",
            valueCelsius: 40.0,
            source: .nvmeSMART
        )
        let gpuFailed = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.gpuHottest,
            domain: .gpu,
            deviceID: "gpu",
            displayName: "GPU Hottest",
            quality: .readFailed,
            source: .smc,
            errorCode: "readFailed"
        )
        let systemStale = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: timestamp,
            metricName: TemperatureMetricName.systemHottest,
            domain: .system,
            deviceID: "system",
            displayName: "System Hottest",
            quality: .stale,
            source: .smc,
            errorCode: "stale"
        )

        let state = LiveTemperatureState(
            sessionID: sessionID,
            updatedAt: timestamp,
            samplesByMetricName: [
                TemperatureMetricName.cpuHottest: cpuSample,
                TemperatureMetricName.battery: batterySample,
                TemperatureMetricName.ssdInternal: ssdSample,
                TemperatureMetricName.gpuHottest: gpuFailed,
                TemperatureMetricName.systemHottest: systemStale,
            ],
            capabilitiesByDomain: [
                .cpu: capability(sessionID: sessionID, domain: .cpu, source: .hidSensors, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .battery: capability(sessionID: sessionID, domain: .battery, source: .batteryIORegistry, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .ssd: capability(sessionID: sessionID, domain: .ssd, source: .nvmeSMART, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
                .gpu: capability(sessionID: sessionID, domain: .gpu, source: .smc, supported: true, readable: false, reasonCode: "readFailed", timestamp: timestamp),
                .system: capability(sessionID: sessionID, domain: .system, source: .smc, supported: true, readable: true, reasonCode: "ok", timestamp: timestamp),
            ],
            hottestValidSample: cpuSample
        )

        let snapshot = TemperatureOverviewSnapshot(liveState: state, settings: .default, localizer: .chinese)

        XCTAssertEqual(snapshot.hottestThermalLevel, .hot)

        let cpuRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .cpu }))
        XCTAssertEqual(cpuRow.primaryThermalLevel, .hot)
        XCTAssertEqual(MenuBarPopupRowModel(row: cpuRow).thermalLevel, .hot)

        let batteryRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .battery }))
        XCTAssertEqual(batteryRow.primaryThermalLevel, .warm)
        XCTAssertEqual(MenuBarPopupRowModel(row: batteryRow).thermalLevel, .warm)

        let ssdRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .ssd }))
        XCTAssertEqual(ssdRow.primaryThermalLevel, .normal)
        XCTAssertEqual(MenuBarPopupRowModel(row: ssdRow).thermalLevel, .normal)

        let gpuRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .gpu }))
        XCTAssertNil(gpuRow.primaryThermalLevel)
        XCTAssertNil(MenuBarPopupRowModel(row: gpuRow).thermalLevel)

        let systemRow = try XCTUnwrap(snapshot.rows.first(where: { $0.domain == .system }))
        XCTAssertNil(systemRow.primaryThermalLevel)
        XCTAssertNil(MenuBarPopupRowModel(row: systemRow).thermalLevel)
    }

    func testDetailSnapshotBuildsFourUniformMetaItemsWithIconsAndFallback() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_060_000)

        // 场景 1：正常且有 rawKey、有有效样本，间隔 5 秒
        let validSample = try TemperatureSample.makeValid(
            sessionID: sessionID,
            timestamp: base,
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            valueCelsius: 54.0,
            source: .smc,
            rawKey: "Tp0b"
        )
        let validSeries = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: [validSample],
            gaps: [],
            statistics: TemperatureSeriesStatistics.compute(samples: [validSample])
        )
        let healthySnapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .cpu),
            selectedMetricName: TemperatureMetricName.cpuHottest,
            series: validSeries,
            currentSample: validSample,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .cpu,
                source: .smc,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: base
            ),
            lastValidSample: validSample,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese,
            selectedRange: .fifteenMinutes,
            referenceNow: base,
            realtimeIntervalSeconds: 5
        )

        XCTAssertEqual(
            healthySnapshot.metaItems.map(\.kind),
            [.samplingInterval, .status, .samplesInRange, .rawKey]
        )

        let intervalItem = try XCTUnwrap(healthySnapshot.metaItem(.samplingInterval))
        XCTAssertEqual(intervalItem.iconName, "timer")
        XCTAssertEqual(intervalItem.valueText, "5 秒")

        let healthyStatusItem = try XCTUnwrap(healthySnapshot.metaItem(.status))
        XCTAssertEqual(healthyStatusItem.iconName, "checkmark.circle.fill")
        XCTAssertEqual(healthyStatusItem.tone, .healthy)

        let samplesItem = try XCTUnwrap(healthySnapshot.metaItem(.samplesInRange))
        XCTAssertEqual(samplesItem.iconName, "waveform.path.ecg")
        XCTAssertEqual(samplesItem.tone, .indigo)
        XCTAssertFalse(samplesItem.isPlaceholder)

        let rawKeyItem = try XCTUnwrap(healthySnapshot.metaItem(.rawKey))
        XCTAssertEqual(rawKeyItem.iconName, "tag")
        XCTAssertEqual(rawKeyItem.valueText, "Tp0b")
        XCTAssertTrue(rawKeyItem.isMonospacedCode)
        XCTAssertFalse(rawKeyItem.isPlaceholder)
        XCTAssertEqual(rawKeyItem.tone, .copper)

        // 场景 2：unsupported 且无 rawKey、无样本，间隔 30 秒
        let unsupportedSample = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: base,
            metricName: TemperatureMetricName.ssdInternal,
            domain: .ssd,
            deviceID: "ssd",
            displayName: "Internal SSD",
            quality: .unsupported,
            source: .nvmeSMART,
            errorCode: "unsupported"
        )
        let unsupportedSnapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .ssd),
            selectedMetricName: TemperatureMetricName.ssdInternal,
            series: nil,
            currentSample: unsupportedSample,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .ssd,
                source: .nvmeSMART,
                supported: false,
                readable: false,
                reasonCode: "unsupported",
                timestamp: base
            ),
            lastValidSample: nil,
            fallbackText: "不支持",
            settings: .default,
            localizer: .chinese,
            selectedRange: .oneHour,
            referenceNow: base,
            realtimeIntervalSeconds: 30
        )

        XCTAssertEqual(
            unsupportedSnapshot.metaItems.map(\.kind),
            [.samplingInterval, .status, .samplesInRange, .rawKey]
        )
        XCTAssertEqual(unsupportedSnapshot.metaItem(.samplingInterval)?.valueText, "30 秒")

        let unsupportedStatusItem = try XCTUnwrap(unsupportedSnapshot.metaItem(.status))
        XCTAssertEqual(unsupportedStatusItem.iconName, "minus.circle.fill")
        XCTAssertEqual(unsupportedStatusItem.tone, .neutral)

        let missingRawKeyItem = try XCTUnwrap(unsupportedSnapshot.metaItem(.rawKey))
        XCTAssertEqual(missingRawKeyItem.valueText, "—")
        XCTAssertFalse(missingRawKeyItem.isMonospacedCode)
        XCTAssertTrue(missingRawKeyItem.isPlaceholder)
        XCTAssertEqual(missingRawKeyItem.tone, .neutral)

        // 场景 3：stale 状态
        let staleCurrent = try TemperatureSample.makeInvalid(
            sessionID: sessionID,
            timestamp: base.addingTimeInterval(30),
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            deviceID: "cpu",
            displayName: "CPU",
            quality: .stale,
            source: .smc,
            errorCode: "stale"
        )
        let staleSnapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .cpu),
            selectedMetricName: TemperatureMetricName.cpuHottest,
            series: validSeries,
            currentSample: staleCurrent,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .cpu,
                source: .smc,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: staleCurrent.timestamp
            ),
            lastValidSample: validSample,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese,
            selectedRange: .fifteenMinutes,
            referenceNow: staleCurrent.timestamp,
            realtimeIntervalSeconds: 5
        )

        let staleStatusItem = try XCTUnwrap(staleSnapshot.metaItem(.status))
        XCTAssertEqual(staleStatusItem.iconName, "clock.badge.exclamationmark")
        XCTAssertEqual(staleStatusItem.tone, .warning)
    }

    func testDetailSnapshotStatCardsAssignThermalLevelsOnlyToTemperatureCards() throws {
        let sessionID = UUID()
        let base = Date(timeIntervalSince1970: 1_700_070_000)
        let samples = [
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base,
                metricName: TemperatureMetricName.cpuHottest,
                domain: .cpu,
                deviceID: "cpu",
                displayName: "CPU",
                valueCelsius: 45.0,
                source: .hidSensors
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(15),
                metricName: TemperatureMetricName.cpuHottest,
                domain: .cpu,
                deviceID: "cpu",
                displayName: "CPU",
                valueCelsius: 82.0,
                source: .hidSensors
            ),
            try TemperatureSample.makeValid(
                sessionID: sessionID,
                timestamp: base.addingTimeInterval(30),
                metricName: TemperatureMetricName.cpuHottest,
                domain: .cpu,
                deviceID: "cpu",
                displayName: "CPU",
                valueCelsius: 62.0,
                source: .hidSensors
            ),
        ]
        let latest = try XCTUnwrap(samples.last)
        let series = TemperatureSeries(
            metricName: TemperatureMetricName.cpuHottest,
            domain: .cpu,
            samples: samples,
            gaps: [],
            statistics: TemperatureSeriesStatistics.compute(samples: samples)
        )

        let snapshot = TemperatureDetailSnapshot(
            descriptor: TemperatureMetricCatalog.requiredMetric(for: .cpu),
            selectedMetricName: TemperatureMetricName.cpuHottest,
            series: series,
            currentSample: latest,
            currentCapability: capability(
                sessionID: sessionID,
                domain: .cpu,
                source: .hidSensors,
                supported: true,
                readable: true,
                reasonCode: "ok",
                timestamp: latest.timestamp
            ),
            lastValidSample: latest,
            fallbackText: "等待中",
            settings: .default,
            localizer: .chinese,
            selectedRange: .fifteenMinutes,
            referenceNow: latest.timestamp
        )

        XCTAssertEqual(try XCTUnwrap(snapshot.card(.current)).thermalLevel, .warm)
        XCTAssertEqual(try XCTUnwrap(snapshot.card(.maximum)).thermalLevel, .hot)
        XCTAssertEqual(try XCTUnwrap(snapshot.card(.minimum)).thermalLevel, .normal)
        XCTAssertEqual(try XCTUnwrap(snapshot.card(.average)).thermalLevel, .warm)
        XCTAssertNil(try XCTUnwrap(snapshot.card(.peakTime)).thermalLevel)
        XCTAssertNil(try XCTUnwrap(snapshot.card(.source)).thermalLevel)
        XCTAssertEqual(snapshot.chartThermalLevel, .warm)
    }
}

private func capability(
    sessionID: UUID,
    domain: TemperatureDomain,
    source: TemperatureSource,
    supported: Bool,
    readable: Bool,
    reasonCode: String,
    timestamp: Date
    ) -> TemperatureCapability {
    TemperatureCapability(
        id: UUID(),
        sessionID: sessionID,
        domain: domain,
        source: source,
        supported: supported,
        readable: readable,
        reasonCode: reasonCode,
        reasonMessage: reasonCode,
        rawKey: nil,
        detectedAt: timestamp,
        updatedAt: timestamp
    )
}

private func staleSample(
    sessionID: UUID,
    timestamp: Date,
    metricName: String
) -> TemperatureSample {
    try! TemperatureSample.makeInvalid(
        sessionID: sessionID,
        timestamp: timestamp,
        metricName: metricName,
        domain: .cpu,
        deviceID: "cpu",
        displayName: "CPU",
        quality: .stale,
        source: .hidSensors,
        errorCode: "stale"
    )
}
