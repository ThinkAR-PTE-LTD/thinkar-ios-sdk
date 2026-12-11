import SwiftUI
import ThinkARKit

/// Every setting this glass has. Each control shows the glass's own value
/// (`state.settings`), sends a change with one `set(_:)` call, and is shown
/// only when `capabilities` says the glass has it.
struct SettingsView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var call = CallStatus()
    @State private var newName = ""
    /// The name the last rename gave the glass, shown once it succeeds.
    @State private var renamedTo: String?

    var body: some View {
        Form {
            if let settings = glass.state.settings, let connected = glass.state.glass {
                let has = connected.capabilities
                display(settings, has)
                sound(settings, has)
                notifications(settings, has)
                power(settings, has)
                if has.contains(.rename) {
                    Section("Name") {
                        TextField(connected.name, text: $newName)
                            .textInputAutocapitalization(.words)
                        Button("Rename glasses") { rename() }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                        if let renamedTo {
                            Text("Renamed to \(renamedTo).").foregroundStyle(Theme.good)
                        }
                    }
                }
            } else {
                ProgressView("Reading the glass…")
            }
            CallErrorRow(status: call)
        }
        .navigationTitle("Settings")
        .task { await call.run { try await glass.client.refresh() } }
    }

    // MARK: - Sections

    @ViewBuilder
    private func display(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        Section {
            LevelSlider(title: "Brightness", level: settings.brightness) { send(.brightness($0)) }
                .disabled(has.contains(.autoBrightness) && settings.isAutoBrightness)
            if has.contains(.autoBrightness) {
                Toggle("Automatic brightness", isOn: setting(settings.isAutoBrightness) { .autoBrightness($0) })
            }
            if has.contains(.monocular) {
                Picker("Show on", selection: setting(settings.eyes) { .eyes($0) }) {
                    Text("Both eyes").tag(GlassEyes.both)
                    Text("Left eye").tag(GlassEyes.left)
                    Text("Right eye").tag(GlassEyes.right)
                }
            }
            if has.contains(.screenOffTimeout) {
                Picker(
                    "Screen off after",
                    selection: setting(settings.screenOffTimeoutSeconds) { .screenOffTimeout(seconds: $0) }
                ) {
                    ForEach(ScreenTimeout.choices(including: settings.screenOffTimeoutSeconds), id: \.self) { seconds in
                        Text(ScreenTimeout.label(seconds)).tag(seconds)
                    }
                }
            }
        } header: {
            Text("Display")
        } footer: {
            if has.contains(.screenOffTimeout) {
                Text("A dark screen wakes with raise to wake, a tap on the glass, or the power button. A change from the phone doesn't wake it.")
            }
        }
    }

    @ViewBuilder
    private func sound(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        Section("Sound") {
            LevelSlider(title: "Volume", level: settings.volume) { send(.volume($0)) }
        }
    }

    @ViewBuilder
    private func notifications(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        if has.contains(.notificationRelay) {
            // As AiLENS does: iOS itself hands the phone's notifications to the
            // paired glass, so these switches are all the app needs.
            Section("Notifications") {
                Toggle(isOn: setting(settings.smsRelay) { .smsRelay($0) }) {
                    Text("SMS notifications")
                    Text("Mirror text messages to the glasses")
                }
                Toggle(isOn: setting(settings.appNotificationRelay) { .appNotificationRelay($0) }) {
                    Text("App notifications")
                    Text("Show app alerts from your phone on the glasses")
                }
            }
        }
    }

    @ViewBuilder
    private func power(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        let toggles = [
            SwitchRow(id: .raiseToWake, title: "Raise to wake", isOn: settings.raiseToWake) { .raiseToWake($0) },
            SwitchRow(id: .headDownSleep, title: "Sleep when looking down", isOn: settings.headDownSleep) { .headDownSleep($0) },
            SwitchRow(
                id: .brightenOnWear,
                title: "Screen on when worn",
                help: "Turns the display on when you put the glasses on, and off when you take them off. When this is off, the display stays on until the screen-off time.",
                isOn: settings.brightenOnWear
            ) { .brightenOnWear($0) },
            SwitchRow(id: .smartPlay, title: "Pause audio when taken off", isOn: settings.smartPlay) { .smartPlay($0) },
        ].filter { has.contains($0.id) }
        if !toggles.isEmpty {
            Section("Power and wear") {
                ForEach(toggles) { row in
                    Toggle(isOn: setting(row.isOn, row.change)) {
                        Text(row.title)
                        if let help = row.help { Text(help) }
                    }
                }
            }
        }
    }

    /// One on/off setting, named by the capability that shows it.
    private struct SwitchRow: Identifiable {
        let id: GlassCapability
        let title: String
        var help: String?
        let isOn: Bool
        let change: (Bool) -> GlassSetting
    }

    // MARK: - Sending

    /// Shows the glass's value; a change is sent to the glass, and the
    /// control follows once the glass reports it.
    private func setting<Value>(_ value: Value, _ change: @escaping (Value) -> GlassSetting) -> Binding<Value> {
        Binding(get: { value }, set: { send(change($0)) })
    }

    private func send(_ setting: GlassSetting) {
        Task { await call.run { try await glass.client.set(setting) } }
    }

    private func rename() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        renamedTo = nil
        Task {
            await call.run {
                try await glass.client.set(.name(name))
                newName = ""
                renamedTo = name
            }
        }
    }
}

/// The screen-off choices, in seconds; 0 keeps the screen on.
enum ScreenTimeout {
    static let standard = [10, 30, 60, 180, 0]

    /// The standard choices, plus the glass's own value when it is another.
    static func choices(including current: Int) -> [Int] {
        standard.contains(current) ? standard : [current] + standard
    }

    static func label(_ seconds: Int) -> String {
        switch seconds {
        case 0: "Never"
        case ..<60: "\(seconds) seconds"
        case 60: "1 minute"
        default: seconds.isMultiple(of: 60) ? "\(seconds / 60) minutes" : "\(seconds) seconds"
        }
    }
}

/// A 0–100 slider that sends its value once, when the finger lifts.
struct LevelSlider: View {
    let title: String
    let level: Int
    let onChange: (Int) -> Void
    @State private var dragging: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            LabeledContent(title, value: "\(Int(dragging ?? Double(level)))")
            Slider(
                value: Binding(get: { dragging ?? Double(level) }, set: { dragging = $0 }),
                in: 0 ... 100,
                step: 1
            ) { isEditing in
                guard !isEditing, let dragging else { return }
                onChange(Int(dragging))
                self.dragging = nil
            }
        }
    }
}
