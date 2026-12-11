# ThinkARKit

The iOS SDK for ThinkAR AI Ultra glasses. Connect over Bluetooth, follow the link and the
battery, read and change the glass's settings, draw text and shapes on the display, show a picture, take photos, record videos on
the glass and stream live video from the glass camera.

ThinkARKit only talks to the glasses. It has no server code: no web requests, no API
address, no key. Features that need a server (an AI assistant, translation) are yours to
build on your own backend, with ThinkARKit doing the glass side.

## Requirements

- iOS 16.4 or later (`ObservableGlass`, the SwiftUI model, needs iOS 17)
- Xcode 27.2 or later (the release is built with it), Swift 6

## Install

Swift Package Manager, in Xcode: File > Add Package Dependencies, then:

```
https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk
```

with the rule "Up to Next Major Version" from `2.0.5`, and add the `ThinkARKit` product to
your app target. Or in
`Package.swift`:

```swift
.package(url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk", from: "2.0.5")
```

## Declare what your app uses

Add these to your app's `Info.plist`:

| Key | Why |
| --- | --- |
| `NSBluetoothAlwaysUsageDescription` | Every glass call goes over Bluetooth; iOS ends an app that uses it without the key. |
| `NSMicrophoneUsageDescription` | The ThinkARKit binary links the microphone and Speech frameworks, so App Store checks ask for this key even when your app never uses the glass microphone. The live stream's `audio` asks for this permission: it is the wearer's voice. |
| `NSSpeechRecognitionUsageDescription` | The same: the binary links Speech, so App Store checks ask for it even when your app never uses speech. |
| `NSLocalNetworkUsageDescription` | The live stream and the album copy reach the glass over local Wi-Fi; iOS asks the user the first time. |
| `UIBackgroundModes` with `bluetooth-central` | Keeps the link to the glass while your app is in the background; without it iOS suspends the app soon after it leaves the screen, and the link drops. With it, ThinkARKit also turns on Bluetooth state restoration. In Xcode: Background Modes > Uses Bluetooth LE accessories. |

Write the microphone and speech texts in your own words; iOS shows them only if a feature asks
for the permission (today, only reading the live stream's `audio`).

ThinkARKit ships a privacy manifest (`PrivacyInfo.xcprivacy`) for the system APIs it uses.
It tracks nothing and collects no data.

## Quick start

```swift
import ThinkARKit

// Once at launch, before anything uses GlassClient.shared (optional).
try ThinkAR.configure(ThinkAROptions(logger: ThinkARPrintLogger()))

let client = GlassClient.shared
for try await nearby in client.scan() {
    guard let glass = nearby.first(where: \.isConnectable) else { continue }
    let connected = try await client.connect(to: glass.id)
    print("Connected to \(connected.name)")
    break
}

try await client.canvas.enter()
try await client.canvas.drawText("Hello", x: 60, y: 200)
for await state in client.states {
    print(state.link, state.battery?.percent ?? 0)
}
```

SwiftUI apps can use `ObservableGlass` instead of the stream. `Examples/ThinkARSample/` in this repository is
a small SwiftUI app that uses each feature, on this package; copy from it.

## Documentation

Each release has the documentation as a DocC archive (`ThinkARKit.doccarchive.zip`): unzip
it and open it in Xcode. It covers getting started, configuring, connecting, streams and concurrency, errors,
building server features on your own backend, and the migration from 1.x.

## For coding agents

`skills/thinkarkit-integration/` in this repository is a skill that teaches a coding agent to
add ThinkARKit to an app, or move an app to it. Copy the folder into your agent's skills
folder (for Claude Code, `.claude/skills/`), or point the agent at its `SKILL.md`.

## Moving from `thinkar-agent-spm` 1.x

Change the package address and version as above, add the `ThinkARKit` product and replace
the 1.x calls: there is no compatibility layer. The AI agent, translation and firmware
download are removed, and some 1.x features are not in 2.0 yet. [MIGRATION.md](MIGRATION.md) lists every 1.x call and what replaces
it, with before-and-after code.

## Licences

ThinkARKit includes [Opus](https://opus-codec.org) (BSD licence) to decode glass audio.
