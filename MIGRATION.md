# Migrating from 1.x to 2.0

Move an app from the `thinkar-agent-spm` 1.x package to ThinkARKit 2.0.

## Overview

2.0 is one product, **ThinkARKit**: one `GlassClient`, `async` calls, typed errors and state
streams. It replaces the 1.x API (`ThinkARGlassManager`, its delegate, `lens_*`, ...)
outright: there is no compatibility layer, so you move every 1.x call in one go. Most apps
keep their glass code in one or two classes, so the change is small and local.

2.0 talks only to the glasses. Everything that needed a server (the AI agent, translation,
the firmware download) is gone from the SDK: build it on your own backend with ThinkARKit's
device calls (the "No server code: bring your own backend" article in the ThinkARKit docs).

2.0 supports the AI Ultra glasses. Its features are connecting and the link state, the
battery and settings, canvas drawing, pictures on the display, photos, the camera and live video. Some
1.x features are not in 2.0 yet; Step 3 lists them.

The 1.x versions stay in their repository, unchanged, so your current builds keep working
until you switch; they get no fixes.

The path: steps 1 to 5 below, then the tables to replace each 1.x call. The last section
shows the three most common flows before and after.

## Step 1: Change the package

| | 1.x | 2.0 |
| --- | --- | --- |
| Address | `https://github.com/engineer-tar/thinkar-agent-spm.git` | `https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk` |
| Version | the `main` branch | `2.0.5` ("Up to Next Major") |
| Product | `ThinkARAgentSPM` | `ThinkARKit` |
| Import | `import ThinkARAgentSPM` | `import ThinkARKit` |
| Minimum iOS | 16.4 | 16.4 (`ObservableGlass` needs 17) |

In Xcode: select the project, Package Dependencies, remove `thinkar-agent-spm`, then File >
Add Package Dependencies with the new address and version 2.0.5. Add the `ThinkARKit`
product to the app target and change every `import ThinkARAgentSPM` to `import ThinkARKit`.

Check the app's `Info.plist` has `NSBluetoothAlwaysUsageDescription`.

## Step 2: Remove the vendor imports

1.x leaked the vendor's frameworks. They are gone:

- Delete `import XRBluetooth` and `import MBFFmpeg`.
- Replace the vendor calls the app made directly:

| 1.x | 2.0 |
| --- | --- |
| `XRDeviceManager.shared.isDeviceAvailable` | `GlassClient.shared.state.link == .linked` |
| `XRDeviceManager.shared.glassDevice` | `GlassClient.shared.state.glass` (a `ConnectedGlass?`) |
| `glassDevice.deviceMac` | `glass.id` |
| `glassDevice.state` | `GlassClient.shared.state.link` |
| `glassDevice.model` | `glass.model` (a `GlassModel`) |
| `ThinkARGlassProductLineResolver.productLineForConnectedDevice()` | `GlassClient.shared.state.glass?.productLine` |
| product line `.aiUltra` | `GlassProductLine.v2` |
| `XRGlass`, `XRAIService`, `XRCameraService` and the other `XR*` services | the ThinkARKit call for the feature (tables below) |

## Step 3: Delete what 2.0 removed

These have no 2.0 call. Delete the code that uses them, or rebuild the feature on your own
backend:

| Removed | Use instead |
| --- | --- |
| AI agent: `AIAgentManager`, `AIAgentService`, `AIAgentProtocol`, `WebRTCAgentService`, `LensAgentConnectivity`, `LensAgentSessionCoordinator`, `LensGlassAgentHardwareMuteBridge`, `AIConfig`, the manager's `setAgentSessionActive(_:)` | Your own server: send `GlassClient.takePhoto()` to it and show its answers with `GlassClient.canvas` (the "bring your own backend" article). |
| `DeviceToolHandler` tools: AI photo, brightness, volume, battery | `GlassClient.takePhoto()`, `GlassClient.set(_:)` and `state.battery`. |
| `DeviceToolHandler` video recording | `GlassClient.camera.startVideo()`. |
| `DeviceToolHandler` Health buttons | No 2.0 API. Health data is not in 2.0. |
| Translation: `TranslationService`, `ThinkARLensSimultaneousGlassEntryNotifier`, `ThinkARLensDialogueTranslationGlassEntryNotifier`, `ThinkARGlassesTranslateLanguageMap` | Your own server, the same way as the AI agent. |
| Firmware download: `FirmwareUpdateManager`, `FirmwareDownloadManager`, `FirmwareAPIService` | No 2.0 API. |
| Wi-Fi setup, live streaming (`ThinkARUltraGlassWifiService`, `LiveStreaming`) | `GlassClient.liveStream`: `checkNetwork(_:)`, `start(on:)`, `stop()`, `statuses`, `show(text:)`, and `GlassLiveStreamView` for the picture. |
| `DebugLogManager` | `ThinkAROptions.logger` (`ThinkAR.configure(_:)`). |
| `BluetoothAudioDeviceManager`, `ThinkARGlassAudioSessionManager`, `SharedMicCaptureService`, `KeychainHelper`, `EasyNet`, `XRBluetoothExports`, `XRAudioStreamDispatcher`, `MBFFmpeg` | Internals that leaked; no replacement. |
| Manager: `setupBatteryListener`, `removeBatteryListener`, `pauseBatteryChecks`, `resumeBatteryChecks`, `clearBatteryInfoCache` | Nothing to manage: `GlassClient.shared.states` carries the battery. |
| Manager: `getDeviceModelCode` | `state.glass?.model`. |
| Manager: `preferScanBasedAutoConnect`, `macConnectDelay`, `setAutoReconnect(enabled:)`, `autoReconnectEnabled`, `maxReconnectAttempts`, `glassScanMode`, `getDeviceToken(for:)`, `refreshDeviceToken`, `isDeviceStillPaired`, `cleanupOldDevices`, `cleanupUnpairedDevices`, `reconnectWithFallback`, `seedPeripheralTelemetryAfterConnect`, `suppressPhoneVolumeMirrorFromGlassTelemetry` | Nothing: ThinkARKit finds every ThinkAR glass, reconnects on its own and keeps the tokens in its token store. |
| `monocularModeFromScreenLightenSDKValue`, `screenLightenSyncValue`, `clearMonocularModeCache` | `state.settings?.eyes`. |
| `ThinkARGlassScanModeResolver`, `ThinkARGlassProductLineResolver`, `ThinkARGlassUltraModel` | `DiscoveredGlass.model`, `ConnectedGlass.productLine`, `GlassModel`. |
| `lens_fontIndex(fromAIDesktopFontSize:)`, `signalGlassOpenTeleprompterFromAIAgent`, `ThinkARTeleprompterAgentOpenDefaults` | AI agent only; removed with it. |

### Not in 2.0 yet

These have no public call in 2.0 on either platform; a later 2.x release adds them. Keep the
1.x package for the 1.x ones until then:

- The teleprompter, navigation, contacts and the AI screen (1.x: `ThinkARGlassTeleprompter`,
  its `lens_*` and `ultra_*` calls and listeners, `ThinkARTeleprompterFontMetrics`,
  `ThinkARGlassTeleprompterPager`, `String.thinkAR_filterCharactersForTeleprompter()`).
- Glass controls and gestures (1.x: `isGlassControlReady`,
  `sendGlassControlAction(_:completion:)`, `GlassControlAction`).
- The glass microphone, screenshots and the album (1.x: `ThinkARGlassAlbumSyncService`,
  `AlbumSync`).
- Firmware updates and device logs (1.x: `updateFirmware`, `downgradeFirmware`,
  `cancelFirmwareUpdate`, `getFirmwareUpdateState`, `FirmwareUpdateState`,
  `DeviceLogDownloader`).
- The do not disturb, language, screen on, incoming call, power saving and touch sound
  settings (1.x: `getCurrentScreenControl`, `setScreenControl`, `getCurrentDoNotDisturb`,
  `setDoNotDisturb`, `syncAppLanguage(_:)`, `getDeviceCurrentLanguage`).
- Closing a picture on the display from the app: on the AI Ultra the wearer closes it.
- A filled box on the canvas (1.x `drawCanvasBox`'s fill): `drawBox` draws an outline.

## Step 4: Replace each 1.x call

Every other 1.x name has a ThinkARKit replacement. Each row is a compile error until you
change it; `GlassClient` calls are on `GlassClient.shared`.

| 1.x | ThinkARKit |
| --- | --- |
| `ThinkARGlassManager` | `GlassClient.shared` |
| `ThinkARGlassManagerDelegate` | `GlassClient.shared.states`, or `ObservableGlass` in SwiftUI |
| `ScannedDevice` | `DiscoveredGlass` |
| `ConnectionState` | `GlassLinkState` |
| `ConnectionResult` | `connect(to:userID:)` returns a `ConnectedGlass` or throws |
| `BatteryInfo` | `GlassBattery` |
| `GlassError` | `ThinkARError` |
| `StoredDeviceInfo` | `StoredGlass` |
| `ThinkARGlassProductLine` | `GlassProductLine` |
| `ThinkARGlassManager.MonocularMode` | `GlassEyes` |
| `initialize()` | nothing |
| `reset()` | `disconnect()` |
| `startScan(mode:)`, `stopScan()`, `isDiscoveryActive` | `scan()` (stop by leaving the loop), `state.isScanning` |
| `connectToDevice(deviceMac:userId:)`, `connectToDeviceByMac(deviceMac:userId:deviceToken:)` | `connect(to:userID:)` |
| `reconnectToStoredDevice(_:)` | `connect(to:userID:)` |
| `autoConnectToLastDevice()`, `triggerManualReconnect()`, `checkAndRestoreConnection()` | `reconnect()` |
| `cancelPendingReconnection()`, `disconnectDevice(cancelAutoReconnect:)` | `disconnect()` |
| `unbindDevice(deviceMac:completion:)` | `unbind(_:)` |
| `getStoredDevices()`, `loadStoredDevices()`, `getPairedStoredDevices()` | `storedGlasses()` |
| `getMostRecentStoredDevice()` | `storedGlasses().first` |
| `forgetDevice(deviceMac:)` | `forgetGlass(_:)` |
| `clearAllStoredDevices()` | `clearLocalData()` |
| `connectionState`, `connectedProductLine` | `state.link`, `state.glass?.productLine` |
| `getBatteryInfo()`, `requestBatteryInfo()` | `state.battery`, `battery()` |
| `getCurrentBrightness`, `setBrightness` | `state.settings?.brightness`, `set(.brightness(_:))` |
| `getCurrentAutoBrightness`, `setAutoBrightness` | `state.settings?.isAutoBrightness`, `set(.autoBrightness(_:))` |
| `getCurrentVolume`, `setVolume` | `state.settings?.volume`, `set(.volume(_:))` |
| `getScreenTimeout`, `setScreenTimeout`, `screenTimeoutOptions`, `screenTimeoutLabel` | `state.settings?.screenOffTimeoutSeconds`, `set(.screenOffTimeout(seconds:))` (format the label in your app) |
| `getCurrentMonocularMode`, `setMonocularMode`, `setBothEyesOn`, `setLeftEyeOnly`, `setRightEyeOnly` | `state.settings?.eyes`, `set(.eyes(_:))` |
| `requestBrightnessInfo()`, `requestVolumeInfo()`, `requestMonocularModeInfo()`, `requestDeviceSettingsInfo()` | `refresh()` |
| `getDeviceVersion(completion:)` | `state.glass?.firmwareVersion` |
| `enterCanvasMode`, `exitCanvasMode`, `clearCanvas`, `drawCanvasText`, `drawCanvasLine`, `drawCanvasBox` | `canvas.enter()`, `.exit()`, `.clear()`, `.drawText(_:x:y:)`, `.drawLine(...)`, `.drawBox(...)` |
| `canvasSize`, `isCanvasReady`, `canvasModeSupportedForConnectedGlass` | `GlassCanvas.width`/`.height`, `canvas.isAvailable` |

The delegate goes away: read `GlassClient.shared.state` for the latest value, loop over
`GlassClient.shared.states` to follow changes, or use `ObservableGlass` in SwiftUI. Calls
that took a completion are `async` and throw a `ThinkARError` instead of passing `false`.

## Step 5: Build

Fix what the compiler names, with the tables above, until the app builds. Then run the
flows your app uses on a glass, and read the next section: some things answer differently.

## What behaves differently

| | 1.x | 2.0 |
| --- | --- | --- |
| Battery, volume, eye mode and the other settings | Getters blocked for 2–5 seconds asking the glass | `state` holds the last value the glass reported, at once (`nil` before the first report). `battery()` and `refresh()` ask again. |
| Callbacks | Delegate and completions on any queue | `async` calls and `AsyncSequence` streams; `ObservableGlass` updates on the main actor. |
| Errors | `GlassError` with `code` and `message` | `ThinkARError` with a typed `ThinkARErrorCode`, shared with Android and React Native. |
| Reconnect and scan | Tuned by the app | Automatic; every ThinkAR glass is found. `state.link` is `.retrying` while it reconnects. |
| Device tokens | Passed in and returned by the app | Kept by the token store (`ThinkAROptions`). |
| Sign-out | `clearAllStoredDevices()` cleared the list | `clearLocalData()` forgets every glass and token. |
| Product line (V1 or V2) | From the model name | From what the glass reports. |

## New in 2.0

- `GlassClient.takePhoto()` takes a photo outside an AI session.
- `GlassClient.display` shows a picture on the glass, and `GlassClient.camera` starts a video
  and saves a photo on the glass.
- `ObservableGlass` for SwiftUI, and one `GlassState` stream for everything the glass reports.
- `ThinkAR.configure(_:)`: a logger, your own token store, an ownership check.

## Before and after: the three most common flows

### 1. Scan and connect

Before (1.x):

```swift
final class Glasses: ThinkARGlassManagerDelegate {
    let manager = ThinkARGlassManager()
    init() { manager.delegate = self }

    func find() { _ = manager.startScan(mode: nil) }

    func glassManager(_ manager: ThinkARGlassManager, deviceFound device: ScannedDevice) {
        manager.stopScan()
        _ = manager.connectToDevice(deviceMac: device.uuid, userId: userID)
    }

    func glassManager(_ manager: ThinkARGlassManager, connectionResult result: ConnectionResult) {
        if !result.success { show(result.error) }
    }
}
```

After (ThinkARKit):

```swift
func findAndConnect() async {
    do {
        for try await nearby in GlassClient.shared.scan() {
            guard let glass = nearby.first(where: \.isConnectable) else { continue }
            let connected = try await GlassClient.shared.connect(to: glass.id, userID: userID)
            print("Connected to \(connected.name)")
            return  // leaving the loop stops the scan
        }
    } catch {
        show((error as? ThinkARError)?.message)
    }
}
```

### 2. Follow the connection and reconnect

Before:

```swift
func glassManager(_ manager: ThinkARGlassManager, connectionStateChanged state: ConnectionState, deviceMac: String?) {
    statusLabel.text = state == .connected ? "Connected" : "Not connected"
}

func reconnectAtLaunch() { _ = manager.autoConnectToLastDevice() }
```

After, in SwiftUI:

```swift
struct StatusView: View {
    @Environment(ObservableGlass.self) private var glass

    var body: some View {
        Text(glass.state.link == .linked ? "Connected" : "Not connected")
            .task { _ = try? await glass.client.reconnect() }
    }
}
```

Or without SwiftUI: `for await state in GlassClient.shared.states { ... }`. ThinkARKit
reconnects on its own after a drop (`state.link == .retrying`).

### 3. Battery and a setting

Before:

```swift
if let battery = manager.getBatteryInfo() {     // blocked for seconds
    batteryLabel.text = "\(battery.level)%"
}
manager.setBrightness(60) { ok in
    if !ok { showError() }
}
```

After:

```swift
if let battery = GlassClient.shared.state.battery {   // at once
    batteryLabel.text = "\(battery.percent)%"
}
do {
    try await GlassClient.shared.set(.brightness(60))
} catch {
    showError(error)
}
```
