import SwiftUI
import ThinkARKit

/// Runs one glass call at a time for a view and keeps what went wrong, so
/// every screen handles errors the same way.
@MainActor
@Observable
final class CallStatus {
    private(set) var isRunning = false
    private(set) var error: String?

    func run(_ call: () async throws -> Void) async {
        isRunning = true
        error = nil
        defer { isRunning = false }
        do {
            try await call()
        } catch is CancellationError {
            // The view went away or the user stopped it: nothing to show.
        } catch {
            self.error = Self.describe(error)
        }
    }

    /// ThinkARKit's own sentence, with its code for support.
    static func describe(_ error: any Error) -> String {
        guard let error = error as? ThinkARError else { return error.localizedDescription }
        return "\(error.message) (\(error.code.rawValue))"
    }
}

/// The last error of a `CallStatus`, as a form row.
struct CallErrorRow: View {
    let status: CallStatus

    var body: some View {
        if let error = status.error {
            Label(error, systemImage: "exclamationmark.triangle")
                .foregroundStyle(Theme.error)
        }
    }
}
