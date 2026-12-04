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
                Text("\(Int(connection.macState.volume * 100))%")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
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
                if let brightness = connection.macState.brightness {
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
    @ViewBuilder let content: Content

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
