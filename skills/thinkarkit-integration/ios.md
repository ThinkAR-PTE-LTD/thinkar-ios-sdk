# ThinkARKit on iOS

Every call that talks to the glass is `async` and throws a `ThinkARError`.

## Requirements

- iOS 16.4 or later. `ObservableGlass`, the SwiftUI model, needs iOS 17.
- Xcode 27.2 or later, Swift 6.
- ThinkAR AI Ultra glasses, and a real iPhone: Bluetooth doesn't work in the Simulator.

## Install

Swift Package Manager. In Xcode: **File > Add Package Dependencies**, enter
`https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk`, pick **Up to Next Major Version** from
`2.0.5`, and add the `ThinkARKit` product to the app target. Or in `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk", from: "2.0.5"),
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "ThinkARKit", package: "thinkar-ios-sdk"),
    ]),
]
```

Then `import ThinkARKit` where the app uses it.

## Info.plist: every key

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Connects to your ThinkAR glasses.</string>
<key>NSLocalNetworkUsageDescription</key>
<string>Reaches your ThinkAR glasses over Wi-Fi for live video and photos.</string>
<key>NSMicrophoneUsageDescription</key>
<string>Asked for only if a feature needs it.</string>
<key>NSSpeechRecognitionUsageDescription</key>
<string>Asked for only if a feature needs it.</string>
<key>UIBackgroundModes</key>
<array>
  <string>bluetooth-central</string>
</array>
```

- `NSBluetoothAlwaysUsageDescription`: every glass call goes over Bluetooth, and iOS ends an
  app that uses Bluetooth without it.
- `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription`: the binary links
  Apple's audio and Speech frameworks, so App Store checks ask for both keys. Only the live
  stream's `audio` asks for the record permission (it is the wearer's voice). Let the
  developer word them.
- `NSLocalNetworkUsageDescription`: the live stream and the album copy reach the glass over
  local Wi-Fi, and iOS asks the user the first time.
- `UIBackgroundModes` with `bluetooth-central` (Xcode: Background Modes > Uses Bluetooth LE
  accessories): without it iOS suspends the app soon after it leaves the screen and the link
  drops. With it, ThinkARKit also turns on Bluetooth state restoration. Don't add `audio`.

ThinkARKit ships its own privacy manifest; the app adds nothing for it.

## Configure once

`ThinkAR.configure` is optional and runs once, before anything uses `GlassClient.shared`. A
second call throws. In SwiftUI, put `ObservableGlass` in the environment and follow it:

```swift
import SwiftUI
import ThinkARKit

@main
struct MyApp: App {
    @State private var glass: ObservableGlass

    init() {
        // Once, before anything uses GlassClient.shared. Optional.
        try? ThinkAR.configure(ThinkAROptions(logger: ThinkARPrintLogger()))
        _glass = State(initialValue: ObservableGlass())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(glass)
                .task { await glass.follow() }
        }
    }
}
```

Options: `logger` (default: nothing logged), `tokenStore` (default: the Keychain), and
`ownershipCheck`, which asks the app's backend whether a glass still belongs to this user
before ThinkARKit re-pairs it on its own (default: it never re-pairs on its own).

```swift
try ThinkAR.configure(ThinkAROptions(
    logger: ThinkARPrintLogger(includeDebug: false),
    tokenStore: nil, // nil keeps pairing tokens in the Keychain
    ownershipCheck: { glassID in await myBackend.ownsGlass(glassID) }
))
```

A logger of the app's own is called from any thread. Debug lines can name glasses, so keep
them out of production logs.

```swift
struct AppLogger: ThinkARLogger {
    var minimumLevel: ThinkARLogLevel { .warning }

    func log(_ level: ThinkARLogLevel, _ message: String) {
        os_log("%{public}@", message)
    }
}
```

## Connect

`scan()` yields the glasses found so far, each time the list changes. Leaving the loop stops
the scan.

```swift
let client = GlassClient.shared

for try await nearby in client.scan() {
    guard let found = nearby.first(where: \.isConnectable) else { continue }
    let glass = try await client.connect(to: found.id)
    print("Connected to \(glass.name), firmware \(glass.firmwareVersion)")
    break // leaving the loop stops the scan
}
```

The first `connect` binds the glass to the `userID` passed (default 0) and the wearer
confirms with a tap on the glass; later connects reuse the pairing. Cancelling the task stops
the attempt. The scan throws `bluetoothDisabled` or `bluetoothPermissionDenied`.

`connectAttended(to:userID:lookup:)` asks the app's backend who owns a glass before
connecting; use it when the app's backend tracks glass ownership.

## Supported glass

```swift
guard let glass = GlassClient.shared.state.glass else { return }
if glass.isSupported {
    showFeatures(for: glass)
} else {
    showNotice("This app works with ThinkAR AI Ultra glasses.")
}
```

`capabilities` is empty on a glass this release doesn't support.

## Follow the state

`state` is the value now; `states` streams every change.

```swift
for await state in GlassClient.shared.states {
    switch state.link {
    case .idle: render("Not connected", action: "Connect")
    case .connecting: render("Connecting…")
    case .linked, .retrying: render(state.glass?.name ?? "Glasses", battery: state.battery?.percent)
    case .needsAttention: render("Can't reach the glasses", action: "Reconnect")
    @unknown default: render("Working…")
    }
}
```

In SwiftUI, read the environment's `ObservableGlass`. `isUsable` is true while the link is
`linked` or `retrying`.

```swift
struct StatusView: View {
    @Environment(ObservableGlass.self) private var glass

    var body: some View {
        Text(glass.state.link.isUsable ? "Connected" : "Not connected")
    }
}
```

After a drop ThinkARKit reconnects on its own. When it gives up, the link is `idle`, the
glass stays in the state, and `lastError` says why: offer a reconnect.

```swift
// Why the glass went away, until the next attempt starts.
if let error = GlassClient.shared.state.lastError {
    show(error.message, canRetry: error.isRecoverable)
}
```

## Reconnect, disconnect, forget

```swift
let client = GlassClient.shared

let glass = try await client.reconnect()       // the glass this phone used last
let saved = try await client.storedGlasses()   // every glass it knows, newest first

try await client.disconnect()                  // let go; the glass stays bound
try await client.forgetGlass(saved[0].id)      // forget one glass on this phone
try await client.unbind(glass.id)              // unbind it, and forget it
try await client.clearLocalData()              // sign-out: forget every glass
```

After `unbind`, tell the user to forget the glass in Settings > Bluetooth too; iOS has no
call for that. Call `disconnect()` before `clearLocalData()` if the glass should let go.

## Battery and settings

The state holds the last report, so reading is instant; it is nil until the glass first
reports.

```swift
let client = GlassClient.shared

// The last report, at once; nil until the glass first reports.
if let battery = client.state.battery {
    print("\(battery.percent)%", battery.isCharging ? "charging" : "", battery.isLow ? "low" : "")
}

// Ask the glass now.
let battery = try await client.battery()
```

```swift
let client = GlassClient.shared
try await client.refresh() // ask again; the answer arrives in state

if let settings = client.state.settings {
    print("Brightness \(settings.brightness), volume \(settings.volume)")
}

try await client.set(.brightness(60))
try await client.set(.volume(40))

// Only the settings this glass has.
let has = client.state.glass?.capabilities ?? []
if has.contains(.autoBrightness) {
    try await client.set(.autoBrightness(true))
}
```

| Setting | Call | Needs capability |
| --- | --- | --- |
| Brightness, 0 to 100 | `.brightness(_:)` | |
| Volume, 0 to 100 | `.volume(_:)` | |
| Automatic brightness | `.autoBrightness(_:)` | `.autoBrightness` |
| Name | `.name(_:)` | `.rename` |
| Eyes: `.both`, `.left`, `.right` | `.eyes(_:)` | `.monocular` |
| Screen off after (0 keeps it on) | `.screenOffTimeout(seconds:)` | `.screenOffTimeout` |
| Raise to wake | `.raiseToWake(_:)` | `.raiseToWake` |
| Sleep when looking down | `.headDownSleep(_:)` | `.headDownSleep` |
| Brighten when worn | `.brightenOnWear(_:)` | `.brightenOnWear` |
| Pause audio when taken off | `.smartPlay(_:)` | `.smartPlay` |
| Text messages, app notifications on the glass | `.smsRelay(_:)`, `.appNotificationRelay(_:)` | `.notificationRelay` |

## Canvas

`canvas.enter()` opens a blank 640 × 480 surface (`GlassCanvas.width`, `.height`). Text is
one 24 px font, a new line every 30 px, no word wrap. Boxes are outlines. Values outside 0 to
32767, or a path with fewer than two points, throw `invalidArgument`.

```swift
let canvas = GlassClient.shared.canvas
try await canvas.enter()
try await canvas.drawBox(x: 220, y: 150, width: 200, height: 90, lineWidth: 4)
try await canvas.drawText("Booth 4B", x: 240, y: 180)
try await canvas.drawLine(x1: 320, y1: 260, x2: 320, y2: 340, lineWidth: 4)
try await canvas.drawPath([
    GlassCanvas.Point(x: 200, y: 400),
    GlassCanvas.Point(x: 320, y: 360),
    GlassCanvas.Point(x: 440, y: 400),
], lineWidth: 3)
```

`show` clears the canvas, then draws a list in order, paced so the glass drops nothing. A
newer `show` replaces one still drawing. Prefer it for anything that redraws.

```swift
let canvas = GlassClient.shared.canvas
try await canvas.enter()

// Clears the canvas, then draws every item in order.
try await canvas.show([
    .box(x: 220, y: 150, width: 200, height: 90, lineWidth: 4),
    .text("Booth 4B", x: 240, y: 180),
    .line(x1: 320, y1: 260, x2: 320, y2: 340, lineWidth: 4),
    .path([GlassCanvas.Point(x: 295, y: 315), GlassCanvas.Point(x: 320, y: 340), GlassCanvas.Point(x: 345, y: 315)], lineWidth: 4),
])
```

`canvas.isAvailable` says a glass that can have canvas mode is linked. `enter()` throws
`operationNotSupportedByDevice` when the glass lacks the canvas firmware. `clear()` blanks
the surface; `exit()` closes canvas mode.

## Picture on the display

`display.show` takes a `CGImage`, fits it to 640 × 480 in 256 greys (black is see-through),
and returns once the glass has all of it.

```swift
func showOnGlass(_ picture: CGImage) async throws {
    let display = GlassClient.shared.display
    // The last picture stays until the wearer double-taps it away.
    if display.closesByWearer, await display.pictureMayShow() {
        throw PictureStillShowing()
    }
    try await display.show(picture) // returns once the glass has the whole picture
}

// Once the wearer says they closed it:
await GlassClient.shared.display.markClosed()
```

`pictureMayShow()` outlasts the screen that sent the picture, so any screen can read it; read
it after a failed send too. A picture sent while one still shows garbles the display.

## Photo and video

`takePhoto()` returns JPEG data to the phone.

```swift
let jpeg = try await GlassClient.shared.takePhoto()
let photo = UIImage(data: jpeg)
```

A glass with the `.camera` capability also records videos and photos it keeps itself; these
don't come back to the phone. A video stops at its length or when the wearer taps; the phone
can't stop it. Read `videoLength()` again each time the glass links.

```swift
let client = GlassClient.shared
guard client.state.glass?.capabilities.contains(.camera) == true else { return }

try await client.camera.setVideoLength(seconds: 30) // up to GlassCamera.longestVideo
try await client.camera.startVideo() // stops at its length, or when the wearer taps
try await client.camera.savePhoto()  // a photo the glass keeps
```

The Camera app on the glass menu lets the wearer take photos and videos from the glass.
Changing it **restarts the glass** (the link drops and comes back): call it once, from a
settings screen. `savePhoto()` needs it on: a new glass has it off, and then `savePhoto()`
sends nothing and throws `glassCameraNotOnMenu` (the glass would open photo translation
instead). `startVideo()` works either way.

```swift
let camera = GlassClient.shared.camera
if try await !camera.isOnGlassMenu() {
    try await camera.showOnGlassMenu(true)
}
```

A glass with `.album` copies what it saved (from `savePhoto()`, `startVideo()` or the wearer)
to the phone over Wi-Fi: the glass joins a 2.4 GHz network the phone is on too, and the
phone fetches the files. **The glass deletes each file once it has sent it**, so the files
in the folder you pass are the only copies. `onCopied` and `progress` run on the main actor.
Cancel the `Task` to stop: it returns what was copied so far with `stop == .cancelled`. A
copy that ends early returns with the reason in `stop`; it throws only when it cannot start.
No copy during a live stream.

```swift
func copyAlbum(into folder: URL, password: String) async throws {
    let album = GlassClient.shared.album
    let counts = try await album.counts() // photos, videos; countUpdates follows them
    print(counts.photos, counts.videos)
    let result = try await album.copyToPhone(
        into: folder,
        over: GlassWifiNetwork(name: "Studio", password: password),
        onCopied: { file in print("Saved", file.file) },
        progress: { step in print(step.done, "of", step.total) }
    )
    print("Copied", result.files.count, "of", result.total)
    if let stop = result.stop { print("Stopped early:", stop) }
}
```

## Live stream

The glass joins a **2.4 GHz** Wi-Fi network and the phone, on the same network, takes the
video. ThinkARKit keeps the network name and password in memory only. A stream keeps running
when the user leaves the screen.

```swift
func goLive(password: String) async throws {
    let live = GlassClient.shared.liveStream
    let network = GlassWifiNetwork(name: "Studio", password: password)

    try await live.checkNetwork(network) // optional; up to 30 seconds
    try await live.start(on: network)

    for await status in live.statuses where status.phase == .streaming {
        try await live.show(text: "You're live")
        break
    }
}

// The picture: a UIView. In SwiftUI, wrap it in a UIViewRepresentable.
let picture = GlassLiveStreamView(frame: .zero)
```

Phases: `idle`, `joiningNetwork`, `connecting`, `startingCamera`, `streaming`, `recovering`,
`stopping`, `failed` (the status has `errorCode` and `errorMessage`). `checkNetwork` throws
`glassWifiJoinFailed` or `glassWifiTimedOut`. `show(text:)` works only while `streaming`.

```swift
let live = GlassClient.shared.liveStream
try await live.stop()

if let last = live.status.lastStream {
    print("Streamed \(last.streamed), ended by \(last.endedBy)") // phone, glass or failure
}

// Let the wearer start a stream from the glass menu, on this network.
try await live.showOnGlassMenu(true)
try await live.setNetworkForGlassStart(GlassWifiNetwork(name: "Studio", password: password))
```

The network for a glass-started stream is in memory only: set it again after each launch.

### Send the stream to the app's own server

ThinkARKit sends nothing to any server: the app reads the stream and sends it on with the
streaming library the developer picks (RTMP, WebRTC…). Add no encoder: `frames` is already
H.264.

```swift
// Each video frame: H.264 (Annex-B), ready for an RTMP or WebRTC library.
func sendVideo() async {
    for await frame in GlassClient.shared.liveStream.frames {
        // Start each new connection at a keyframe: it carries the SPS and PPS.
        print(frame.data.count, "bytes at", frame.timestamp, frame.isKeyframe ? "(keyframe)" : "")
    }
}

// The sound: 16-bit PCM. Ask for the NSMicrophoneUsageDescription permission first.
func sendAudio() async throws {
    print(GlassLiveStreamAudio.sampleRate, "Hz,", GlassLiveStreamAudio.channelCount, "channel")
    for try await chunk in GlassClient.shared.liveStream.audio {
        print(chunk.pcm.count, "bytes of PCM")
    }
}
```

- `frames`: Annex-B, a keyframe carries its SPS and PPS, no B-frames; `timestamp` is the
  glass's clock (for spacing frames, not the time of day).
- `audio`: 16 kHz, mono, signed 16-bit little-endian. Without the record permission it throws
  `glassAiAgentAudioPermissionDenied`.
- Both come only while the phase is `streaming`, view or no view, and stay open between
  streams: cancel the task to stop. A slow reader loses the oldest values, never slows the
  view; after a gap, wait for a keyframe.

## Photo translation

Check `.photoTranslation` in `capabilities`. The wearer opens the glass's Photo Translation
window and takes a photo; ThinkARKit hands the app the photo, the app reads and translates
the text with **its own server**, and sends the lines back. ThinkARKit has no translator.

```swift
func answerPhotos() async {
    let translation = GlassClient.shared.photoTranslation
    translation.setStatusTexts(GlassPhotoTranslationTexts(pending: "Translating…", failed: "Couldn't translate"))

    for await event in translation.events {
        guard case .photoReceived(let photo) = event else { continue }
        do {
            // Your server reads the text in the JPEG and translates each line.
            let lines = try await translateOnYourServer(photo.jpeg)
            try await translation.send(lines, forShot: photo.shotID)
        } catch {
            print(error)
        }
    }
}
```

Events: `windowOpened`, `windowClosed`, `photoReceived` (shot id, JPEG, width, height).
`send` takes 1 to `GlassPhotoTranslation.maxLines` (20) `GlassTranslatedLine`s and throws
`invalidArgument` otherwise; for a photo with no text, send one line saying so. The glass shows
the pending line as a photo arrives and the failed line after 20 seconds with no answer.
Lines for an older shot, or after the window closed, are dropped without an error; with no
glass connected, `send` throws `glassNotConnected`, so catch it inside the loop. The status
texts are English until set, need no glass, and last until the app quits.

## Errors

A `ThinkARError` has `code`, `message` (for logs and support; it can change between
releases) and `isRecoverable`. The code list grows: always keep a default case.

```swift
do {
    try await GlassClient.shared.canvas.enter()
} catch let error as ThinkARError {
    switch error.code {
    case .operationNotPermittedInState where GlassClient.shared.state.glass == nil:
        showConnectPrompt()
    case .operationNotSupportedByDevice:
        hideCanvas()
    default:
        show(error.message)
    }
} catch is CancellationError {
    // The task was cancelled: nothing to show.
}
```

| Code | Means |
| --- | --- |
| `bluetoothDisabled` | Bluetooth is off. |
| `bluetoothPermissionDenied` | The app may not use Bluetooth: send the user to Settings. |
| `deviceNotFound` | The glass wasn't found nearby. |
| `glassNotConnected` | `takePhoto()` with no glass. |
| `operationNotSupportedByDevice` | The glass has no such feature. |
| `glassCameraNotOnMenu` | `camera.savePhoto()` with the Camera app off the glass menu: `camera.showOnGlassMenu(true)` turns it on (the glass restarts). |
| `glassRequiresBluetoothReset` | The pairing is stuck: the user forgets the glass in Settings > Bluetooth and connects again. |
| `operationNotPermittedInState` | Not now: no glass, a picture still showing, or `configure` called twice. |
| `invalidArgument` | A value is out of range. |
