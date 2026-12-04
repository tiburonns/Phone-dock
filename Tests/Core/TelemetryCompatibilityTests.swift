import XCTest

final class TelemetryCompatibilityTests: XCTestCase {
    func testLegacyStateDecodesWithoutTelemetry() throws {
        let payload = #"{"volume":0.42,"isMuted":false,"brightness":null,"frontmostApplication":"Finder"}"#.data(using: .utf8)!
        let state = try JSONDecoder().decode(MacState.self, from: payload)

        XCTAssertEqual(state.volume, 0.42)
        XCTAssertEqual(state.frontmostApplication, "Finder")
        XCTAssertNil(state.telemetry)
    }

    func testTelemetryRoundTripsWithUnixTimestampAndUnavailableSensors() throws {
        let telemetry = SystemTelemetry(
            sampledAt: 1_800_000_000,
            cpuUsagePercent: 23.5,
            memoryUsedBytes: 8_000_000_000,
            memoryTotalBytes: 16_000_000_000,
            diskUsedBytes: 100_000_000_000,
            diskTotalBytes: 500_000_000_000,
            networkReceiveBytesPerSecond: nil,
            networkTransmitBytesPerSecond: nil,
            gpuUsagePercent: nil
        )
        let data = try JSONEncoder().encode(telemetry)
        let decoded = try JSONDecoder().decode(SystemTelemetry.self, from: data)

        XCTAssertEqual(decoded, telemetry)
        XCTAssertNil(decoded.gpuUsagePercent)
        XCTAssertNil(decoded.networkReceiveBytesPerSecond)
    }

    func testNewStateDecodesMissingOptionalMetrics() throws {
        let payload = #"{"volume":0.2,"isMuted":true,"telemetry":{"sampledAt":1800000000,"cpuUsagePercent":null,"memoryUsedBytes":null,"memoryTotalBytes":null,"diskUsedBytes":null,"diskTotalBytes":null,"networkReceiveBytesPerSecond":null,"networkTransmitBytesPerSecond":null,"gpuUsagePercent":null}}"#.data(using: .utf8)!
        let state = try JSONDecoder().decode(MacState.self, from: payload)

        XCTAssertEqual(state.telemetry?.sampledAt, 1_800_000_000)
        XCTAssertNil(state.telemetry?.cpuUsagePercent)
    }
}
