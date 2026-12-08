import SwiftUI
import ThinkARKit

/// Scan for glasses nearby and connect to one, or reconnect to a saved one.
struct ConnectView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var isScanning = false
    @State private var nearby: [DiscoveredGlass] = []
    @State private var saved: [StoredGlass] = []
    /// The scan, and the connect or saved-list read: separate, so a tap on a
    /// glass gets through while the scan runs.
    @State private var scan = CallStatus()
    @State private var call = CallStatus()

    var body: some View {
        List {
            Section {
                LinkStateLabel(state: glass.state)
                if !glass.state.isBluetoothOn {
                    Text("Turn Bluetooth on to find your glasses.")
                        .foregroundStyle(.secondary)
                }
                Button(isScanning ? "Stop scanning" : "Scan for glasses") { isScanning.toggle() }
            }
            Section("Nearby") {
                if nearby.isEmpty {
                    Text(isScanning ? "Looking…" : "Scan to find glasses.").foregroundStyle(.secondary)
                }
                ForEach(nearby) { found in
                    Button {
                        connect(to: found.id)
                    } label: {
                        LabeledContent(found.name ?? found.id, value: "\(found.rssi) dBm")
                    }
                    .disabled(!found.isConnectable || call.isRunning)
                }
            }
            if !saved.isEmpty {
                Section("Saved on this phone") {
                    ForEach(saved) { stored in
                        Button(stored.name) { connect(to: stored.id) }
                            .disabled(call.isRunning)
                    }
                }
            }
            CallErrorRow(status: scan)
            CallErrorRow(status: call)
        }
        // The scan runs while this task does: toggling `isScanning`, or
        // leaving the screen, cancels it and the scan stops.
        .task(id: isScanning) {
            guard isScanning else { return }
            await scan.run {
                for try await found in glass.client.scan() {
                    nearby = found
                }
            }
            // Only a scan that ended on its own; a cancelled one was replaced.
            if !Task.isCancelled { isScanning = false }
        }
        .task {
            await call.run { saved = try await glass.client.storedGlasses() }
        }
    }

    private func connect(to glassID: String) {
        isScanning = false
        Task {
            await call.run { _ = try await glass.client.connect(to: glassID) }
        }
    }
}
