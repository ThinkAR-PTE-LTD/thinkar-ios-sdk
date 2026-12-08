# ThinkARKit

The iOS SDK for ThinkAR glasses. Connect over Bluetooth, read and change the glass's
settings, show text on the teleprompter, take photos, stream the glass microphone, update
the firmware from a file and read the device logs.

ThinkARKit only talks to the glasses. It has no server code: no web requests, no API
address, no key. Features that need a server (an AI assistant, translation, firmware
downloads) are yours to build on your own backend, with ThinkARKit doing the glass side.

## Requirements

- iOS 16.4 or later (`ObservableGlass`, the SwiftUI model, needs iOS 17)
- Xcode 27.2 or later (the release is built with it), Swift 6

## Install

Swift Package Manager, in Xcode: File > Add Package Dependencies, then:

```
https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk
```

with the rule "Up to Next Major Version" from `2.0.0`, and add the `ThinkARKit` product to
your app target. Or in
`Package.swift`:

```swift
.package(url: "https://github.com/ThinkAR-PTE-LTD/thinkar-ios-sdk", from: "2.0.0")
```

## Declare what your app uses

Add these to your app's `Info.plist`, or iOS ends the app when the feature is used:

| Key | When |
| --- | --- |
| `NSBluetoothAlwaysUsageDescription` | Always: every glass call goes over Bluetooth. |
| `NSMicrophoneUsageDescription` | The glass microphone (`GlassClient.microphone()`) and the teleprompter's voice follow. |
| `NSSpeechRecognitionUsageDescription` | The teleprompter's voice follow (Ultra). |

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

try await client.set(.brightness(60))
for await state in client.states {
    print(state.link, state.battery?.percent ?? 0)
}
```

SwiftUI apps can use `ObservableGlass` instead of the stream. `Examples/ThinkARSample/` in this repository is
a small SwiftUI app that uses each feature, on this package; copy from it.

## Documentation

Each release has the documentation as a DocC archive (`ThinkARKit.doccarchive.zip`): unzip
it and open it in Xcode. It covers getting started, configuring, connecting, streams and concurrency, errors, firmware
updates, building server features on your own backend, and the migration from 1.x.

## Moving from `thinkar-agent-spm` 1.x

Change the package address and version as above, add the `ThinkARKit` product and replace
the 1.x calls: there is no compatibility layer. The AI agent, translation and firmware
download are removed. [MIGRATION.md](MIGRATION.md) lists every 1.x call and what replaces
it, with before-and-after code.

## Licences

ThinkARKit includes [Opus](https://opus-codec.org) (BSD licence) to decode the glass
microphone.
