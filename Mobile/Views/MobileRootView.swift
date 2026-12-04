import SwiftUI
import UIKit
import Combine
import AppIntents

enum MobileTab: Hashable {
    case bar
    case dashboard
    case controls
    case devices
    case settings
}

struct MobileRootView: View {
    @Environment(\.locale) private var appLocale
    @Environment(\.dockStyle) private var style
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var connection: MobileConnectionStore
    @State private var selectedTab: MobileTab = .bar

    var body: some View {
        let _ = appLocale
        GeometryReader { proxy in
            if proxy.size.width > proxy.size.height && UIDevice.current.userInterfaceIdiom == .phone && selectedTab != .dashboard {
                LandscapeQuickDockView()
            } else {
                portraitTabs
            }
        }
        .tint(style.accent)
        .overlay(alignment: .top) {
            if let error = connection.lastError {
                HStack(spacing: 8) {
                    Text(error).lineLimit(2)
                    Button { connection.clearError() } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss error")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.red, in: Capsule())
                .padding(.horizontal)
                .padding(.top, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task(id: connection.isConnected) {
            guard connection.isConnected else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                connection.refreshState()
            }
        }
        .onAppear { openDashboardIfRequested() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { openDashboardIfRequested() }
        }
    }

    private func openDashboardIfRequested() {
        guard UserDefaults.standard.bool(forKey: "phoneDock.openDashboardOnLaunch") else { return }
        selectedTab = .dashboard
        UserDefaults.standard.set(false, forKey: "phoneDock.openDashboardOnLaunch")
    }

    private var portraitTabs: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { DeckView() }
                .tabItem { Label("Dock", systemImage: "square.grid.2x2.fill") }
                .tag(MobileTab.bar)
            NavigationStack { MobileDashboardView() }
                .tabItem { Label(localized("Dashboard"), systemImage: "rectangle.grid.2x2.fill") }
                .tag(MobileTab.dashboard)
            NavigationStack { ControlCenterView() }
                .tabItem { Label("Controls", systemImage: "slider.horizontal.3") }
                .tag(MobileTab.controls)
            NavigationStack { MobileDevicesView() }
                .tabItem { Label("Devices", systemImage: "laptopcomputer.and.iphone") }
                .tag(MobileTab.devices)
            NavigationStack { MobileSettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(MobileTab.settings)
        }
        .tint(style.accent)
        .toolbarBackground(style.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}


import Foundation
import Combine

enum DashboardWidget: String, CaseIterable, Identifiable, Codable, Hashable {
    case connection
    case activeApplication
    case audio
    case display
    case recentApplications
    case quickActions

    var id: String { rawValue }

    var title: String {
        switch self {
        case .connection: localized("Connection")
        case .activeApplication: localized("Active App")
        case .audio: localized("Audio")
        case .display: localized("Display")
        case .recentApplications: localized("Recent Apps")
        case .quickActions: localized("Quick Actions")
        }
    }

    var symbol: String {
        switch self {
        case .connection: "point.3.connected.trianglepath.dotted"
        case .activeApplication: "macwindow"
        case .audio: "speaker.wave.2.fill"
        case .display: "sun.max.fill"
        case .recentApplications: "clock.arrow.circlepath"
        case .quickActions: "bolt.fill"
        }
    }
}

@MainActor
final class DashboardLayoutStore: ObservableObject {
    private let storageKey = "phoneDock.dashboard.visibleWidgets.v1"
    private let orderKey = "phoneDock.dashboard.widgetOrder.v1"
    private let defaults: UserDefaults

    @Published private(set) var visibleWidgets: [DashboardWidget]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedOrder = (defaults.stringArray(forKey: orderKey) ?? [])
            .compactMap(DashboardWidget.init(rawValue:))
        let ordered = savedOrder + DashboardWidget.allCases.filter { !savedOrder.contains($0) }
        let savedVisible = Set(defaults.stringArray(forKey: storageKey) ?? DashboardWidget.allCases.map(\.rawValue))
        visibleWidgets = ordered.filter { savedVisible.contains($0.rawValue) }
        if visibleWidgets.isEmpty {
            visibleWidgets = [.connection, .activeApplication, .audio, .display, .quickActions]
        }
    }

    func setEnabled(_ enabled: Bool, for widget: DashboardWidget) {
        if enabled {
            guard !visibleWidgets.contains(widget) else { return }
            visibleWidgets.append(widget)
        } else {
            let remaining = visibleWidgets.filter { $0 != widget }
            guard !remaining.isEmpty else { return }
            visibleWidgets = remaining
        }
        persist()
    }

    func move(_ widget: DashboardWidget, offset: Int) {
        guard let index = visibleWidgets.firstIndex(of: widget) else { return }
        let destination = index + offset
        guard visibleWidgets.indices.contains(destination) else { return }
        visibleWidgets.swapAt(index, destination)
        persist()
    }

    private func persist() {
        defaults.set(visibleWidgets.map(\.rawValue), forKey: storageKey)
        let completeOrder = visibleWidgets + DashboardWidget.allCases.filter { !visibleWidgets.contains($0) }
        defaults.set(completeOrder.map(\.rawValue), forKey: orderKey)
    }
}


import SwiftUI
import UIKit

struct MobileDashboardView: View {
    @Environment(\.dockStyle) private var style
    @EnvironmentObject private var connection: MobileConnectionStore
    @StateObject private var layout = DashboardLayoutStore()
    @State private var showingLayout = false

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: 155), spacing: 12, alignment: .top)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DockHeader(
                    eyebrow: "02 / PHONE DOCK",
                    title: localized("Your computer, at a glance."),
                    subtitle: localized("A live overview of the controls Phone Dock currently exposes.")
                )

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(layout.visibleWidgets) { widget in
                        widgetContent(widget)
                    }
                }

                HostTelemetrySection(telemetry: connection.macState.telemetry, isConnected: connection.isConnected)

                if !connection.isConnected {
                    Label(
                        localized("Connect to a computer to populate live information."),
                        systemImage: "info.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                }
            }
            .padding(18)
        }
        .dockBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingLayout = true } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel(localized("Customize dashboard"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { connection.refresh() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(!connection.isConnected)
                .accessibilityLabel(localized("Refresh"))
            }
        }
        .sheet(isPresented: $showingLayout) {
            DashboardLayoutSheet(store: layout)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func widgetContent(_ widget: DashboardWidget) -> some View {
        switch widget {
        case .connection:
            DashboardCard(title: widget.title, symbol: widget.symbol) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(connection.isConnected ? Color.green : Color.secondary)
                        .frame(width: 9, height: 9)
                    Text(connection.isConnected ? localized("Connected") : localized("Offline"))
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                }
                Text(connection.status.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        case .activeApplication:
            DashboardCard(title: widget.title, symbol: widget.symbol) {
                Text(connection.macState.frontmostApplication ?? localized("No active app reported"))
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                Text(connection.isConnected ? localized("Reported by the computer") : localized("Waiting for connection"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .audio:
            DashboardCard(title: widget.title, symbol: widget.symbol) {
                if connection.isConnected {
                    Text("\(Int(connection.macState.volume * 100))%")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Text(localized("Connect to view volume"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Button {
                    connection.perform(.setMuted(!connection.macState.isMuted))
                } label: {
                    Label(
                        connection.macState.isMuted ? localized("Unmute") : localized("Mute"),
                        systemImage: connection.macState.isMuted ? "speaker.wave.2.fill" : "speaker.slash.fill"
                    )
                    .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .disabled(!connection.isConnected)
            }
        case .display:
            DashboardCard(title: widget.title, symbol: widget.symbol) {
                if connection.isConnected, let brightness = connection.macState.brightness {
                    Text("\(Int(brightness * 100))%")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    HStack(spacing: 8) {
                        Button {
                            connection.perform(.setBrightness(max(0, brightness - 0.05)))
                        } label: {
                            Image(systemName: "minus")
                        }
                        .buttonStyle(.bordered)
                        Button {
                            connection.perform(.setBrightness(min(1, brightness + 0.05)))
                        } label: {
                            Image(systemName: "plus")
                        }
                        .buttonStyle(.bordered)
                    }
                    .disabled(!connection.isConnected)
                } else if !connection.isConnected {
                    Text(localized("Connect to view brightness"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text(localized("Brightness unavailable"))
                        .font(.subheadline.weight(.medium))
                    Text(localized("This computer did not report a brightness value."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        case .recentApplications:
            DashboardCard(title: widget.title, symbol: widget.symbol) {
                if connection.recentApplications.isEmpty {
                    Text(localized("No recent apps reported"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(connection.recentApplications.prefix(3)) { app in
                        Button {
                            connection.perform(.launchApp(bundleIdentifier: app.bundleIdentifier))
                        } label: {
                            HStack(spacing: 8) {
                                if let data = app.iconPNGData, let image = UIImage(data: data) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 22, height: 22)
                                } else {
                                    Image(systemName: "app")
                                        .frame(width: 22, height: 22)
                                }
                                Text(app.name).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .font(.caption.weight(.medium))
                        }
                        .buttonStyle(.plain)
                        .disabled(!connection.isConnected)
                    }
                }
            }
        case .quickActions:
            DashboardCard(title: widget.title, symbol: widget.symbol) {
                HStack(spacing: 8) {
                    quickAction("Copy", symbol: "doc.on.doc", command: .clipboard(.copy))
                    quickAction("Paste", symbol: "doc.on.clipboard", command: .clipboard(.paste))
                }
                HStack(spacing: 8) {
                    quickAction("Minimize", symbol: "minus.rectangle", command: .window(.minimize))
                    quickAction("Full Screen", symbol: "arrow.up.left.and.arrow.down.right", command: .window(.maximize))
                }
            }
        }
    }

    private func quickAction(_ title: String, symbol: String, command: RemoteCommand) -> some View {
        Button { connection.perform(command) } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                Text(localized(title))
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(style.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!connection.isConnected)
    }
}

private struct DashboardCard<Content: View>: View {
    @Environment(\.dockStyle) private var style
    let title: String
    let symbol: String
    let content: Content

    init(title: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(style.accent)
                .lineLimit(1)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 145, alignment: .topLeading)
        .dockPanel()
    }
}

private struct DashboardLayoutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: DashboardLayoutStore

    var body: some View {
        NavigationStack {
            List {
                ForEach(DashboardWidget.allCases) { widget in
                    Toggle(isOn: Binding(
                        get: { store.visibleWidgets.contains(widget) },
                        set: { store.setEnabled($0, for: widget) }
                    )) {
                        Label(widget.title, systemImage: widget.symbol)
                    }
                }
                Section {
                    ForEach(store.visibleWidgets) { widget in
                        HStack {
                            Text(widget.title)
                            Spacer()
                            Button {
                                store.move(widget, offset: -1)
                            } label: {
                                Image(systemName: "arrow.up")
                            }
                            .disabled(store.visibleWidgets.first == widget)
                            Button {
                                store.move(widget, offset: 1)
                            } label: {
                                Image(systemName: "arrow.down")
                            }
                            .disabled(store.visibleWidgets.last == widget)
                        }
                    }
                } header: {
                    Text(localized("Widget order"))
                }
            }
            .navigationTitle(localized("Dashboard layout"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(localized("Done")) { dismiss() }
                }
            }
        }
    }
}


struct OpenPhoneDockDashboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Phone Dock Dashboard"
    static var description = IntentDescription("Opens the native computer dashboard in Phone Dock.")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: "phoneDock.openDashboardOnLaunch")
        return .result()
    }
}

struct PhoneDockAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenPhoneDockDashboardIntent(),
            phrases: [
                "Open \(.applicationName) dashboard",
                "Show my computer dashboard in \(.applicationName)"
            ],
            shortTitle: "Open Dashboard",
            systemImageName: "rectangle.grid.2x2.fill"
        )
    }
}

import SwiftUI

struct HostTelemetrySection: View {
    let telemetry: SystemTelemetry?
    let isConnected: Bool

    @State private var history: [TelemetrySample] = []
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
                    metricCard("CPU", symbol: "cpu", value: percentage(telemetry.cpuUsagePercent), trend: history.compactMap(\.cpu))
                    metricCard("Memory", symbol: "memorychip", value: memoryText(used: telemetry.memoryUsedBytes, total: telemetry.memoryTotalBytes), trend: history.compactMap(\.memoryPercent))
                    metricCard("Storage", symbol: "internaldrive", value: memoryText(used: telemetry.diskUsedBytes, total: telemetry.diskTotalBytes), trend: history.compactMap(\.storagePercent))
                    metricCard("Network", symbol: "network", value: networkText(receive: telemetry.networkReceiveBytesPerSecond, transmit: telemetry.networkTransmitBytesPerSecond), trend: history.compactMap(\.networkBytesPerSecond))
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
        .onAppear(perform: recordSample)
        .onChange(of: telemetry?.sampledAt) { _, _ in recordSample() }
    }

    private func recordSample() {
        guard let telemetry,
              history.last?.sampledAt != telemetry.sampledAt else { return }
        let memory = fraction(used: telemetry.memoryUsedBytes, total: telemetry.memoryTotalBytes)
        let storage = fraction(used: telemetry.diskUsedBytes, total: telemetry.diskTotalBytes)
        let network: Double? = {
            guard let receive = telemetry.networkReceiveBytesPerSecond,
                  let transmit = telemetry.networkTransmitBytesPerSecond,
                  receive.isFinite, transmit.isFinite else { return nil }
            return max(0, receive) + max(0, transmit)
        }()
        history.append(TelemetrySample(
            sampledAt: telemetry.sampledAt,
            cpu: telemetry.cpuUsagePercent.flatMap { $0.isFinite ? min(100, max(0, $0)) : nil },
            memoryPercent: memory,
            storagePercent: storage,
            networkBytesPerSecond: network
        ))
        if history.count > 60 {
            history.removeFirst(history.count - 60)
        }
    }

    private func fraction(used: UInt64?, total: UInt64?) -> Double? {
        guard let used, let total, total > 0 else { return nil }
        return min(100, Double(used) / Double(total) * 100)
    }

    private func metricCard(_ title: String, symbol: String, value: String, trend: [Double] = []) -> some View {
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
            if trend.count > 1 {
                TelemetrySparkline(values: trend)
                    .frame(height: 20)
                    .accessibilityHidden(true)
            }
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

private struct TelemetrySample {
    let sampledAt: Int64
    let cpu: Double?
    let memoryPercent: Double?
    let storagePercent: Double?
    let networkBytesPerSecond: Double?
}

private struct TelemetrySparkline: View {
    let values: [Double]

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                guard values.count > 1,
                      let minimum = values.min(),
                      let maximum = values.max() else { return }
                let range = maximum - minimum
                for (index, value) in values.enumerated() {
                    let x = geometry.size.width * CGFloat(index) / CGFloat(values.count - 1)
                    let normalized = range > 0 ? (value - minimum) / range : 0.5
                    let y = geometry.size.height * (1 - CGFloat(normalized))
                    let point = CGPoint(x: x, y: y)
                    if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            .stroke(.tint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
    }
}
