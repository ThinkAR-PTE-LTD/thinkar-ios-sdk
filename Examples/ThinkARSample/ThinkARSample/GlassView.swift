import SwiftUI
import ThinkARKit

/// The connected glass: what it is, its link and battery, and each feature.
struct GlassView: View {
    let glass: ConnectedGlass
    @Environment(ObservableGlass.self) private var observed
    @State private var call = CallStatus()

    var body: some View {
        List {
            Section("Glass") {
                LabeledContent("Name", value: glass.name)
                LabeledContent("Model", value: glass.model.rawValue)
                LabeledContent("Firmware", value: glass.firmwareVersion)
                LabeledContent("Battery", value: batteryText)
                LinkStateLabel(state: observed.state)
            }
            if glass.isSupported {
                features
            } else {
                Section("Features") {
                    Text("This release supports AI Ultra glasses.").foregroundStyle(.secondary)
                }
            }
            Section {
                if observed.state.link == .idle || observed.state.link == .needsAttention {
                    Button("Reconnect") {
                        Task { await call.run { _ = try await observed.client.reconnect() } }
                    }
                }
                Button("Disconnect", role: .destructive) {
                    Task { await call.run { try await observed.client.disconnect() } }
                }
            }
            .disabled(call.isRunning)
            CallErrorRow(status: call)
        }
    }

    private var features: some View {
        Section("Features") {
            NavigationLink { SettingsView() } label: { Label("Settings", systemImage: "slider.horizontal.3") }
            if has(.canvas) {
                NavigationLink { CanvasView() } label: { Label("Canvas", systemImage: "scribble.variable") }
            }
            if has(.displayImage) {
                NavigationLink { DisplayView() } label: { Label("Picture on glass", systemImage: "photo.on.rectangle") }
            }
            if has(.photo) {
                NavigationLink { PhotoView(hasCamera: has(.camera), hasAlbum: has(.album)) } label: { Label("Photo", systemImage: "camera") }
            }
            if has(.liveStream) {
                NavigationLink { LiveStreamView() } label: { Label("Live stream", systemImage: "video") }
            }
            if has(.photoTranslation) {
                NavigationLink { PhotoTranslationView() } label: { Label("Photo translation", systemImage: "character.book.closed") }
            }
        }
        .disabled(!observed.state.link.isUsable)
    }

    private func has(_ capability: GlassCapability) -> Bool {
        glass.capabilities.contains(capability)
    }

    private var batteryText: String {
        guard let battery = observed.state.battery else { return "—" }
        return battery.isCharging ? "\(battery.percent)% (charging)" : "\(battery.percent)%"
    }
}
