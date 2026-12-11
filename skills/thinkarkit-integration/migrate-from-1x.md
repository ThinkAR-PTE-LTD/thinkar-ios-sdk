# From the 1.x iOS package to ThinkARKit 2.0

2.0 replaces the `thinkar-agent-spm` 1.x package outright: one client, `async` calls, typed
errors and a state stream in place of the manager, its delegate and its callbacks. There is
no compatibility layer, so move every 1.x call in one go. Most apps keep their glass code in
one or two classes.

2.0 talks only to the glasses. What needed a server in 1.x (the AI agent, translation, the
firmware download) is gone from the SDK: the app builds it on its own backend, with
ThinkARKit for the glass side. The 1.x versions stay where they are, unchanged, so the
current build keeps working until the switch; they get no fixes.

The migration is done when the app builds with no 1.x name left and its glass flows work on
a glass (the checklist in SKILL.md).

## 1. Change the package

| | 1.x | 2.0 |
| --- | --- | --- |
| Address | `https://github.com/engineer-tar/thinkar-agent-spm.git` | `https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk` |
| Version | the `main` branch | `2.0.2`, Up to Next Major |
| Product and import | `ThinkARAgentSPM` | `ThinkARKit` |
| Minimum iOS | 16.4 | 16.4 (`ObservableGlass` needs 17) |

Remove `thinkar-agent-spm` from the project's package dependencies, add the new address and
the `ThinkARKit` product (see ios.md), and change every `import ThinkARAgentSPM` to
`import ThinkARKit`. Make sure `Info.plist` has all three keys from ios.md; 1.x apps often
have only the Bluetooth one.

## 2. Remove what 1.x exposed besides its own API

1.x let other frameworks show through. With the old package gone the compiler names every
import and call that came from them. Delete `import XRBluetooth` and `import MBFFmpeg`, and
replace each call:

| 1.x | 2.0 |
| --- | --- |
| `XRDeviceManager.shared.isDeviceAvailable` | `GlassClient.shared.state.link == .linked` |
| `XRDeviceManager.shared.glassDevice` | `GlassClient.shared.state.glass` |
| `glassDevice.deviceMac` | `glass.id` |
| `glassDevice.model` | `glass.model` |

## 3. Delete what 2.0 removed

| Removed | Use instead |
| --- | --- |
| The AI agent and translation | The app's own server: send it a photo from `takePhoto()`, and show its answers on the canvas. |
| Battery listeners and caches | Nothing: the state carries the battery. |
| Reconnect and scan tuning, device tokens | Nothing: ThinkARKit finds every glass, reconnects on its own and keeps the tokens. |
| `DebugLogManager` | The `logger` option of `ThinkAR.configure`. |
| Wi-Fi setup and live streaming | `GlassClient.shared.liveStream` |

Live streaming is in ios.md, Live stream; the settings in ios.md, Battery and settings.
If the app uses a 1.x call that none of these tables covers, stop and tell the developer:
2.0 has no call for it yet, so they keep the 1.x package until a later 2.x release adds it.

## 4. Replace each 1.x call

| 1.x | ThinkARKit |
| --- | --- |
| `ThinkARGlassManager` | `GlassClient.shared` |
| The delegate | `GlassClient.shared.states`, or `ObservableGlass` in SwiftUI |
| `ScannedDevice`, `ConnectionState`, `BatteryInfo`, `GlassError`, `StoredDeviceInfo` | `DiscoveredGlass`, `GlassLinkState`, `GlassBattery`, `ThinkARError`, `StoredGlass` |
| `startScan`, `stopScan` | `scan()`; leave the loop to stop |
| `connectToDevice`, `reconnectToStoredDevice` | `connect(to:userID:)` |
| `autoConnectToLastDevice`, `triggerManualReconnect` | `reconnect()` |
| `disconnectDevice`, `reset` | `disconnect()` |
| `unbindDevice` | `unbind(_:)` |
| `getStoredDevices`, `forgetDevice`, `clearAllStoredDevices` | `storedGlasses()`, `forgetGlass(_:)`, `clearLocalData()` |
| `getBatteryInfo`, `requestBatteryInfo` | `state.battery`, `battery()` |
| `getCurrentBrightness`, `setBrightness` and the other settings | `state.settings`, `set(_:)` |
| `requestDeviceSettingsInfo` and the other requests | `refresh()` |
| `getDeviceVersion` | `state.glass?.firmwareVersion` |
| `enterCanvasMode`, `exitCanvasMode`, `clearCanvas`, `drawCanvasText`, `drawCanvasLine`, `drawCanvasBox` | `canvas.enter()`, `.exit()`, `.clear()`, `.drawText`, `.drawLine`, `.drawBox` |
| `canvasSize`, `isCanvasReady` | `GlassCanvas.width`, `.height`, `canvas.isAvailable` |

Calls that took a completion are `async` and throw instead of passing `false`. Build, fix
what the compiler names with these tables, and repeat until it builds.

## What behaves differently

- **Settings and battery answer at once.** 1.x getters blocked for seconds asking the glass;
  2.0's state holds the last value the glass reported (nil before its first report).
- **Reconnecting is automatic.** The link is `retrying` while ThinkARKit rides out a drop:
  delete any reconnect timer the app had.
- **Sign-out** is `clearLocalData()`: it forgets every glass and token.
- **Support:** gate the features on `glass.isSupported` (SKILL.md).

## After: the three common flows

Scan and connect:

```swift
func findAndConnect() async {
    do {
        for try await nearby in GlassClient.shared.scan() {
            guard let found = nearby.first(where: \.isConnectable) else { continue }
            let glass = try await GlassClient.shared.connect(to: found.id, userID: userID)
            print("Connected to \(glass.name)")
            return // leaving the loop stops the scan
        }
    } catch {
        show((error as? ThinkARError)?.message)
    }
}
```

Follow the connection and reconnect at launch, in place of the delegate:

```swift
struct StatusView: View {
    @Environment(ObservableGlass.self) private var glass

    var body: some View {
        Text(glass.state.link == .linked ? "Connected" : "Not connected")
            .task { _ = try? await glass.client.reconnect() }
    }
}
```

Battery and a setting:

```swift
if let battery = GlassClient.shared.state.battery { // at once
    batteryLabel.text = "\(battery.percent)%"
}
do {
    try await GlassClient.shared.set(.brightness(60))
} catch {
    showError(error)
}
```
