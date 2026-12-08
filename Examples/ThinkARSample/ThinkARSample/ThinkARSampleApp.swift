import SwiftUI
import ThinkARKit

@main
struct ThinkARSampleApp: App {
    @State private var glass: ObservableGlass
    @State private var firmware = FirmwareUpdater()
    /// ThinkARKit's log lines for this run, to read and share on the phone.
    @State private var log: LogBook

    init() {
        // Once, before the first use of `GlassClient.shared`. No ownership
        // check: the SDK then never silently re-pairs a glass that lost its
        // pairing (it fails closed). A real app answers from its own backend.
        let log = LogBook()
        _log = State(initialValue: log)
        do {
            try ThinkAR.configure(ThinkAROptions(logger: log.logger()))
        } catch {
            assertionFailure("ThinkAR.configure was called twice: \(error)")
        }
        _glass = State(initialValue: ObservableGlass())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(glass)
                .environment(firmware)
                .environment(log)
                .task { await glass.follow() }
        }
    }
}
