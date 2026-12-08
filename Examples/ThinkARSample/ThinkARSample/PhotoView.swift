import SwiftUI
import ThinkARKit
import UIKit

/// Take a photo with the glass camera (Ultra-class glasses), and on a glass
/// with ``GlassCapability/camera``, record videos and save photos on the glass.
struct PhotoView: View {
    /// The glass has ``GlassCapability/camera``.
    let hasCamera: Bool
    @Environment(ObservableGlass.self) private var glass
    @State private var photo: UIImage?
    @State private var call = CallStatus()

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
        }
        .navigationTitle("Photo")
    }
}

/// Videos and photos kept on the glass, and the video length.
private struct CameraSections: View {
    @Environment(ObservableGlass.self) private var glass
    /// What the glass holds; nil until it has answered.
    @State private var videoLength: Int?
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
