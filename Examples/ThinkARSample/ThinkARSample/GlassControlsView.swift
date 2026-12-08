import SwiftUI
import ThinkARKit

/// Use the glass's touch bar and button from the phone, and see the wearer's
/// own gestures where the glass reports them (V1).
struct GlassControlsView: View {
    /// Whether the glass takes gestures from the phone (`GlassCapability.glassControls`).
    let takesControls: Bool
    /// Whether the glass reports the wearer's gestures (`GlassCapability.glassGestures`).
    let hearsGestures: Bool

    @Environment(ObservableGlass.self) private var glass
    @State private var gestures: [HeardGesture] = []
    @State private var call = CallStatus()

    var body: some View {
        Form {
            if takesControls { controls }
            if hearsGestures {
                Section {
                    if gestures.isEmpty {
                        Text("None yet").foregroundStyle(.secondary)
                    }
                    ForEach(gestures) { heard in
                        LabeledContent(heard.kind, value: heard.screen)
                    }
                } header: {
                    Text("Wearer's gestures")
                } footer: {
                    Text("Sent from the glass's navigation screens only: on the AI screen a tap turns the mic on or off and is not reported. Newest first.")
                }
            }
        }
        .navigationTitle("Glass controls")
        .task {
            guard hearsGestures else { return }
            for await gesture in glass.client.gestures {
                gestures.insert(HeardGesture(gesture), at: 0)
                gestures = Array(gestures.prefix(Theme.Count.gesturesKept))
            }
        }
    }

    @ViewBuilder private var controls: some View {
        Group {
            Section("Touch bar") {
                control(.swipeForward, "Swipe forward", "arrow.right")
                control(.swipeBackward, "Swipe back", "arrow.left")
                control(.tapOnce, "Tap", "hand.tap")
                control(.tapTwice, "Double tap", "hand.tap.fill")
                control(.longPress, "Long press", "hand.point.up")
            }
            Section {
                control(.buttonPressOnce, "Press", "circle.circle")
                control(.buttonPressTwice, "Press twice", "circle.circle.fill")
            } header: {
                Text("Button")
            } footer: {
                Text("The glass acts as if the wearer did it.")
            }
        }
        .disabled(call.isRunning)
        CallErrorRow(status: call)
    }

    private func control(_ action: GlassControlAction, _ title: String, _ symbol: String) -> some View {
        Button {
            Task { await call.run { try await glass.client.perform(action) } }
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

/// One gesture as the list shows it.
private struct HeardGesture: Identifiable {
    let id = UUID()
    let kind: String
    let screen: String

    init(_ gesture: GlassGesture) {
        switch gesture.kind {
        case .home: kind = "Home"
        case .back: kind = "Back"
        case .confirm: kind = "Confirm"
        case .tap: kind = "Tap"
        @unknown default: kind = "Other"
        }
        screen = gesture.screen
    }
}
