# Changelog

ThinkARKit follows [semantic versioning](https://semver.org): a patch release only fixes, a
minor release adds and deprecates (a deprecated call keeps working and its warning names the
new one), and only a major release removes. Each release lists what changed for an app.

## 2.0.5

Fixes from QA of the 2.0.4 sample apps. One error code is added; nothing is changed or removed,
so an app on 2.0.4 updates with no code changes.

- "Save a photo" on the AI Ultra now checks the glass's Camera app switch first. With the
  Camera app off the glass menu (the factory setting), the glass does not take a photo for
  this call: it opens Photo translation instead. `camera.savePhoto()` now sends nothing in that
  case and throws the new `GLASS_CAMERA_NOT_ON_MENU` error; turn the switch on with
  `camera.showOnGlassMenu(true)` (the glass restarts). Starting a video is not affected.
- While connected, the session tells the glass whether the phone is online, once a connect
  finishes and again when that changes. When the phone is offline the glass shows its
  no-network screen.
- On the AI Ultra, a brightness or volume change from the app shows its card on the glass and
  the card closes after 3 s. 2.0.4 listened for the glass's "on the AI home" signal earlier,
  but the glass sends it before iOS can hear it; the network status above makes the glass
  send it again. A 28/0 or 28/22 frame without its value is now ignored rather than read as
  leaving the AI home.

## 2.0.4

Fixes from QA of the sample apps. Nothing is added, changed or removed in the public API, so an
app on 2.0.3 updates with no code changes.

- "Save a photo" no longer opens the glass's Photo translation window. The glass sends the
  saved photo to the phone, and photo translation took it as its own and showed "Couldn't
  translate this photo". A photo that arrives while a save is in progress now goes to no one.
- On the AI Ultra, a brightness or volume change from the app shows its card on the glass
  again, and the card closes after 3 s. The session could miss the glass's "on the AI home"
  signal at connect; it now listens from the start of the link.
- On the AI Ultra, `GlassCapability.smartPlay` is held back on iOS, and setting
  `.smartPlay` throws `operationNotSupportedByDevice`. The glass pauses music over
  Bluetooth by itself when taken off, and that does not work with an iPhone.
- Docs: an app that keeps the link in the background declares the `bluetooth-central`
  background mode, and the live stream and album need `NSLocalNetworkUsageDescription`. The
  live stream docs say that the glass shows a stream, and text sent with `show`, only on its
  Livestream page, which the wearer opens on the glass.

## 2.0.3

New calls for partner apps: photo translation, the glass album and the Camera menu switch, and
the live stream's video and sound. Nothing is changed or removed, so an app on 2.0.2 updates
with no code changes.

- Photo translation is public: `GlassClient.photoTranslation`, checked with
  `GlassCapability.photoTranslation`. The wearer takes a photo in the glass's Photo
  Translation window; `events` hands the app each photo (`photoReceived`, with its shot id,
  JPEG and size) and says when the window opens and closes. The app translates the photo with
  its own server and answers with `send(_:forShot:)`, up to 20 `GlassTranslatedLine`s.
  `setStatusTexts(_:)` sets the pending and failed lines the glass shows by itself; they are
  English until set.
- The glass album is public: `GlassClient.album`, checked with `GlassCapability.album`.
  `counts()` and `countUpdates` say how many photos and videos the glass saved (with
  `camera.savePhoto()` and `startVideo()`, or by the wearer).
  `copyToPhone(into:over:onCopied:progress:)` copies them to the phone over Wi-Fi and returns
  a `GlassAlbumCopyResult`; the glass deletes each file once it has sent it. `onCopied` and
  `progress` run on the main actor. Cancel the task to stop: it returns what was copied so far.
- `camera.isOnGlassMenu()` and `camera.showOnGlassMenu(_:)` are public: they show or hide the
  glass's Camera app. Changing it restarts the glass.
- The live stream hands the app its video and sound, to send on to the app's own server:
  `liveStream.frames` is each H.264 frame as the glass sends it (`GlassLiveStreamFrame`:
  Annex-B `data`, `timestamp`, `isKeyframe`), and `liveStream.audio` is the glass's sound as
  16 kHz mono 16-bit PCM (`GlassLiveStreamAudio`). Both come only while a stream runs, and a
  listener that falls behind loses the oldest. `audio` needs the app's
  `NSMicrophoneUsageDescription` permission. ThinkARKit itself still sends nothing to any
  server.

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
