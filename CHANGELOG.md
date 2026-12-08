# Changelog

ThinkARKit follows [semantic versioning](https://semver.org): a patch release only fixes, a
minor release adds and deprecates (a deprecated call keeps working and its warning names the
new one), and only a major release removes. Each release lists what changed for an app.

## 2.0.0

The first release of ThinkARKit, the successor of `thinkar-agent-spm` 1.x. Moving from 1.x:
[MIGRATION.md](MIGRATION.md).

- **ThinkARKit**, the new API: `ThinkAR.configure`, then `GlassClient.shared` for scan,
  connect, auto-reconnect, one link state, battery and settings (including the V1 touch and
  button sounds), the teleprompter
  (including `startPages` for a V1 page session, which can turn the pages on its own with
  `autoTurn`), navigation, contacts, photos and
  screenshots, firmware updates and device logs from files, and the glass microphone as a
  stream. `ObservableGlass` for SwiftUI (iOS 17).
- Teleprompter voice follow on the Ultra (`TeleprompterScript.Mode.voice`): ThinkARKit listens
  on the glass microphone and scrolls the script to where the wearer is reading, the same as
  Android.
- `ConnectedGlass.capabilities`: what the connected glass can do, by its model and firmware,
  so an app shows only the features and settings that glass has.
- Canvas mode (`GlassClient.canvas`) on V1 and on the Ultra's canvas firmware: text, lines,
  boxes and pen strokes, and `show` to redraw a whole drawing, paced so the glass drops none.
- Pictures on the V1 display (`GlassClient.display`): `show` any `CGImage` and ThinkARKit
  fits it to the display's 640 x 480 and 16 greys and sends it; `close` takes the glass to its
  menu, where Back works. Check `GlassCapability.displayImage`.
- Pictures on the Ultra display too (`GlassClient.display.show`): ThinkARKit shrinks a picture
  bigger than 640 x 480 to fit, turns it into 256 greys and sends it as the firmware's image
  push asks. The wearer closes it with a double tap and the glass never says so, so after a
  picture shows, the next `show` is refused until the app calls `display.markClosed()`;
  `display.pictureMayShow()` says whether that is so. `display.close()` throws on an Ultra. `GlassCapability.displayImage` is now set on every
  glass.
- `GlassClient.microphone()` now turns the glass microphone on itself, on V1 and Ultra, so
  audio flows with no AI screen open; it turns it off when the last listener leaves. Check
  `GlassCapability.microphone`.
- The glass AI screen with no AI server (`GlassClient.aiScreen`), on V1 and Ultra: open it
  (with the glass mic off, or listening), set its status, show the reply as your own AI writes it, show weather,
  news, sports and stock cards, and close it (a V1 goes to its menu). Check
  `GlassCapability.aiScreen`;
  `.aiScreenStatus` says the glass shows the status (V2; V1 draws its own animation). On an Ultra, close clears the reply or card and stays on the AI screen, every status but listening sets tap-to-talk so idle and done take effect, and a brightness change shows the glass's brightness card while the AI screen is open.
- The Ultra camera (`GlassClient.camera`): start a video, take a photo the glass keeps, read
  and set the video length (1 to 180 s, keeping the glass's other camera settings), and put
  the camera on the glass menu (the glass restarts). The phone cannot stop a video; it stops
  at its length or on a tap. Check `GlassCapability.camera`.
- Live video from the Ultra camera over Wi-Fi (`GlassClient.liveStream`): check the glass can
  join a network, start and stop a stream, follow its status (phase, frames a second, size,
  time, why it failed), show a line of text on the glass while it streams, and let the wearer
  start one from the glass, and put the Livestream app on the glass menu (no restart).
  `GlassLiveStreamView` shows the picture. Check
  `GlassCapability.liveStream`.
- Photos and videos copied from the Ultra to the phone over Wi-Fi (`GlassClient.album`): ask
  how many the glass holds, then `copyToPhone` into a folder, with progress, each file as it is
  saved, and a typed result (file, cover, time taken, length, size, whether it arrived whole,
  and why a copy stopped early). The glass deletes each file it sends, so the copies are the
  only ones. Cancel the task to stop. Check `GlassCapability.album`.
  An empty (0-byte) file on the glass is counted in `failed`, not copied.
  `album.countUpdates` follows the counts the glass reports, so a screen stays right after a
  copy without asking again. It gives `nil` while no Ultra is linked, and again when it goes.
- `GlassClient.gestures`: what the wearer does on a V1 glass (home, back, confirm, tap), with
  the glass screen it happened on. V1 reports it from its navigation screens; the Ultra
  keeps its taps. Check `GlassCapability.glassGestures`.
- `GlassCapability.glassControls` is now set on every V2 glass, the Ultra included:
  `perform(_:)` sends the firmware's virtual key there.
- A sync cancelled while the glass lists its files now says `cancelled`, not a lost link.
- A V1 transfer now waits up to 5 s for each packet's answer instead of 5 s for the whole
  transfer, and fails when the glass refuses a packet instead of never answering.
- The 1.x API (`ThinkARGlassManager`, its delegate, `lens_*`, ...) is replaced, with no
  compatibility layer: MIGRATION.md maps each 1.x call to ThinkARKit.
- Removed: everything that needed a server (AI agent, translation, firmware download).
- On a Bach (V1) glass, App notifications also covers apps the glass doesn't list, and stays
  on after the glass restarts: ThinkARKit puts the switch back on every connect.
- A signed XCFramework for device and simulator, with its privacy manifest. iOS 16.4 or
  later.
