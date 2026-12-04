import Foundation
import Combine

enum DashboardWidget: String, CaseIterable, Identifiable, Codable {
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

    @Published private(set) var visibleWidgets: [DashboardWidget]

    init(defaults: UserDefaults = .standard) {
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
        UserDefaults.standard.set(visibleWidgets.map(\.rawValue), forKey: storageKey)
        let completeOrder = visibleWidgets + DashboardWidget.allCases.filter { !visibleWidgets.contains($0) }
        UserDefaults.standard.set(completeOrder.map(\.rawValue), forKey: orderKey)
    }
}
