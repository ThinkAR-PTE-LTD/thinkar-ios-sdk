import SwiftUI
import ThinkARKit

/// The link state as the wearer reads it. ThinkARKit decides the state; the
/// app only names it (it never re-derives one).
struct LinkStateLabel: View {
    let state: GlassState

    var body: some View {
        Label(title, systemImage: symbol)
            .foregroundStyle(colour)
    }

    private var title: String {
        switch state.link {
        case .idle: "Not connected"
        case .connecting: "Connecting…"
        case .linked: "Connected"
        case .retrying:
            state.nextRetryIn.map { "Reconnecting in \(Int($0)) s" } ?? "Reconnecting…"
        case .needsAttention: "Still reconnecting"
        // The released binary may add a state in a later version.
        @unknown default: "Connecting…"
        }
    }

    private var symbol: String {
        switch state.link {
        case .linked: "checkmark.circle.fill"
        case .idle: "circle"
        case .connecting, .retrying, .needsAttention: "arrow.triangle.2.circlepath"
        @unknown default: "arrow.triangle.2.circlepath"
        }
    }

    private var colour: Color {
        switch state.link {
        case .linked: Theme.good
        case .idle: .secondary
        case .connecting, .retrying, .needsAttention: Theme.busy
        @unknown default: Theme.busy
        }
    }
}
