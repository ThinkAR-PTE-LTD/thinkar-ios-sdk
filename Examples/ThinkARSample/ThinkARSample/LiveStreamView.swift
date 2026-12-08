import SwiftUI
import ThinkARKit

/// Live video from the glass camera over Wi-Fi (``GlassCapability/liveStream``).
/// The network is kept in memory only, as a partner's app would decide per user.
struct LiveStreamView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var networkName = ""
    @State private var password = ""
    @State private var line = ""
    @State private var glassMayStart = false
    @State private var status = GlassLiveStreamStatus.idle
    @State private var call = CallStatus()
    /// The network check: its own status, so its answer shows apart from the stream's calls.
    @State private var check = CallStatus()
    @State private var canJoin: String?

    private var network: GlassWifiNetwork { GlassWifiNetwork(name: networkName, password: password) }
    private var live: GlassLiveStream { glass.client.liveStream }

    var body: some View {
        Form {
            Section {
                TextField("Network name", text: $networkName)
                    .textContentType(.none)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                SecureField("Password", text: $password)
                Button("Check the glass can join") {
                    canJoin = nil
                    let checked = network
                    Task {
                        await check.run {
                            try await live.checkNetwork(checked)
                            canJoin = checked.name
                        }
                    }
                }
                .disabled(networkName.isEmpty || status.isActive || check.isRunning)
                if check.isRunning {
                    Text("Checking… this takes up to 30 seconds.").foregroundStyle(.secondary)
                }
                if let canJoin {
                    Text("The glass can join \(canJoin).").foregroundStyle(Theme.good)
                }
                CallErrorRow(status: check)
            } header: {
                Text("Wi-Fi")
            } footer: {
                Text("The glass needs a 2.4 GHz network, and this phone must be on the same one.")
            }

            Section {
                GlassPicture()
                    .aspectRatio(Theme.Size.videoAspect, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                    .listRowInsets(EdgeInsets())
                if status.isActive {
                    Button("Stop", role: .destructive) {
                        Task { await call.run { try await live.stop() } }
                    }
                } else {
                    Button("Start") {
                        Task { await call.run { try await live.start(on: network) } }
                    }
                    .disabled(networkName.isEmpty)
                }
            }

            Section("Status") {
                LabeledContent("Phase", value: Self.label(for: status.phase))
                if status.phase == .streaming {
                    LabeledContent("Frames a second", value: "\(status.framesPerSecond)")
                    LabeledContent("Size", value: "\(status.width) × \(status.height)")
                    LabeledContent("Streamed", value: status.streamed.formatted(.time(pattern: .minuteSecond)))
                }
                if let message = status.errorMessage {
                    Text(message).foregroundStyle(Theme.error)
                }
                if let last = status.lastStream, !status.isActive {
                    LabeledContent(
                        "Last stream",
                        value: "\(last.streamed.formatted(.time(pattern: .minuteSecond))), ended by \(last.endedBy.rawValue)"
                    )
                }
            }

            Section {
                TextField("A line for the glass", text: $line)
                Button("Show on the glass") {
                    Task { await call.run { try await live.show(text: line) } }
                }
                .disabled(line.isEmpty || status.phase != .streaming)
            } footer: {
                Text("The glass shows text only while it streams.")
            }

            Section {
                Toggle("Wearer can start from the glass", isOn: Binding(
                    get: { glassMayStart },
                    set: { allow in setGlassStart(allow) }
                ))
                .disabled(networkName.isEmpty && !glassMayStart)
            } footer: {
                Text("Then the wearer opens Livestream on the glass, and it joins this network. Livestream must be on the glass menu (below). A stream keeps running when you leave this screen.")
            }

            CallErrorRow(status: call)
            GlassMenuSection()
        }
        .disabled(call.isRunning)
        .navigationTitle("Live stream")
        // A changed network is not the one the glass was given: take it back.
        .onChange(of: [networkName, password]) {
            canJoin = nil
            if glassMayStart { setGlassStart(false) }
        }
        .task {
            for await next in live.statuses { status = next }
        }
    }

    /// Shows the switch moved at once, and back if the call fails.
    private func setGlassStart(_ allow: Bool) {
        glassMayStart = allow
        Task {
            await call.run {
                do {
                    try await live.setNetworkForGlassStart(allow ? network : nil)
                } catch {
                    glassMayStart = !allow
                    throw error
                }
            }
        }
    }

    private static func label(for phase: GlassLiveStreamStatus.Phase) -> String {
        switch phase {
        case .idle: "Not streaming"
        case .joiningNetwork: "Glass joining Wi-Fi…"
        case .connecting: "Connecting…"
        case .startingCamera: "Starting the camera…"
        case .streaming: "Streaming"
        case .recovering: "Reconnecting…"
        case .stopping: "Stopping…"
        case .failed: "Failed"
        @unknown default: "Working…"
        }
    }
}

/// The glass hides its Livestream app and its camera from its menu until the phone puts them
/// there. Each has its own switch: `liveStream.showOnGlassMenu` changes the menu at once, and
/// `camera.showOnGlassMenu` restarts the glass.
private struct GlassMenuSection: View {
    @Environment(ObservableGlass.self) private var glass

    var body: some View {
        let client = glass.client
        Section {
            MenuSwitch(
                title: "Livestream",
                load: { try await client.liveStream.isOnGlassMenu() },
                save: { try await client.liveStream.showOnGlassMenu($0) }
            )
            MenuSwitch(
                title: "Camera",
                restarts: true,
                load: { try await client.camera.isOnGlassMenu() },
                save: { try await client.camera.showOnGlassMenu($0) }
            )
        } header: {
            Text("On the glass menu")
        } footer: {
            Text("The glass keeps these. Changing the camera restarts the glass; it reconnects by itself.")
        }
    }
}

/// One menu switch: read when the glass links, and shown as the glass last said, or as
/// written once it took the change.
private struct MenuSwitch: View {
    @Environment(ObservableGlass.self) private var glass
    let title: String
    var restarts = false
    let load: () async throws -> Bool
    let save: (Bool) async throws -> Void
    /// What the glass holds; nil until it has answered.
    @State private var shown: Bool?
    @State private var askToChange: Bool?
    @State private var call = CallStatus()

    var body: some View {
        Group {
            if let shown {
                Toggle(title, isOn: Binding(get: { shown }, set: { to in
                    if restarts { askToChange = to } else { change(to) }
                }))
                .disabled(call.isRunning)
            } else if call.isRunning {
                LabeledContent(title, value: "Reading…")
            } else {
                Button("Try again: \(title)") { Task { await read() } }
            }
            CallErrorRow(status: call)
        }
        .confirmationDialog(
            askToChange == true ? "Put the \(title.lowercased()) on the glass menu?" : "Take the \(title.lowercased()) off the glass menu?",
            isPresented: Binding(get: { askToChange != nil }, set: { if !$0 { askToChange = nil } }),
            titleVisibility: .visible
        ) {
            Button("Restart the glass") {
                if let to = askToChange { change(to) }
                askToChange = nil
            }
        } message: {
            Text("The glass restarts to change its menu.")
        }
        // Read again each time the glass links, as after a restart.
        .task(id: glass.state.link) {
            if glass.state.link == .linked { await read() }
        }
    }

    private func read() async {
        await call.run { shown = try await load() }
    }

    /// The glass took the change once the call returns, so it shows at once; a restart reads
    /// it again when the glass links. A failed change shows "Try again", since the glass may
    /// have restarted before it answered.
    private func change(_ to: Bool) {
        Task {
            await call.run {
                do {
                    try await save(to)
                    shown = to
                } catch {
                    shown = nil
                    throw error
                }
            }
        }
    }
}

/// ThinkARKit's live picture, for SwiftUI.
private struct GlassPicture: UIViewRepresentable {
    func makeUIView(context: Context) -> GlassLiveStreamView { GlassLiveStreamView(frame: .zero) }
    func updateUIView(_ view: GlassLiveStreamView, context: Context) {}
}
