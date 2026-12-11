import SwiftUI
import ThinkARKit
import UIKit

/// Photo translation: the wearer opens the glass's Photo Translation window
/// and takes a photo; the app answers it with lines the glass shows. This
/// sample has no translator, so it answers every photo with one placeholder
/// line, to show the round trip.
struct PhotoTranslationView: View {
    @Environment(ObservableGlass.self) private var glass
    /// Nil until the glass says: the events replay nothing, so a window opened before this
    /// screen is not known yet.
    @State private var isWindowOpen: Bool?
    @State private var photo: UIImage?
    @State private var call = CallStatus()

    var body: some View {
        Form {
            Section {
                LabeledContent("Window", value: isWindowOpen.map { $0 ? "Open" : "Closed" } ?? "Not known yet")
            } footer: {
                Text("Open Photo Translation on the glass and take a photo. The glass shows the answer below it.")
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
        }
        .navigationTitle("Photo translation")
        .task { await follow() }
    }

    /// Follows the window while the screen is open, and answers each photo.
    private func follow() async {
        let translation = glass.client.photoTranslation
        for await event in translation.events {
            switch event {
            case .windowOpened:
                isWindowOpen = true
            case .windowClosed:
                isWindowOpen = false
            case .photoReceived(let shot):
                photo = UIImage(data: shot.jpeg)
                // Send the photo to your own server here, and send back the
                // lines it reads and translates. This placeholder stands in.
                let lines = [GlassTranslatedLine(original: "Sample text", translated: "Translated by your server")]
                await call.run { try await translation.send(lines, forShot: shot.shotID) }
            @unknown default:
                break
            }
        }
    }
}
