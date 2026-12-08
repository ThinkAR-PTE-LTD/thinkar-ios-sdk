import SwiftUI
import ThinkARKit
import UIKit

/// Save what the glass is showing and see it on the phone.
struct ScreenCaptureView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var call = CallStatus()
    @State private var shot: UIImage?
    @State private var received: Double = 0

    var body: some View {
        Form {
            Section {
                Button(call.isRunning ? "Capturing…" : "Capture the glass screen") {
                    Task { await call.run(capture) }
                }
                .disabled(call.isRunning)
                if call.isRunning {
                    ProgressView(value: received)
                }
            }
            if let shot {
                Section("Glass screen") {
                    Image(uiImage: shot)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: Theme.Size.photoMaxHeight)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
                }
            }
            CallErrorRow(status: call)
        }
        .navigationTitle("Screen capture")
    }

    private func capture() async throws {
        received = 0
        let screenshot = try await glass.client.captureScreen { got, total in
            guard total > 0 else { return }
            let fraction = Double(got) / Double(total)
            Task { @MainActor in received = fraction }
        }
        shot = UIImage(contentsOfFile: screenshot.fileURL.path)
    }
}
