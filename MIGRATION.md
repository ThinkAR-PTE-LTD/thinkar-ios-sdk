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

The 1.x versions stay in their repository, unchanged, so your current builds keep working
until you switch; they get no fixes.

The path: steps 1 to 5 below, then the tables to replace each 1.x call. The last section
shows the five most common flows before and after.

## Step 1: Change the package

| | 1.x | 2.0 |
| --- | --- | --- |
| Address | `https://github.com/engineer-tar/thinkar-agent-spm.git` | `https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk` |
| Version | the `main` branch | `2.0.0` ("Up to Next Major") |
| Product | `ThinkARAgentSPM` | `ThinkARKit` |
| Import | `import ThinkARAgentSPM` | `import ThinkARKit` |
| Minimum iOS | 16.4 | 16.4 (`ObservableGlass` needs 17) |

In Xcode: select the project, Package Dependencies, remove `thinkar-agent-spm`, then File >
Add Package Dependencies with the new address and version 2.0.0. Add the `ThinkARKit`
product to the app target and change every `import ThinkARAgentSPM` to `import ThinkARKit`.

Check the app's `Info.plist` has `NSBluetoothAlwaysUsageDescription`, plus
`NSMicrophoneUsageDescription` if it uses the glass microphone or the teleprompter's voice
follow, and `NSSpeechRecognitionUsageDescription` for voice follow.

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
| `ThinkARGlassProductLineResolver.resolvedProductLine(...)`, `.isLens(...)` | `glass.productLine == .v1` |
| product line `.aiLens` / `.aiUltra` | `GlassProductLine.v1` / `.v2` |
| `XRGlass`, `XRAIService`, `XRCameraService` and the other `XR*` services | the ThinkARKit call for the feature (tables below) |

## Step 3: Delete what 2.0 removed

These have no 2.0 call. Delete the code that uses them, or rebuild the feature on your own
backend:

| Removed | Use instead |
| --- | --- |
| AI agent: `AIAgentManager`, `AIAgentService`, `AIAgentProtocol`, `WebRTCAgentService`, `LensAgentConnectivity`, `LensAgentSessionCoordinator`, `LensGlassAgentHardwareMuteBridge`, `AIConfig`, the manager's `setAgentSessionActive(_:)` | Your own server: stream `GlassClient.microphone()` to it, show its answers with `GlassClient.teleprompter`, send `GlassClient.takePhoto()` when it asks (the "bring your own backend" article). |
| `DeviceToolHandler` tools: AI photo, brightness, volume, battery | `GlassClient.takePhoto()`, `GlassClient.set(_:)` and `state.battery`. |
| `DeviceToolHandler` video recording and Health buttons | No 2.0 API. Video and health data are not in 2.0. |
| Translation: `TranslationService`, `ThinkARLensSimultaneousGlassEntryNotifier`, `ThinkARLensDialogueTranslationGlassEntryNotifier`, `ThinkARGlassesTranslateLanguageMap` | Your own server, the same way as the AI agent. |
| Firmware download: `FirmwareUpdateManager`, `FirmwareDownloadManager`, `FirmwareAPIService` | Download the file from your server, then `GlassClient.updateFirmware(_:progress:)` (flow 5 below). |
| Wi-Fi setup, live streaming (`ThinkARUltraGlassWifiService`, `LiveStreaming`) | `GlassClient.liveStream`: `checkNetwork(_:)`, `start(on:)`, `stop()`, `statuses`, `show(text:)`, and `GlassLiveStreamView` for the picture. |
| Album sync (`ThinkARGlassAlbumSyncService`, `AlbumSync`) | `GlassClient.album`: `counts()` and `copyToPhone(into:over:onCopied:progress:)`. The glass deletes each file it sends. |
| `DebugLogManager` | `ThinkAROptions.logger` (`ThinkAR.configure(_:)`). |
| `BluetoothAudioDeviceManager`, `ThinkARGlassAudioSessionManager`, `SharedMicCaptureService`, `KeychainHelper`, `EasyNet`, `XRBluetoothExports`, `XRAudioStreamDispatcher`, `MBFFmpeg` | Internals that leaked; no replacement. The glass microphone is `GlassClient.microphone()`. |
| Manager: `setupBatteryListener`, `removeBatteryListener`, `pauseBatteryChecks`, `resumeBatteryChecks`, `clearBatteryInfoCache` | Nothing to manage: `GlassClient.shared.states` carries the battery. |
| Manager: `getDeviceCurrentLanguage`, `getDeviceModelCode` | The app owns the language (`set(.language(id:))`); `state.glass?.model`. |
| Manager: `preferScanBasedAutoConnect`, `macConnectDelay`, `setAutoReconnect(enabled:)`, `autoReconnectEnabled`, `maxReconnectAttempts`, `glassScanMode`, `getDeviceToken(for:)`, `refreshDeviceToken`, `isDeviceStillPaired`, `cleanupOldDevices`, `cleanupUnpairedDevices`, `reconnectWithFallback`, `seedPeripheralTelemetryAfterConnect`, `suppressPhoneVolumeMirrorFromGlassTelemetry` | Nothing: ThinkARKit finds every ThinkAR glass, reconnects on its own and keeps the tokens in its token store. |
| `monocularModeFromScreenLightenSDKValue`, `screenLightenSyncValue`, `clearMonocularModeCache` | `state.settings?.eyes`. |
| `ThinkARGlassScanModeResolver`, `ThinkARGlassProductLineResolver`, `ThinkARGlassUltraModel` | `DiscoveredGlass.model`, `ConnectedGlass.productLine`, `GlassModel`. |
| `DeviceLogDownloader.makeLogSavePath` | ThinkARKit picks the file and returns it. |
| `ultra_*` teleprompter transfer calls (`ultra_syncText`, `ultra_syncContent`, `ultra_syncContentRequest`, ...), `ultra_addTeleprompter*Listener` | `GlassClient.shared.teleprompter.load(_:)`: ThinkARKit runs the Ultra transfer. Events arrive on `teleprompter.events`. `ultra_fetchDisplayArea` is `teleprompter.screenSize()`. |
| `lens_fontIndex(fromAIDesktopFontSize:)`, `signalGlassOpenTeleprompterFromAIAgent`, `ThinkARTeleprompterAgentOpenDefaults` | AI agent only; removed with it. |
| `ThinkARGlassTeleprompterPager.loadAsciiWidthTables(from:)`, `loadDefaultAsciiWidthTables()` | `TeleprompterPages.latinWidths(_:)`. |
| `GlassControlAction.title`, `.isTouchBar` | Label the gesture in your app. |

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
| `FirmwareUpdateState` | `FirmwareUpdateProgress` |
| `ThinkARGlassManager.GlassControlAction` | `GlassControlAction` |
| `ThinkARTeleprompterFontMetrics` | `TeleprompterFont` |
| `ThinkARGlassTeleprompterPager` | `TeleprompterPages` |
| `String.thinkAR_filterCharactersForTeleprompter()` | `TeleprompterPages.displayable(_:)` |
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
| `getCurrentScreenControl`, `setScreenControl` | `state.settings?.isScreenOn`, `set(.screenOn(_:))` |
| `getScreenTimeout`, `setScreenTimeout`, `screenTimeoutOptions`, `screenTimeoutLabel` | `state.settings?.screenOffTimeoutSeconds`, `set(.screenOffTimeout(seconds:))` (format the label in your app) |
| `getCurrentDoNotDisturb`, `setDoNotDisturb` | `state.settings?.doNotDisturb`, `set(.doNotDisturb(_:))` |
| `getCurrentMonocularMode`, `setMonocularMode`, `setBothEyesOn`, `setLeftEyeOnly`, `setRightEyeOnly` | `state.settings?.eyes`, `set(.eyes(_:))` |
| `syncAppLanguage(_:)` | `set(.language(id:))` |
| `requestBrightnessInfo()`, `requestVolumeInfo()`, `requestScreenControlInfo()`, `requestDoNotDisturbInfo()`, `requestMonocularModeInfo()`, `requestDeviceSettingsInfo()` | `refresh()` |
| `getDeviceVersion(completion:)` | `state.glass?.firmwareVersion` |
| `updateFirmware(firmwareFilePath:forced:completion:)`, `downgradeFirmware` | `updateFirmware(_:progress:)` with `FirmwareUpdate` |
| `cancelFirmwareUpdate(completion:)` | cancel the task that awaits `updateFirmware` |
| `getFirmwareUpdateState()` | the `progress` closure |
| `isGlassControlReady`, `sendGlassControlAction(_:completion:)` | `state.link.isUsable`, `perform(_:)` |
| `enterCanvasMode`, `exitCanvasMode`, `clearCanvas`, `drawCanvasText`, `drawCanvasLine`, `drawCanvasBox` | `canvas.enter()`, `.exit()`, `.clear(...)`, `.drawText(...)`, `.drawLine(...)`, `.drawBox(...)` |
| `canvasSize`, `isCanvasReady`, `canvasModeSupportedForConnectedGlass` | `GlassCanvas.width`/`.height`, `canvas.isAvailable` |
| `DeviceLogDownloader.shared.downloadDeviceLogs(...)`, `cancelDeviceLogDownload` | `downloadLogs(_:progress:)`, cancel its task |
| `ThinkARGlassTeleprompter.lens_requestScreenSize`, `lens_requestFontList`, `lens_requestCurrentFont`, `lens_syncFont` | `teleprompter.screenSize()`, `.fonts()`, `.currentFont()`, `.setFont(index:)` |
| `lens_sendText(_:pageIndex:totalPages:)` | `teleprompter.showPage(_:index:of:)`, or the whole session with `teleprompter.startPages(_:size:autoTurn:)` |
| `lens_startSpeech`, `lens_stopSpeech`, `lens_requestSpeechTime` | `teleprompter.start()`, `.stop()`, `.speechTime()` |
| `lens_addFlipListener`, `lens_addStartSpeechListener`, `lens_addStopSpeechListener` | `teleprompter.events` (`.pageFlip`, `.openedOnGlass`, `.closedOnGlass`) |
| `ThinkARGlassTeleprompter.currentRoute()` | `state.glass?.productLine` |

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
| Firmware flash | No battery check | Refused below 50% battery unless the glass is charging. |
| Firmware success | Once the file was sent | Once the glass is seen restarting and coming back. A glass not seen coming back (ThinkARKit gave up reconnecting, Bluetooth went off, or about two and a half minutes passed) throws `GLASS_FIRMWARE_INSTALL_FAILED` (or `BLUETOOTH_DISABLED`, `GLASS_REQUIRES_BLUETOOTH_RESET`). The update may still apply on its next restart: reconnect and read the version. |
| Firmware downgrade | `forced:` forced it | The glass decides. |
| Sign-out | `clearAllStoredDevices()` cleared the list | `clearLocalData()` forgets every glass, token and held script. |
| Glass control actions | V1 only | V1 and Ultra (`perform(_:)`). |
| Device log progress | Bytes | A fraction from 0 to 1; `logTypes` became `GlassLogKind`. |
| Product line (V1 or V2) | From the model name | From what the glass reports. |

## New in 2.0

- `GlassClient.takePhoto()` takes a photo outside an AI session (Ultra-class glasses).
- `ObservableGlass` for SwiftUI, and one `GlassState` stream for everything the glass reports.
- `GlassClient.microphone()`: the glass microphone as a stream of PCM.
- `ThinkAR.configure(_:)`: a logger, your own token store, an ownership check.

## Before and after: the five most common flows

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

### 4. V1 teleprompter pages

Before:

```swift
ThinkARGlassTeleprompter.lens_requestScreenSize { size in
    ThinkARGlassTeleprompter.lens_requestFontList { fonts in
        guard let size, let record = fonts.first,
              let font = ThinkARTeleprompterFontMetrics(glyphMetricsData: record),
              let widths = try? ThinkARGlassTeleprompterPager.loadDefaultAsciiWidthTables()[1] else { return }
        let pages = ThinkARGlassTeleprompterPager.splitPages(text: script, font: font, displaySize: size, asciiWidths: widths)
        ThinkARGlassTeleprompter.lens_startSpeech { _ in
            ThinkARGlassTeleprompter.lens_sendText(pages[0], pageIndex: 0, totalPages: pages.count)
        }
    }
}
ThinkARGlassTeleprompter.lens_addFlipListener(tag: "pages") { direction in
    // 1 next, 0 previous
}
```

After:

```swift
// Sets the page font, lays the script out for the glass, shows page 1,
// starts, and turns the pages the wearer taps for.
let run = try await GlassClient.shared.teleprompter.startPages(script, size: .medium)

for await state in run.states {
    // .showing(page:of:), then .ended
}
// Later: try await run.flip(.next), or try await run.stop()
```

The pieces it is made of (`screenSize()`, `fonts()`, `TeleprompterPages.split`, `start()`,
`showPage(_:index:of:)` and the `.pageFlip` events) stay public for an app that lays pages out
its own way.

On an Ultra, `try await teleprompter.load(TeleprompterScript(text: script))` is all: the
wearer opens the teleprompter on the glass.

### 5. Firmware from a file

Before:

```swift
manager.updateFirmware(firmwareFilePath: path) { ok, message in
    ok ? showDone() : showError(message)
}
```

After:

```swift
var update = try FirmwareUpdate.file(at: URL(fileURLWithPath: path))
update.targetVersion = release.version   // when you know it
do {
    try await GlassClient.shared.updateFirmware(update) { step in
        print(step.phase, step.fraction ?? 0)
    }
    showDone()
} catch {
    showError(error)   // GLASS_FIRMWARE_INSTALL_FAILED: not confirmed, reconnect to check
}
```

With the release's own size and SHA-256 from your server, use
`FirmwareUpdate(fileURL:expectedSHA256:expectedSize:targetVersion:)` instead of
`file(at:)`, so a damaged download is refused before it reaches the glass.
