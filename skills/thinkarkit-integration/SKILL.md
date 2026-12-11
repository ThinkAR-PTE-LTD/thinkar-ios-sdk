---
name: thinkarkit-integration
description: Add ThinkARKit, the SDK for ThinkAR AI Ultra glasses, to an iOS or Android app, or move an app to it from the thinkar-agent-spm 1.x package, from @thinkar/react-native-sdk, or from iOS to Android. Use when the user mentions ThinkAR glasses or ThinkARKit, or the code imports ThinkARKit, ThinkARAgentSPM or com.thinkar.kit.
---

# ThinkARKit integration

ThinkARKit 2.0 connects a phone app to ThinkAR AI Ultra glasses over Bluetooth. iOS and
Android have the same features under the same names: one client, `GlassClient.shared`, one
glass at a time, and one state value that says everything about it.

## Pick the path

| The app | Read, in order |
| --- | --- |
| iOS, new to ThinkARKit | [ios.md](ios.md) |
| Android, new to ThinkARKit | [android.md](android.md) |
| iOS on `thinkar-agent-spm` 1.x | [migrate-from-1x.md](migrate-from-1x.md), then [ios.md](ios.md) |
| React Native on `@thinkar/react-native-sdk` | [migrate-from-react-native.md](migrate-from-react-native.md) |
| Built on ThinkARKit for iOS, now adding Android | [ios-to-android.md](ios-to-android.md), then [android.md](android.md) |

There was no earlier native Android SDK: every native Android app starts from android.md.

## Steps

1. **Install and declare.** Add the package and the platform's declarations from the
   platform file. Done when the app builds with ThinkARKit imported.
2. **Configure once** at launch, before anything touches `GlassClient.shared`.
3. **Connect.** Scan, connect, and follow the state. Gate every feature on `isSupported`.
4. **Add the features the user asked for**, each from its section in the platform file.
5. **Verify** with the checklist below. Done when every box the app's features touch is ticked.

Use only the calls the platform file shows and the public API reference. When the user asks
for something those don't cover, tell them ThinkARKit 2.0 doesn't have it yet.

## The SDK answers, the app renders

ThinkARKit owns the glass's truth; the app reads it and shows it.

- **Support:** read `glass.isSupported`. When it is false, show a notice ("This app works
  with ThinkAR AI Ultra glasses.") in place of the features.
- **Features:** read `glass.capabilities` and show a control only when the glass has it.
  Never decide from the model name, the firmware version, or a list of your own.
- **Link:** render `state.link` as it is. `retrying` is ThinkARKit riding out a drop: keep
  the features on screen and start no timer or reconnect loop of your own.
- **Settings:** show the value from `state.settings`, never the value you just sent. The
  state follows once the glass reports it.
- **Errors:** branch on `error.code`, never on the message text.

## Glass behaviour every feature needs

- **Canvas:** `enter()` first. A double tap on the glass ends canvas mode without telling the
  phone, so call `enter()` again before each drawing session. The surface is 640 × 480,
  origin top left; it keeps only pixels, so redraw everything to change anything.
- **Picture on the display:** when `closesByWearer` is true, the picture stays until the
  wearer double-taps it away. Before sending, check `pictureMayShow()`; if true, ask the
  wearer to double-tap first. Call `markClosed()` once they say it is gone.
- **Photo translation:** the glass drives. Answer each `photoReceived` with `send` for its
  shot id, from the app's own translation server; ThinkARKit has none.
- **Album:** the glass deletes each file once it has sent it, so the files `copyToPhone`
  saves are the only copies. Showing or hiding the Camera app on the glass menu restarts the
  glass.
- **Live stream to a server:** `liveStream.frames` is H.264 and `liveStream.audio` is PCM;
  the app sends them on to its own server. ThinkARKit has none, so add no encoder and no
  networking to it. Reading `audio` needs the record permission.
- **No glass:** most calls throw `operationNotPermittedInState` when no glass is connected;
  tell that apart from "not now" by checking `state.glass`. Only `takePhoto()` throws
  `glassNotConnected`.
- **Sign-out:** call `clearLocalData()`, so the next user starts with no stored glass.

## Verify it works

- [ ] The app builds with ThinkARKit.
- [ ] iOS: `Info.plist` has the four usage keys and the `bluetooth-central` background mode. Android: the app asks for the Bluetooth
      permissions before the first scan.
- [ ] On a phone (Bluetooth needs real hardware), a scan finds the glass.
- [ ] Connect succeeds after the wearer taps the glass; the link reads `linked`.
- [ ] `isSupported` is true and the features show. The `false` branch shows the notice (read
      the code if no such glass is at hand).
- [ ] Draw a box on the canvas and see it on the lens. Double-tap the glass, draw again, and
      see it again.

## More

The full docs are at https://docs.thinkar.com, with an index for agents at
https://docs.thinkar.com/llms.txt and every page in one file at
https://docs.thinkar.com/llms-full.txt.
