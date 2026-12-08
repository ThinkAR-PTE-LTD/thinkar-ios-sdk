import SwiftUI
import ThinkARKit

/// Send a script to the teleprompter. On an Ultra the wearer opens it on the
/// glass; on a V1 glass the app runs the session, and ThinkARKit turns the
/// pages the wearer taps for, or on their own at the chosen speed.
struct TeleprompterView: View {
    let productLine: GlassProductLine?
    @Environment(ObservableGlass.self) private var glass
    @State private var text = "Hello from ThinkARKit.\nThis script is shown on your glasses."
    @State private var mode: TeleprompterScript.Mode = .manual
    @State private var speed: TeleprompterScript.Speed = .medium
    /// The V1 app-driven session; it turns the pages the wearer taps for.
    @State private var pages: TeleprompterPageRun?
    @State private var pageState = TeleprompterPageState.ended
    @State private var lastEvent = "None yet"
    @State private var call = CallStatus()

    var body: some View {
        Form {
            Section("Script") {
                TextEditor(text: $text)
                    .frame(minHeight: Theme.Size.scriptMinHeight)
                Picker("Pages turn", selection: $mode) {
                    Text("By the wearer").tag(TeleprompterScript.Mode.manual)
                    Text("On their own").tag(TeleprompterScript.Mode.automatic)
                    if productLine == .v2 {
                        Text("With the voice").tag(TeleprompterScript.Mode.voice)
                    }
                }
                if mode == .automatic {
                    Picker("Speed", selection: $speed) {
                        Text("Slow").tag(TeleprompterScript.Speed.slow)
                        Text("Medium").tag(TeleprompterScript.Speed.medium)
                        Text("Fast").tag(TeleprompterScript.Speed.fast)
                    }
                }
            }
            Section {
                Button("Send to the glass") {
                    run { try await glass.client.teleprompter.load(TeleprompterScript(text: text, mode: mode, speed: speed)) }
                }
                if productLine == .v1 {
                    Button("Start on the glass") {
                        run {
                            // One session at a time: a running one stops first. A
                            // stop that fails (the link went) must not block the start.
                            try? await stopPages()
                            pages = try await glass.client.teleprompter.startPages(
                                text,
                                autoTurn: mode == .automatic ? speed : nil
                            )
                        }
                    }
                    Button("Stop") { run { try await stopPages() } }
                    if case .showing(let page, let count) = pageState {
                        LabeledContent("Page", value: "\(page + 1) of \(count)")
                        Button("Previous page") { run { try await pages?.flip(.previous) } }
                            .disabled(page == 0)
                        Button("Next page") { run { try await pages?.flip(.next) } }
                            .disabled(page >= count - 1)
                    }
                    if mode == .automatic {
                        Text("A V1 glass has no page timer, so ThinkARKit turns the pages from this phone while the session runs. Previous and Next send the same page turn.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Open the teleprompter on the glass to read it.").foregroundStyle(.secondary)
                }
            }
            .disabled(call.isRunning)
            Section("Last event from the glass") { Text(lastEvent) }
            CallErrorRow(status: call)
        }
        .navigationTitle("Teleprompter")
        .task {
            for await event in glass.client.teleprompter.events {
                lastEvent = String(describing: event)
            }
        }
        .task(id: pages.map(ObjectIdentifier.init)) {
            guard let pages else { return }
            for await state in pages.states {
                pageState = state
            }
        }
    }

    /// Stops the running page session, if there is one.
    private func stopPages() async throws {
        guard let running = pages else { return }
        pages = nil
        pageState = .ended
        try await running.stop()
    }

    private func run(_ work: @escaping () async throws -> Void) {
        Task { await call.run(work) }
    }
}
