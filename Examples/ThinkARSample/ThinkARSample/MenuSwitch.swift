import SwiftUI
import ThinkARKit

/// One menu switch: read when the glass links, and shown as the glass last said, or as
/// written once it took the change.
struct MenuSwitch: View {
    @Environment(ObservableGlass.self) private var glass
    let title: String
    let load: () async throws -> Bool
    let save: (Bool) async throws -> Void
    /// Told what the switch shows each time it changes: nil while unknown.
    var onShownChange: (Bool?) -> Void = { _ in }
    /// What the glass holds; nil until it has answered.
    @State private var shown: Bool?
    @State private var call = CallStatus()

    var body: some View {
        Group {
            if let shown {
                Toggle(title, isOn: Binding(get: { shown }, set: { change($0) }))
                .disabled(call.isRunning)
            } else if call.isRunning {
                LabeledContent(title, value: "Reading…")
            } else {
                Button("Try again: \(title)") { Task { await read() } }
            }
            CallErrorRow(status: call)
        }
        // Read again each time the glass links, as after a restart.
        .task(id: glass.state.link) {
            if glass.state.link == .linked { await read() }
        }
        .onChange(of: shown, initial: true) { _, value in onShownChange(value) }
    }

    private func read() async {
        await call.run { shown = try await load() }
    }

    /// The glass took the change once the call returns, so it shows at once. A failed change
    /// shows "Try again", since the glass may not have answered.
    private func change(_ to: Bool) {
        Task {
            await call.run {
                do {
                    try await save(to)
                    shown = to
                } catch {
                    shown = nil
                    throw error
                }
            }
        }
    }
}
