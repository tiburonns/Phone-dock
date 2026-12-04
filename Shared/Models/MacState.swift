import Foundation

/// Optional host metrics. Missing values mean the host could not obtain a reliable sample.
struct SystemTelemetry: Codable, Equatable, Sendable {
    /// Unix epoch seconds, shared by Swift and .NET JSON encoders.
    var sampledAt: Int64
    var cpuUsagePercent: Double?
    var memoryUsedBytes: UInt64?
    var memoryTotalBytes: UInt64?
    var diskUsedBytes: UInt64?
    var diskTotalBytes: UInt64?
    var networkReceiveBytesPerSecond: Double?
    var networkTransmitBytesPerSecond: Double?
    var gpuUsagePercent: Double?

    /// Returns nil for counter resets, invalid elapsed time, or unavailable samples.
    static func bytesPerSecond(current: UInt64, previous: UInt64, elapsed: TimeInterval) -> Double? {
        guard elapsed.isFinite, elapsed > 0, current >= previous else { return nil }
        let rate = Double(current - previous) / elapsed
        return rate.isFinite ? rate : nil
    }
}

struct MacState: Codable, Equatable, Sendable {
    var volume: Double
    var isMuted: Bool
    var brightness: Double?
    var frontmostApplication: String?
    var telemetry: SystemTelemetry? = nil

    static let placeholder = MacState(volume: 0.5, isMuted: false, brightness: 0.7, frontmostApplication: nil)
}

struct RecentApplication: Identifiable, Codable, Hashable, Sendable {
    var id: String { bundleIdentifier }
    let name: String
    let bundleIdentifier: String
    let lastOpenedAt: Date
    let isPinned: Bool
    var iconPNGData: Data?

    init(name: String, bundleIdentifier: String, lastOpenedAt: Date, isPinned: Bool = false, iconPNGData: Data? = nil) {
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.lastOpenedAt = lastOpenedAt
        self.isPinned = isPinned
        self.iconPNGData = iconPNGData
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case bundleIdentifier
        case lastOpenedAt
        case isPinned
        case iconPNGData
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        bundleIdentifier = try container.decode(String.self, forKey: .bundleIdentifier)
        lastOpenedAt = try container.decode(Date.self, forKey: .lastOpenedAt)
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        iconPNGData = try container.decodeIfPresent(Data.self, forKey: .iconPNGData)
    }
}
