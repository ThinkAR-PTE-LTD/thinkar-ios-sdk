import AVFAudio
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
    /// Start, stop and the glass-start switch.
    @State private var call = CallStatus()
    /// Show on the glass: its own status, so a stream or switch call never blocks it.
    @State private var showing = CallStatus()
    /// The network check: its own status, so its answer shows apart from the stream's calls.
    @State private var check = CallStatus()
    @State private var canJoin: String?

    private var network: GlassWifiNetwork { GlassWifiNetwork(name: networkName, password: password) }
    private var live: GlassLiveStream { glass.client.liveStream }

    var body: some View {
        Form {
            Section {
                WifiNetworkFields(name: $networkName, password: $password)
                    .disabled(call.isRunning)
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
                .disabled(networkName.isEmpty || status.isActive || check.isRunning || call.isRunning)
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
            } footer: {
                Text("The glass shows the stream only on its Livestream page. To have it show there, turn on \"Wearer can start from the glass\" and start from the glass.")
            }
            .disabled(call.isRunning)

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

            if status.phase == .streaming {
                StreamOutSection(live: live)
            }

            Section {
                TextField("A line for the glass", text: $line)
                Button("Show on the glass") {
                    Task { await showing.run { try await live.show(text: line) } }
                }
                .disabled(line.isEmpty || status.phase != .streaming || showing.isRunning)
                CallErrorRow(status: showing)
            } footer: {
                Text("The glass shows text only while it streams, on its Livestream page.")
            }

            Section {
                Toggle("Wearer can start from the glass", isOn: Binding(
                    get: { glassMayStart },
                    set: { allow in setGlassStart(allow) }
                ))
                .disabled((networkName.isEmpty && !glassMayStart) || call.isRunning)
            } footer: {
                Text("Then the wearer opens Livestream on the glass, and it joins this network. Livestream must be on the glass menu (below). A stream keeps running when you leave this screen.")
            }

            CallErrorRow(status: call)
            GlassMenuSection()
                .disabled(call.isRunning)
        }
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

/// What the app gets from `liveStream.frames` and `liveStream.audio`: H.264 frames and PCM
/// audio, ready to send on to your own server. Shown only while the glass streams, so each
/// stream starts its readout afresh.
private struct StreamOutSection: View {
    let live: GlassLiveStream
    @State private var framesPerSecond = 0
    @State private var kilobitsPerSecond = 0
    @State private var readsAudio = false
    @State private var audioLevel = 0
    @State private var audio = CallStatus()

    var body: some View {
        Section {
            LabeledContent("Frames a second", value: "\(framesPerSecond)")
            LabeledContent("Video", value: "H.264, \(kilobitsPerSecond) kbit/s")
            Toggle("Read the audio", isOn: $readsAudio)
            if readsAudio {
                LabeledContent(
                    "Audio",
                    value: "\(GlassLiveStreamAudio.sampleRate) Hz, \(GlassLiveStreamAudio.channelCount) channel, 16-bit"
                )
                LabeledContent("Audio level", value: "\(audioLevel)%")
            }
            CallErrorRow(status: audio)
        } header: {
            Text("For your server")
        } footer: {
            Text("What your app gets to send on. ThinkARKit sends nothing anywhere itself.")
        }
        .task { await readFrames() }
        .task(id: readsAudio) {
            guard readsAudio else { return }
            await audio.run { try await readAudio() }
        }
    }

    private func readFrames() async {
        var started = ContinuousClock.now
        var frames = 0
        var bytes = 0
        for await frame in live.frames {
            // Send frames and audio to your own server here: an RTMP or WebRTC library takes
            // H.264 like this as it is. Start a new connection at a keyframe (frame.isKeyframe).
            frames += 1
            bytes += frame.data.count
            let seconds = (ContinuousClock.now - started) / .seconds(1)
            guard seconds >= 1 else { continue }
            framesPerSecond = Int((Double(frames) / seconds).rounded())
            kilobitsPerSecond = Int(Double(bytes * 8) / 1000 / seconds)
            (started, frames, bytes) = (.now, 0, 0)
        }
    }

    /// The audio is the wearer's voice: ThinkARKit needs the microphone permission first.
    private func readAudio() async throws {
        guard await AVAudioApplication.requestRecordPermission() else {
            readsAudio = false
            return
        }
        for try await chunk in live.audio {
            audioLevel = Self.peakPercent(chunk.pcm)
        }
    }

    /// The loudest sample in a chunk of signed 16-bit little-endian PCM, as a percentage.
    private static func peakPercent(_ pcm: Data) -> Int {
        var peak = 0
        var index = pcm.startIndex
        while index + 1 < pcm.endIndex {
            let sample = Int16(bitPattern: UInt16(pcm[index]) | UInt16(pcm[index + 1]) << 8)
            peak = max(peak, Int(sample.magnitude))
            index += 2
        }
        return min(100, peak * 100 / Int(Int16.max))
    }
}

/// The glass hides its Livestream app from its menu until the phone puts it there.
/// `liveStream.showOnGlassMenu` changes the menu at once.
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
        } header: {
            Text("On the glass menu")
        } footer: {
            Text("The glass keeps this.")
        }
    }
}

/// ThinkARKit's live picture, for SwiftUI.
private struct GlassPicture: UIViewRepresentable {
    func makeUIView(context: Context) -> GlassLiveStreamView { GlassLiveStreamView(frame: .zero) }
    func updateUIView(_ view: GlassLiveStreamView, context: Context) {}
}
