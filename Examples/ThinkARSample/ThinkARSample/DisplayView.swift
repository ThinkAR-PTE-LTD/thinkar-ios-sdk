import PhotosUI
import SwiftUI
import ThinkARKit
import UIKit

/// Show a photo from the library on the glass display. A V1 goes back to its
/// menu with a button; an Ultra keeps the picture until the wearer
/// double-taps, and the next one waits until the app is told it closed.
/// ThinkARKit says whether a picture may still show, so this screen reads it
/// rather than keeping its own flag.
struct DisplayView: View {
    let productLine: GlassProductLine?
    @Environment(ObservableGlass.self) private var glass
    @State private var item: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var call = CallStatus()
    /// An Ultra picture may still show (ThinkARKit's answer), so the next one waits.
    @State private var waitingForClose = false
    /// The wearer closed the last picture, so the next one shows.
    @State private var ready = false

    /// The SDK says how this glass's picture goes away.
    private var closesByWearer: Bool { glass.client.display.closesByWearer }

    var body: some View {
        // Read here, on the main actor: the picker's label closure is not.
        let pickTitle = photo == nil ? "Choose a photo" : "Choose another photo"
        Form {
            Section {
                PhotosPicker(selection: $item, matching: .images) {
                    Label(pickTitle, systemImage: "photo.on.rectangle")
                }
            }
            if let photo {
                Section {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: Theme.Size.photoMaxHeight)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                    Button(call.isRunning ? "Sending to the glass…" : "Show on glass") {
                        ready = false
                        Task { await call.run { try await show(photo) } }
                    }
                    .disabled(call.isRunning || waitingForClose)
                } footer: {
                    Text(productLine == .v2
                        ? "ThinkARKit shrinks the photo to fit 640 x 480 in 256 greys. The glass shows it at half brightness, black as see-through. A big photo takes a while."
                        : "ThinkARKit fits the photo to the display in 16 greys. Black shows as see-through, and a detailed photo takes a few seconds.")
                }
            }
            if closesByWearer {
                if waitingForClose {
                    Section {
                        Button("The wearer closed it", systemImage: "checkmark.circle") {
                            Task {
                                await glass.client.display.markClosed()
                                waitingForClose = await glass.client.display.pictureMayShow()
                                ready = !waitingForClose
                            }
                        }
                    } header: {
                        Text("A photo may still be on the glass")
                    } footer: {
                        Text("It stays until the wearer double-taps the touch bar. The glass doesn't tell the phone when that happens, so tap above once they have; a photo sent before then would garble the display.")
                    }
                } else if ready {
                    Section { Text("Ready: the next photo will show.").foregroundStyle(.secondary) }
                }
            } else {
                Section {
                    Button("Back to menu") {
                        Task { await call.run { try await glass.client.display.close() } }
                    }
                    .disabled(call.isRunning)
                }
            }
            CallErrorRow(status: call)
        }
        .navigationTitle("Picture on glass")
        .task(id: closesByWearer) {
            if closesByWearer { waitingForClose = await glass.client.display.pictureMayShow() }
        }
        .onChange(of: item) { _, newItem in
            Task { photo = await load(newItem) }
        }
    }

    private func show(_ photo: UIImage) async throws {
        guard let image = upright(photo) else { return }
        do {
            try await glass.client.display.show(image)
        } catch {
            // Also after a failure: an unconfirmed picture may still show.
            await readWaiting()
            throw error
        }
        await readWaiting()
    }

    private func readWaiting() async {
        if closesByWearer { waitingForClose = await glass.client.display.pictureMayShow() }
    }

    private func load(_ item: PhotosPickerItem?) async -> UIImage? {
        guard let data = try? await item?.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }

    /// The photo as the camera held it: a `CGImage` alone ignores the
    /// photo's orientation, so a portrait shot would arrive on its side.
    private func upright(_ photo: UIImage) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: photo.size, format: format).image { _ in
            photo.draw(at: .zero)
        }.cgImage
    }
}
