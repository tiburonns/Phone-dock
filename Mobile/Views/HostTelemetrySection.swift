import SwiftUI

struct HostTelemetrySection: View {
    let telemetry: SystemTelemetry?
    let isConnected: Bool

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(localized("System telemetry"), systemImage: "waveform.path.ecg")
                    .font(.headline)
                Spacer()
                if let telemetry {
                    let stale = Date().timeIntervalSince1970 - Double(telemetry.sampledAt) > 15
                    Text(stale ? localized("Stale") : localized("Live"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(stale ? .orange : .green)
                }
            }

            if !isConnected {
                Text(localized("Connect to a computer to view system metrics."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if let telemetry {
                LazyVGrid(columns: columns, spacing: 10) {
                    metricCard("CPU", symbol: "cpu", value: percentage(telemetry.cpuUsagePercent))
                    metricCard("Memory", symbol: "memorychip", value: memoryText(used: telemetry.memoryUsedBytes, total: telemetry.memoryTotalBytes))
                    metricCard("Storage", symbol: "internaldrive", value: memoryText(used: telemetry.diskUsedBytes, total: telemetry.diskTotalBytes))
                    metricCard("Network", symbol: "network", value: networkText(receive: telemetry.networkReceiveBytesPerSecond, transmit: telemetry.networkTransmitBytesPerSecond))
                    metricCard("GPU", symbol: "cpu", value: percentage(telemetry.gpuUsagePercent))
                }
                let sampledAt = Date(timeIntervalSince1970: Double(telemetry.sampledAt))
                Text(localizedFormat("Last sample: %@", sampledAt.formatted(date: .omitted, time: .standard)))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text(localized("Waiting for the host to report telemetry."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .dockPanel()
    }

    private func metricCard(_ title: String, symbol: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(localized(title), systemImage: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
        .padding(10)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func percentage(_ value: Double?) -> String {
        guard let value, value.isFinite else { return localized("Unavailable") }
        return String(format: "%.1f%%", min(100, max(0, value)))
    }

    private func memoryText(used: UInt64?, total: UInt64?) -> String {
        guard let used, let total, total > 0 else { return localized("Unavailable") }
        return "\(ByteCountFormatter.string(fromByteCount: Int64(clamping: used), countStyle: .memory)) / \(ByteCountFormatter.string(fromByteCount: Int64(clamping: total), countStyle: .memory))"
    }

    private func networkText(receive: Double?, transmit: Double?) -> String {
        guard let receive, let transmit, receive.isFinite, transmit.isFinite else {
            return localized("Unavailable")
        }
        return "↓ \(ByteCountFormatter.string(fromByteCount: Int64(max(0, receive)), countStyle: .memory))/s  ↑ \(ByteCountFormatter.string(fromByteCount: Int64(max(0, transmit)), countStyle: .memory))/s"
    }
}
