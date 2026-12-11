# Changelog

ThinkARKit follows [semantic versioning](https://semver.org): a patch release only fixes, a
minor release adds and deprecates (a deprecated call keeps working and its warning names the
new one), and only a major release removes. Each release lists what changed for an app.

## 2.0.2

Fixes from testing 2.0.1 on the AI Ultra glasses, with no AI agent running.

- `GlassClient.takePhoto()` works on its own. It failed at once unless the React Native
  SDK's AI agent was running, because only the agent connected the part that receives the
  photo. ThinkARKit now does it itself on every connect, which also lets Photo Translation
  receive photos with no agent. The photo also comes about 5 seconds sooner: the glass runs the
  camera only once told the command is done, and ThinkARKit now tells it.
- `GlassCamera.savePhoto()` sends what the ThinkAR app sends for "take a photo". The command
  it used fired whichever tab the glass's camera screen was on, so after a video it started
  another video.
- A volume change from `set(.volume(_:))` shows its widget at once, as brightness does, rather
  than about 5 seconds later.
- The volume and brightness widgets close by themselves about 3 seconds after a change. The
  glass never closes them on its own. A widget is left alone once the glass has moved to
  another screen, or another card has gone up over it.

## 2.0.1

Version 2.0.0 was published and withdrawn before anyone used it; its tag can't be reused,
so the first release is 2.0.1.

The first release of ThinkARKit, the successor of `thinkar-agent-spm` 1.x, for the AI Ultra
glasses. Moving from 1.x: [MIGRATION.md](MIGRATION.md).

- **ThinkARKit**, the new API: `ThinkAR.configure` (a logger, your own token store, an
  ownership check), then `GlassClient.shared` for scan, connect, auto-reconnect, one link
  state, the battery, stored glasses and sign-out (`clearLocalData`), and the glass's
  settings: `state.settings` holds them, and `set(_:)` changes one (brightness, automatic
  brightness, volume, the name, text and app notifications, the eyes the display shows on,
  screen-off time, raise to wake, sleep when looking down, brighten when worn, and pause
  audio when taken off). `connectAttended` asks
  your ownership server before it connects. `ObservableGlass` for SwiftUI (iOS 17).
- `ConnectedGlass.capabilities`: what the connected glass can do, by its model and firmware,
  so an app shows only the features and settings that glass has.
  `ConnectedGlass.isSupported` says whether this release supports the glass (AI Ultra
  glasses); on any other glass the capabilities are empty.
- Canvas mode (`GlassClient.canvas`) on the glass's canvas firmware: text, lines, boxes and
  pen strokes, and `show` to redraw a whole drawing, paced so the glass drops none.
- Pictures on the display (`GlassClient.display.show`): ThinkARKit shrinks a picture bigger
  than 640 x 480 to fit, turns it into 256 greys and sends it. The wearer closes it with a
  double tap and the glass never says so, so after a picture shows, the next `show` is
  refused until the app calls `display.markClosed()`; `display.pictureMayShow()` says whether
  that is so. Check `GlassCapability.displayImage`.
- Photos: `GlassClient.takePhoto()` returns a JPEG from the glass camera. Check
  `GlassCapability.photo`.
- The camera (`GlassClient.camera`): start a video, take a photo the glass keeps, and read
  and set the video length (1 to 180 s, keeping the glass's other camera settings). The phone
  cannot stop a video; it stops at its length or on a tap. Check `GlassCapability.camera`.
- Live video from the glass camera over Wi-Fi (`GlassClient.liveStream`): check the glass can
  join a network, start and stop a stream, follow its status (phase, frames a second, size,
  time, why it failed), show a line of text on the glass while it streams, let the wearer
  start one from the glass, and put the Livestream app on the glass menu (no restart).
  `GlassLiveStreamView` shows the picture. Check `GlassCapability.liveStream`.
- The 1.x API (`ThinkARGlassManager`, its delegate, `lens_*`, ...) is replaced, with no
  compatibility layer: MIGRATION.md maps each 1.x call to ThinkARKit.
- Removed: everything that needed a server (AI agent, translation, firmware download).
- A signed XCFramework for device and simulator, with its privacy manifest. iOS 16.4 or
  later.
