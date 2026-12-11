import SwiftUI
import ThinkARKit
import UIKit

/// Take a photo with the glass camera; on a glass with ``GlassCapability/camera``, record
/// videos and save photos on the glass; and on one with ``GlassCapability/album``, copy
/// those to this phone.
struct PhotoView: View {
    /// The glass has ``GlassCapability/camera``.
    let hasCamera: Bool
    /// The glass has ``GlassCapability/album``.
    let hasAlbum: Bool
    @Environment(ObservableGlass.self) private var glass
    @State private var photo: UIImage?
    @State private var call = CallStatus()
    /// Held here, not in the album rows: the form drops rows that scroll out of view, and that
    /// must not stop a copy. Leaving the screen does.
    @State private var albumCopy: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                Button(call.isRunning ? "Taking a photo…" : "Take a photo") {
                    Task { await call.run { photo = UIImage(data: try await glass.client.takePhoto()) } }
                }
                .disabled(call.isRunning)
            } footer: {
                Text("The photo comes back to this phone.")
            }
            if let photo {
                Section("Last photo") {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: Theme.Size.photoMaxHeight)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                }
            }
            CallErrorRow(status: call)
            if hasCamera {
                CameraSections()
            }
            if hasAlbum {
                AlbumSections(copying: $albumCopy)
            }
        }
        .navigationTitle("Photo")
        .onDisappear { albumCopy?.cancel() }
    }
}

/// Videos and photos kept on the glass, and the video length.
private struct CameraSections: View {
    @Environment(ObservableGlass.self) private var glass
    /// What the glass holds; nil until it has answered.
    @State private var videoLength: Int?
    /// What the Camera menu switch below shows; nil until the glass has answered.
    @State private var cameraOnMenu: Bool?
    @State private var call = CallStatus()

    var body: some View {
        Section {
            if let length = videoLength {
                Stepper(
                    "Video length: \(length) s",
                    value: Binding(get: { length }, set: { save(length: $0, was: length) }),
                    in: 5...GlassCamera.longestVideo,
                    step: 5
                )
            } else {
                LabeledContent("Video length", value: "Reading…")
            }
            Button("Start video") {
                Task { await call.run { try await glass.client.camera.startVideo() } }
            }
            Button("Save a photo on the glass") {
                Task { await call.run { try await glass.client.camera.savePhoto() } }
            }
            // With the Camera app off the menu, the glass would open Photo Translation instead.
            .disabled(cameraOnMenu == false)
            if cameraOnMenu == false {
                Text("Turn on \"Camera on the glass menu\" to save photos on the glass.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Camera")
        } footer: {
            Text("The glass keeps these. A video stops at its length or when the wearer taps; the phone can't stop it.")
        }
        .disabled(call.isRunning)
        // Read again each time the glass links, as after a restart.
        .task(id: glass.state.link) {
            if glass.state.link == .linked {
                await call.run { videoLength = try await glass.client.camera.videoLength() }
            }
        }

        CallErrorRow(status: call)

        let camera = glass.client.camera
        Section {
            MenuSwitch(
                title: "Camera on the glass menu",
                load: { try await camera.isOnGlassMenu() },
                save: { try await camera.showOnGlassMenu($0) },
                onShownChange: { cameraOnMenu = $0 }
            )
        } footer: {
            Text("The wearer takes photos and videos from the glass's Camera app. The glass restarts when this changes.")
        }
    }

    /// Shows the new length at once, and the old one again if the glass refuses it.
    private func save(length: Int, was old: Int) {
        videoLength = length
        Task {
            await call.run {
                do {
                    try await glass.client.camera.setVideoLength(seconds: length)
                } catch {
                    videoLength = old
                    throw error
                }
            }
        }
    }
}

/// The photos and videos the glass saved, copied to this phone over Wi-Fi. The glass
/// deletes each file it sends, so the copies in Documents/Glass album are the only ones.
/// The network is kept in memory only.
private struct AlbumSections: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var networkName = ""
    @State private var password = ""
    @State private var counts: GlassAlbumCounts?
    @State private var progress: GlassAlbumCopyProgress?
    @State private var copied = 0
    @State private var result: GlassAlbumCopyResult?
    @Binding var copying: Task<Void, Never>?
    @State private var call = CallStatus()

    private var album: GlassAlbum { glass.client.album }

    var body: some View {
        Section("On the glass") {
            if let counts {
                LabeledContent("Photos", value: "\(counts.photos)")
                LabeledContent("Videos", value: "\(counts.videos)")
            } else {
                Text("Waiting for the glass…").foregroundStyle(.secondary)
            }
        }
        // ThinkARKit keeps the counts up to date, after a copy too, and clears them when the glass goes.
        .task { for await update in album.countUpdates { counts = update } }

        Section {
            WifiNetworkFields(name: $networkName, password: $password)
            if copying != nil {
                if let progress {
                    LabeledContent(Self.label(for: progress.phase), value: "\(progress.done) of \(progress.total)")
                } else {
                    Text("Starting…").foregroundStyle(.secondary)
                }
                LabeledContent("Copied", value: "\(copied)")
                Button("Stop", role: .destructive) { copying?.cancel() }
            } else {
                Button("Copy to this phone", action: copy)
                    .disabled(networkName.isEmpty)
            }
            if let result, copying == nil {
                Text(Self.summary(of: result))
                    .foregroundStyle(result.stop == nil ? Theme.good : Theme.busy)
            }
            CallErrorRow(status: call)
        } header: {
            Text("Copy to this phone")
        } footer: {
            Text("The glass joins this 2.4 GHz network, and this phone must be on the same one. The glass deletes each file once it has sent it; the copies go to Documents/Glass album.")
        }
    }

    private func copy() {
        let network = GlassWifiNetwork(name: networkName, password: password)
        progress = nil
        copied = 0
        result = nil
        copying = Task {
            await call.run {
                // The callbacks arrive on the main actor.
                result = try await album.copyToPhone(
                    into: URL.documentsDirectory.appending(path: "Glass album", directoryHint: .isDirectory),
                    over: network,
                    onCopied: { _ in copied += 1 },
                    progress: { progress = $0 }
                )
            }
            copying = nil
        }
    }

    private static func label(for phase: GlassAlbumCopyProgress.Phase) -> String {
        switch phase {
        case .connecting: "Glass joining Wi-Fi…"
        case .listing: "Listing the files…"
        case .copying: "Copying…"
        case .converting: "Converting a video…"
        @unknown default: "Working…"
        }
    }

    private static func summary(of result: GlassAlbumCopyResult) -> String {
        var text = "Copied \(result.files.count) of \(result.total)."
        if result.failed > 0 { text += " \(result.failed) failed." }
        if let stop = result.stop { text += " Stopped: \(stop.rawValue)." }
        return text
    }
}
