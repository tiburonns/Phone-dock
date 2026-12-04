import AppKit
import ApplicationServices
import CoreAudio
import Darwin
import Foundation

@MainActor
final class SystemController {
    enum ControllerError: LocalizedError {
        case applicationNotFound
        case invalidURL
        case shortcutFailed(String)
        case accessibilityRequired
        case brightnessUnavailable
        case audioUnavailable

        var errorDescription: String? {
            switch self {
            case .applicationNotFound: localized("The selected application is not installed.")
            case .invalidURL: localized("The website address is invalid.")
            case .shortcutFailed(let message): localizedFormat("Shortcut failed: %@", message)
            case .accessibilityRequired: localized("Enable Phone Dock in System Settings → Privacy & Security → Accessibility.")
            case .brightnessUnavailable: localized("Brightness control is unavailable for this display.")
            case .audioUnavailable: localized("The current audio output does not expose a master volume.")
            }
        }
    }

    private let telemetryCollector = HostTelemetryCollector()

    func execute(_ command: RemoteCommand) async throws {
        switch command {
        case .launchApp(let bundleIdentifier), .launchNewInstance(let bundleIdentifier):
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
                throw ControllerError.applicationNotFound
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            if case .launchNewInstance = command { configuration.createsNewApplicationInstance = true }
            try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        case .openURL(let value):
            guard let url = URL(string: value) else { throw ControllerError.invalidURL }
            NSWorkspace.shared.open(url)
        case .runShortcut(let name):
            try await runProcess("/usr/bin/shortcuts", arguments: ["run", name])
        case .insertText(let text):
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            try sendKey(9, flags: .maskCommand)
        case .setVolume(let value):
            try setVolume(value)
        case .setMuted(let muted):
            try setMuted(muted)
        case .setBrightness(let value):
            try setBrightness(value)
        case .setRecentAppPinned:
            break
        case .window(let action):
            try performWindowAction(action)
        case .clipboard(let action):
            try sendKey(action == .copy ? 8 : 9, flags: .maskCommand)
        }
    }

    func currentState() -> MacState {
        MacState(
            volume: (try? readVolume()) ?? 0,
            isMuted: (try? readMuted()) ?? false,
            brightness: try? readBrightness(),
            frontmostApplication: NSWorkspace.shared.frontmostApplication?.localizedName,
            telemetry: telemetryCollector.sample()
        )
    }

    func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    private func defaultOutputDevice() throws -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr,
              device != kAudioObjectUnknown else { throw ControllerError.audioUnavailable }
        return device
    }

    private func volumeAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private func muteAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private func readVolume() throws -> Double {
        let device = try defaultOutputDevice()
        var address = volumeAddress()
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else {
            throw ControllerError.audioUnavailable
        }
        return Double(value)
    }

    private func setVolume(_ value: Double) throws {
        let device = try defaultOutputDevice()
        var address = volumeAddress()
        var scalar = Float32(min(max(value, 0), 1))
        let size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectSetPropertyData(device, &address, 0, nil, size, &scalar) == noErr else {
            throw ControllerError.audioUnavailable
        }
    }

    private func readMuted() throws -> Bool {
        let device = try defaultOutputDevice()
        var address = muteAddress()
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return false }
        return value != 0
    }

    private func setMuted(_ muted: Bool) throws {
        let device = try defaultOutputDevice()
        var address = muteAddress()
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr else {
            throw ControllerError.audioUnavailable
        }
    }

    private typealias DisplayServicesGetBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias DisplayServicesSetBrightness = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private let fallbackBrightnessKey = "cocoalift.softwareBrightness"

    private func displayService<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    private func readBrightness() throws -> Double {
        if let function = displayService("DisplayServicesGetBrightness", as: DisplayServicesGetBrightness.self) {
            var value: Float = 0
            if function(CGMainDisplayID(), &value) == 0 { return Double(value) }
        }
        return UserDefaults.standard.object(forKey: fallbackBrightnessKey) as? Double ?? 1
    }

    private func setBrightness(_ value: Double) throws {
        let level = min(max(value, 0), 1)
        if let function = displayService("DisplayServicesSetBrightness", as: DisplayServicesSetBrightness.self),
           function(CGMainDisplayID(), Float(level)) == 0 {
            UserDefaults.standard.removeObject(forKey: fallbackBrightnessKey)
            return
        }
        let softwareLevel = Float(max(level, 0.08))
        let error = CGSetDisplayTransferByFormula(
            CGMainDisplayID(),
            0, softwareLevel, 1,
            0, softwareLevel, 1,
            0, softwareLevel, 1
        )
        guard error == .success else { throw ControllerError.brightnessUnavailable }
        UserDefaults.standard.set(level, forKey: fallbackBrightnessKey)
    }

    private func runProcess(_ executable: String, arguments: [String]) async throws {
        let process = Process()
        let errorPipe = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardError = errorPipe

        try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { finishedProcess in
                if finishedProcess.terminationStatus == 0 {
                    continuation.resume()
                    return
                }

                let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(
                    throwing: ControllerError.shortcutFailed(
                        String(decoding: data, as: UTF8.self)
                    )
                )
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func sendKey(_ keyCode: CGKeyCode, flags: CGEventFlags) throws {
        guard AXIsProcessTrusted() else { throw ControllerError.accessibilityRequired }
        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private func performWindowAction(_ action: WindowCommand) throws {
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.frontmostApplication else {
            throw ControllerError.accessibilityRequired
        }
        if action == .hide {
            app.hide()
            return
        }
        let application = AXUIElementCreateApplication(app.processIdentifier)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXFocusedWindowAttribute as CFString, &focused) == .success,
              let window = focused else { throw ControllerError.accessibilityRequired }
        if action == .minimize {
            AXUIElementSetAttributeValue(window as! AXUIElement, kAXMinimizedAttribute as CFString, true as CFBoolean)
        } else {
            AXUIElementSetAttributeValue(window as! AXUIElement, "AXFullScreen" as CFString, true as CFBoolean)
        }
    }
}

import Darwin
import Foundation

@MainActor
final class HostTelemetryCollector {
    private var previousCPUTicks: (idle: UInt64, total: UInt64)?
    private var previousNetworkCounters: (received: UInt64, transmitted: UInt64, uptime: TimeInterval)?

    func sample() -> SystemTelemetry {
        let cpu = cpuUsage()
        let memory = memoryUsage()
        let disk = diskUsage()
        let network = networkUsage()
        return SystemTelemetry(
            sampledAt: Int64(Date().timeIntervalSince1970),
            cpuUsagePercent: cpu,
            memoryUsedBytes: memory.used,
            memoryTotalBytes: memory.total,
            diskUsedBytes: disk.used,
            diskTotalBytes: disk.total,
            networkReceiveBytesPerSecond: network.receive,
            networkTransmitBytesPerSecond: network.transmit,
            gpuUsagePercent: nil
        )
    }

    /// Reads byte counters from active non-loopback interfaces. The first sample
    /// establishes a baseline; rates become available on the next sample.
    private func networkUsage() -> (receive: Double?, transmit: Double?) {
        var firstInterface: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&firstInterface) == 0, let firstInterface else {
            return (nil, nil)
        }
        defer { freeifaddrs(firstInterface) }

        var received: UInt64 = 0
        var transmitted: UInt64 = 0
        var foundInterface = false
        var current = firstInterface

        while true {
            let item = current.pointee
            if let address = item.ifa_addr,
               Int32(address.pointee.sa_family) == AF_LINK,
               let data = item.ifa_data,
               (item.ifa_flags & IFF_UP) != 0,
               (item.ifa_flags & IFF_LOOPBACK) == 0 {
                let counters = data.assumingMemoryBound(to: if_data.self).pointee
                received &+= UInt64(counters.ifi_ibytes)
                transmitted &+= UInt64(counters.ifi_obytes)
                foundInterface = true
            }
            guard let next = item.ifa_next else { break }
            current = next
        }

        guard foundInterface else { return (nil, nil) }
        let now = ProcessInfo.processInfo.systemUptime
        defer { previousNetworkCounters = (received, transmitted, now) }
        guard let previous = previousNetworkCounters,
              now > previous.uptime,
              received >= previous.received,
              transmitted >= previous.transmitted else {
            return (nil, nil)
        }

        let elapsed = now - previous.uptime
        return (
            SystemTelemetry.bytesPerSecond(current: received, previous: previous.received, elapsed: elapsed),
            SystemTelemetry.bytesPerSecond(current: transmitted, previous: previous.transmitted, elapsed: elapsed)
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
