import SwiftUI
import ThinkARKit

/// The connected glass: what it is, its link and battery, and each feature.
struct GlassView: View {
    let glass: ConnectedGlass
    @Environment(ObservableGlass.self) private var observed
    @State private var call = CallStatus()

    /// Firmware update is hidden in the sample for now, on every glass.
    private static let showsFirmwareUpdate = false

    var body: some View {
        List {
            Section("Glass") {
                LabeledContent("Name", value: glass.name)
                LabeledContent("Model", value: glass.model.rawValue)
                LabeledContent("Firmware", value: glass.firmwareVersion)
                LabeledContent("Battery", value: batteryText)
                LinkStateLabel(state: observed.state)
            }
            Section("Features") {
                NavigationLink { SettingsView() } label: { Label("Settings", systemImage: "slider.horizontal.3") }
                if has(.teleprompter) {
                    NavigationLink { TeleprompterView(productLine: glass.productLine) } label: {
                        Label("Teleprompter", systemImage: "text.alignleft")
                    }
                }
                if has(.microphone) {
                    NavigationLink { MicrophoneView() } label: { Label("Microphone", systemImage: "mic") }
                }
                if has(.aiScreen) {
                    NavigationLink { AIScreenView() } label: { Label("AI screen", systemImage: "sparkles") }
                }
                if has(.glassControls) || has(.glassGestures) {
                    NavigationLink { GlassControlsView(takesControls: has(.glassControls), hearsGestures: has(.glassGestures)) } label: {
                        Label("Glass controls", systemImage: "hand.tap")
                    }
                }
                if has(.canvas) {
                    NavigationLink { CanvasView() } label: { Label("Canvas", systemImage: "scribble.variable") }
                }
                if has(.displayImage) {
                    NavigationLink { DisplayView(productLine: glass.productLine) } label: { Label("Picture on glass", systemImage: "photo.on.rectangle") }
                }
                if has(.photo) {
                    NavigationLink { PhotoView(hasCamera: has(.camera)) } label: { Label("Photo", systemImage: "camera") }
                }
                if has(.liveStream) {
                    NavigationLink { LiveStreamView() } label: { Label("Live stream", systemImage: "video") }
                }
                if has(.album) {
                    NavigationLink { AlbumView() } label: { Label("Album", systemImage: "photo.stack") }
                }
                if has(.screenCapture) {
                    NavigationLink { ScreenCaptureView() } label: {
                        Label("Screen capture", systemImage: "rectangle.dashed.badge.record")
                    }
                }
                if Self.showsFirmwareUpdate && has(.firmwareUpdate) {
                    NavigationLink { FirmwareView() } label: {
                        Label("Firmware update", systemImage: "arrow.down.circle")
                    }
                }
            }
            .disabled(!observed.state.link.isUsable)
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

    private func has(_ capability: GlassCapability) -> Bool {
        glass.capabilities.contains(capability)
    }

    private var batteryText: String {
        guard let battery = observed.state.battery else { return "—" }
        return battery.isCharging ? "\(battery.percent)% (charging)" : "\(battery.percent)%"
    }
}
