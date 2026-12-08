import SwiftUI
import ThinkARKit
import UniformTypeIdentifiers

/// Put a firmware file from the phone on the glass. ThinkARKit downloads
/// nothing: your app gets the file (from your own server, here from Files)
/// and hands it over.
struct FirmwareView: View {
    @Environment(ObservableGlass.self) private var glass
    @Environment(FirmwareUpdater.self) private var updater
    @State private var isPicking = false
    @State private var file: URL?
    @State private var targetVersion = ""
    @State private var call = CallStatus()

    var body: some View {
        Form {
            Section {
                Button(file?.lastPathComponent ?? "Choose a firmware file") { isPicking = true }
                TextField("Version it installs (optional)", text: $targetVersion)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } footer: {
                Text("With a version, the update ends once the glass runs it. Without one, once the glass is back from its restart. The glass needs enough battery, or to be charging.")
            }
            Section {
                if updater.isRunning {
                    Button("Cancel", role: .destructive) { updater.cancel() }
                } else {
                    Button("Update the glass") { start() }.disabled(file == nil)
                }
                if let progress = updater.progress {
                    LabeledContent("Step", value: progress.phase)
                    if let fraction = progress.fraction {
                        ProgressView(value: fraction)
                    }
                }
                if let outcome = updater.outcome {
                    Text(outcome)
                }
            }
            CallErrorRow(status: updater.status)
            CallErrorRow(status: call)
        }
        .navigationTitle("Firmware")
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.data]) { result in
            Task { await call.run { file = try Self.copyIn(try result.get()) } }
        }
    }

    private func start() {
        guard let file else { return }
        let version = targetVersion.trimmingCharacters(in: .whitespaces)
        updater.start(file, targetVersion: version.isEmpty ? nil : version, on: glass.client)
    }

    /// A file from Files is lent to the app; keep a copy for the update.
    private static func copyIn(_ picked: URL) throws -> URL {
        let lent = picked.startAccessingSecurityScopedResource()
        defer { if lent { picked.stopAccessingSecurityScopedResource() } }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(picked.lastPathComponent)
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.copyItem(at: picked, to: copy)
        return copy
    }
}
