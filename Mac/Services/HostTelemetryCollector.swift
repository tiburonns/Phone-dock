import Darwin
import Foundation

@MainActor
final class HostTelemetryCollector {
    private var previousCPUTicks: (idle: UInt64, total: UInt64)?

    func sample() -> SystemTelemetry {
        let cpu = cpuUsage()
        let memory = memoryUsage()
        let disk = diskUsage()
        return SystemTelemetry(
            sampledAt: Int64(Date().timeIntervalSince1970),
            cpuUsagePercent: cpu,
            memoryUsedBytes: memory.used,
            memoryTotalBytes: memory.total,
            diskUsedBytes: disk.used,
            diskTotalBytes: disk.total,
            networkReceiveBytesPerSecond: nil,
            networkTransmitBytesPerSecond: nil,
            gpuUsagePercent: nil
        )
    }

    private func cpuUsage() -> Double? {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        let user = UInt64(info.cpu_ticks.0)
        let system = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2)
        let nice = UInt64(info.cpu_ticks.3)
        let total = user &+ system &+ idle &+ nice
        defer { previousCPUTicks = (idle, total) }
        guard let previous = previousCPUTicks else { return nil }
        let totalDelta = total &- previous.total
        let idleDelta = idle &- previous.idle
        guard totalDelta > 0, idleDelta <= totalDelta else { return nil }
        return min(100, max(0, Double(totalDelta - idleDelta) / Double(totalDelta) * 100))
    }

    private func memoryUsage() -> (used: UInt64?, total: UInt64?) {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (nil, total) }
        var pageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &pageSize) == KERN_SUCCESS else {
            return (nil, total)
        }
        let availablePages = UInt64(stats.free_count &+ stats.inactive_count)
        let available = availablePages &* UInt64(pageSize)
        return (total > available ? total - available : 0, total)
    }

    private func diskUsage() -> (used: UInt64?, total: UInt64?) {
        guard let values = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()),
              let total = (values[.systemSize] as? NSNumber)?.uint64Value,
              let free = (values[.systemFreeSize] as? NSNumber)?.uint64Value,
              total >= free else { return (nil, nil) }
        return (total - free, total)
    }
}
