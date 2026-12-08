import SwiftUI
import ThinkARKit

/// One firmware update for the whole app, so leaving the screen and coming
/// back still shows it and can still cancel it.
@MainActor
@Observable
final class FirmwareUpdater {
    private(set) var progress: FirmwareUpdateProgress?
    private(set) var outcome: String?
    private(set) var isRunning = false
    let status = CallStatus()
    private var run: Task<Void, Never>?

    /// Updates from `file`; `targetVersion` is the version it installs, when
    /// known.
    func start(_ file: URL, targetVersion: String?, on client: GlassClient) {
        guard run == nil else { return }
        outcome = nil
        progress = nil
        isRunning = true
        run = Task {
            // The progress closure is called from any thread: an AsyncStream
            // brings the steps to the main actor in the order they happened.
            let (steps, step) = AsyncStream.makeStream(of: FirmwareUpdateProgress.self)
            let follow = Task { for await next in steps { progress = next } }
            await status.run {
                defer { step.finish() }
                // A real app passes the size and SHA-256 your server published
                // for the release; `file(at:)` reads them from the file itself.
                let release = try await Self.release(from: file, targetVersion: targetVersion)
                try await client.updateFirmware(release) { step.yield($0) }
                outcome = "The glass is updated."
            }
            await follow.value
            isRunning = false
            run = nil
        }
    }

    /// Reads and hashes the whole file, so off the main actor.
    private nonisolated static func release(from file: URL, targetVersion: String?) async throws -> FirmwareUpdate {
        var release = try FirmwareUpdate.file(at: file)
        release.targetVersion = targetVersion
        return release
    }

    func cancel() {
        run?.cancel()
    }
}
