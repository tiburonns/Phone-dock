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
}
