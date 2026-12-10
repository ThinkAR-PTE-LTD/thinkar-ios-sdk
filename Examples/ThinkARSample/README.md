# ThinkARSample

A small SwiftUI app on ThinkARKit's public API, for the AI Ultra: scan and connect, the link
state and battery, settings, canvas drawing, a picture on the glass, photos and videos, and live video. It uses the
ThinkARKit in this repository at this tag, the same binary your app gets.

## Run it

1. Open `ThinkARSample.xcodeproj` in Xcode 16 or later.
2. Pick your team under Signing & Capabilities, and change the bundle id if Xcode asks.
3. Run it on an iPhone (iOS 17 or later). Bluetooth needs a real phone; the simulator has
   none.
4. Put your glasses in pairing mode and tap Scan.

The project is generated with XcodeGen from `project.yml`; either file works on its own.
