import SwiftUI
import ThinkARKit

/// Every setting this glass has. Each control shows the glass's own value
/// (`state.settings`), sends a change with one `set(_:)` call, and is shown
/// only when `capabilities` says the glass has it.
struct SettingsView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var call = CallStatus()
    @State private var newName = ""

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
                        Button("Rename glasses") { send(.name(newName)) }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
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
            if has.contains(.screenLighten) {
                Picker("Light up on wake", selection: setting(settings.screenLighten) { .screenLighten($0) }) {
                    Text("Off").tag(GlassScreenLighten.off)
                    Text("Low").tag(GlassScreenLighten.low)
                    Text("High").tag(GlassScreenLighten.high)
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
            if has.contains(.screenOn) {
                Toggle("Screen on", isOn: setting(settings.isScreenOn) { .screenOn($0) })
            }
        } header: {
            Text("Display")
        } footer: {
            Text("On an Ultra the glass shows the new level while it is on its AI screen, whether you opened it from this app (AI Screen, Open) or on the glass. On any other screen the level changes and nothing is shown.")
        }
    }

    @ViewBuilder
    private func sound(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        Section("Sound") {
            LevelSlider(title: "Volume", level: settings.volume) { send(.volume($0)) }
            if has.contains(.touchSounds), let touchSounds = settings.touchSounds {
                Toggle("Touch sounds", isOn: setting(touchSounds) { .touchSounds($0) })
                if let level = settings.touchSoundsVolumeLevel {
                    Stepper(
                        "Touch sound level \(level)",
                        value: setting(level) { .touchSoundsVolume(level: $0) },
                        in: GlassSettings.touchSoundsVolumeLevels
                    )
                    .disabled(!touchSounds)
                }
            }
        }
    }

    @ViewBuilder
    private func notifications(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        if has.contains(.doNotDisturb) || has.contains(.incomingCallRelay) || has.contains(.notificationRelay) {
            Section("Notifications") {
                if has.contains(.doNotDisturb) {
                    Toggle("Do not disturb", isOn: setting(settings.doNotDisturb) { .doNotDisturb($0) })
                }
                if has.contains(.incomingCallRelay) {
                    Toggle("Incoming calls", isOn: setting(settings.incomingCallRelay) { .incomingCallRelay($0) })
                }
                if has.contains(.notificationRelay) {
                    Toggle("Text messages", isOn: setting(settings.smsRelay) { .smsRelay($0) })
                    Toggle("App notifications", isOn: setting(settings.appNotificationRelay) { .appNotificationRelay($0) })
                }
            }
        }
    }

    @ViewBuilder
    private func power(_ settings: GlassSettings, _ has: Set<GlassCapability>) -> some View {
        let toggles = [
            SwitchRow(id: .smartPowerSaving, title: "Smart power saving", isOn: settings.smartPowerSaving) { .smartPowerSaving($0) },
            SwitchRow(id: .lowBatteryMode, title: "Low battery mode", isOn: settings.lowBatteryMode) { .lowBatteryMode($0) },
            SwitchRow(id: .raiseToWake, title: "Raise to wake", isOn: settings.raiseToWake) { .raiseToWake($0) },
            SwitchRow(id: .headDownSleep, title: "Sleep when looking down", isOn: settings.headDownSleep) { .headDownSleep($0) },
            SwitchRow(id: .brightenOnWear, title: "Brighten when worn", isOn: settings.brightenOnWear) { .brightenOnWear($0) },
            SwitchRow(id: .smartPlay, title: "Pause audio when taken off", isOn: settings.smartPlay) { .smartPlay($0) },
        ].filter { has.contains($0.id) }
        if !toggles.isEmpty {
            Section("Power and wear") {
                ForEach(toggles) { row in
                    Toggle(row.title, isOn: setting(row.isOn, row.change))
                }
            }
        }
    }

    /// One on/off setting, named by the capability that shows it.
    private struct SwitchRow: Identifiable {
        let id: GlassCapability
        let title: String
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
