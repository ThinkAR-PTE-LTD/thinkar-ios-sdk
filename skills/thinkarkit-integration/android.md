# ThinkARKit for Android

Every call that talks to the glass is a `suspend` function and throws a `ThinkARException`.
The public types are in the `com.thinkar.kit` package.

## Requirements

- minSdk 24, compileSdk 36 or newer.
- Kotlin 2.1.20 or newer, Android Gradle plugin 8.12 or newer, Java 17.
- ThinkAR AI Ultra glasses, and a real phone: the emulator has no Bluetooth.

## Install

Add the ThinkAR Maven repository, then the library at one exact version. The repository
needs no account or token, and a published version never changes.

```kts
// settings.gradle.kts
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
        maven {
            url = uri("https://maven.thinkar.com")
            content { includeGroup("com.thinkar") }
        }
    }
}
```

```kts
// app/build.gradle.kts
dependencies {
    implementation("com.thinkar:thinkarkit-android:2.0.5")
}
```

The library brings its own R8 rules; add none. Each artifact is GPG-signed; the key and how
to verify it are in https://github.com/ThinkAR-PTE-LTD/thinkar-android-sdk.

## What the manifest merges

ThinkARKit's manifest merges into the app's, so the app declares none of this:

- Bluetooth: `BLUETOOTH_SCAN` (`neverForLocation`) and `BLUETOOTH_CONNECT` on Android 12 and
  newer; `BLUETOOTH`, `BLUETOOTH_ADMIN` and `ACCESS_FINE_LOCATION` on Android 11 and older.
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_CONNECTED_DEVICE`, `WAKE_LOCK`, and three
  foreground services of type `connectedDevice`.
- A `<queries>` entry for the phone's speech recognition service; it adds no permission.
- For live video, `ACCESS_NETWORK_STATE` and `INTERNET` (granted at install; ThinkARKit
  reaches no server, the socket is to the glass on the local network).

There is no `RECORD_AUDIO`. Only the live stream's `audio` needs it: the app declares it and
asks for it at run time.

The app still has to:

1. **Ask for the Bluetooth permissions at run time**, before the first scan. Without them
   `scan()` and `connect()` throw `BLUETOOTH_PERMISSION_DENIED`.

   ```kotlin
   // Ask before the first scan. Without these, scan() and connect() throw
   // BLUETOOTH_PERMISSION_DENIED.
   val bluetooth = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
       arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
   } else {
       arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
   }
   requestPermissions.launch(bluetooth)
   ```

2. **Ask for `POST_NOTIFICATIONS`** on Android 13 and newer, so the quiet notification of the
   foreground service that holds the link shows (the service runs either way).
3. **Tell the developer** that Google Play asks them to declare the `connectedDevice`
   foreground service type in the Play Console.

## Configure once

`ThinkAR.configure(context, options)` is **required** on Android (unlike iOS): it gives
ThinkARKit the app's `Context`. Call it once, in `Application.onCreate`, before anything uses
`GlassClient.shared`; without it, the first use of `GlassClient.shared` throws
`OPERATION_NOT_PERMITTED_IN_STATE`. A second call throws too. `options` can be left out.

```kotlin
import android.app.Application
import com.thinkar.kit.ThinkAR
import com.thinkar.kit.ThinkARLogcatLogger
import com.thinkar.kit.ThinkAROptions

class MyApp : Application() {
    override fun onCreate() {
        super.onCreate()
        // Once, before anything uses GlassClient.shared. Required: it brings the Context.
        ThinkAR.configure(this, ThinkAROptions(logger = ThinkARLogcatLogger()))
    }
}
```

Options: `logger` (default: nothing logged) and `notificationListener` (default:
ThinkARKit's own; see Settings).

A logger of the app's own is called from any thread. Debug lines can name glasses, so keep
them out of production logs.

```kotlin
class AppLogger : ThinkARLogger {
    override val minimumLevel = ThinkARLogLevel.WARNING

    override fun log(level: ThinkARLogLevel, message: String) {
        Log.println(if (level == ThinkARLogLevel.ERROR) Log.ERROR else Log.WARN, "MyApp", message)
    }
}
```

## Connect

`scan()` is a `Flow` of the glasses found so far, emitted each time the list changes. The
scan runs while it is collected.

```kotlin
val client = GlassClient.shared

lifecycleScope.launch {
    // The scan runs until first() has a glass, then stops.
    val nearby = client.scan().first { found -> found.any { it.isConnectable } }
    val glass = client.connect(nearby.first { it.isConnectable }.id)
    Log.i("MyApp", "Connected to ${glass.name}, firmware ${glass.firmwareVersion}")
}
```

The first `connect` binds the glass to the `userId` passed (default 0) and the wearer
confirms with a tap on the glass; later connects reuse the pairing. Cancelling the coroutine
stops the attempt. The scan throws `BLUETOOTH_DISABLED` or `BLUETOOTH_PERMISSION_DENIED`.

## Supported glass

```kotlin
val glass = GlassClient.shared.state.value.glass ?: return
if (glass.isSupported) {
    showFeatures(glass)
} else {
    showNotice("This app works with ThinkAR AI Ultra glasses.")
}
```

`capabilities` is empty on a glass this release doesn't support.

## Follow the state

`state` is a `StateFlow`: `state.value` now, `collect` for changes.

```kotlin
lifecycleScope.launch {
    GlassClient.shared.state.collect { state ->
        when (state.link) {
            GlassLinkState.IDLE -> render("Not connected", action = "Connect")
            GlassLinkState.CONNECTING -> render("Connecting…")
            GlassLinkState.LINKED, GlassLinkState.RETRYING ->
                render(state.glass?.name ?: "Glasses", battery = state.battery?.percent)
            GlassLinkState.NEEDS_ATTENTION -> render("Can't reach the glasses", action = "Reconnect")
        }
    }
}
```

In Compose, collect it with the lifecycle. `isUsable` is true while the link is `LINKED` or
`RETRYING`.

```kotlin
@Composable
fun StatusLine() {
    val state by GlassClient.shared.state.collectAsStateWithLifecycle()
    Text(if (state.link.isUsable) "Connected" else "Not connected")
}
```

After a drop ThinkARKit reconnects on its own. When it gives up, the link is `IDLE`, the
glass stays in the state, and `lastError` says why: offer a reconnect.

```kotlin
// Why the glass went away, until the next attempt starts.
GlassClient.shared.state.value.lastError?.let { error ->
    show(error.message, canRetry = error.isRecoverable)
}
```

Some phone makers stop background apps despite the foreground service. If users report
drops, point them at the phone's battery settings to let the app run unrestricted.

## Reconnect, disconnect, forget

```kotlin
val client = GlassClient.shared

val glass = client.reconnect()          // the glass this phone used last
val saved = client.storedGlasses()      // every glass it knows, newest first

client.disconnect()                     // let go; the glass stays bound
client.forgetGlass(saved[0].id)         // forget one glass on this phone
client.unbind(glass.id)                 // unbind it, and forget it
client.clearLocalData()                 // sign-out: forget every glass
```

Call `disconnect()` before `clearLocalData()` if the glass should let go.

## Battery and settings

The state holds the last report, so reading is instant; it is null until the glass first
reports.

```kotlin
val client = GlassClient.shared

// The last report, at once; null until the glass first reports.
client.state.value.battery?.let { battery ->
    Log.i("MyApp", "${battery.percent}% charging=${battery.isCharging} low=${battery.isLow}")
}

// Ask the glass now.
val battery = client.battery()
```

```kotlin
val client = GlassClient.shared
client.refresh() // ask again; the answer arrives in state

client.state.value.settings?.let { settings ->
    Log.i("MyApp", "Brightness ${settings.brightness}, volume ${settings.volume}")
}

client.set(GlassSetting.Brightness(60))
client.set(GlassSetting.Volume(40))

// Only the settings this glass has.
val has = client.state.value.glass?.capabilities.orEmpty()
if (GlassCapability.AUTO_BRIGHTNESS in has) {
    client.set(GlassSetting.AutoBrightness(true))
}
```

| Setting | Call | Needs capability |
| --- | --- | --- |
| Brightness, 0 to 100 | `GlassSetting.Brightness` | |
| Volume, 0 to 100 | `GlassSetting.Volume` | |
| Automatic brightness | `GlassSetting.AutoBrightness` | `AUTO_BRIGHTNESS` |
| Name | `GlassSetting.Name` | `RENAME` |
| Eyes: `BOTH`, `LEFT`, `RIGHT` | `GlassSetting.Eyes` | `MONOCULAR` |
| Screen off after (0 keeps it on) | `GlassSetting.ScreenOffTimeout` | `SCREEN_OFF_TIMEOUT` |
| Raise to wake | `GlassSetting.RaiseToWake` | `RAISE_TO_WAKE` |
| Sleep when looking down | `GlassSetting.HeadDownSleep` | `HEAD_DOWN_SLEEP` |
| Brighten when worn | `GlassSetting.BrightenOnWear` | `BRIGHTEN_ON_WEAR` |
| Pause audio when taken off | `GlassSetting.SmartPlay` | `SMART_PLAY` |
| Text messages, app notifications on the glass | `GlassSetting.SmsRelay`, `GlassSetting.AppNotificationRelay` | `NOTIFICATION_RELAY` |

The two relays need one more step, only if the app uses them: declare ThinkARKit's listener,
then send the user to `Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS` to allow it. Until
they do, nothing is relayed.

```xml
<service
    android:name="com.thinkar.kit.glass.session.ThinkARNotificationListener"
    android:exported="true"
    android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE">
    <intent-filter>
        <action android:name="android.service.notification.NotificationListenerService" />
    </intent-filter>
</service>
```

An app that already has a listener its users allowed makes it a subclass of
`ThinkARNotificationListener`, declares that instead, and passes it as the
`notificationListener` option.

## Canvas

`canvas.enter()` opens a blank 640 × 480 surface (`GlassCanvas.WIDTH`, `HEIGHT`). Text is one
24 px font, a new line every 30 px, no word wrap. Boxes are outlines. Values outside 0 to
32767, or a path with fewer than two points, throw `INVALID_ARGUMENT`.

```kotlin
val canvas = GlassClient.shared.canvas
canvas.enter()
canvas.drawBox(220, 150, 200, 90, lineWidth = 4)
canvas.drawText("Booth 4B", 240, 180)
canvas.drawLine(320, 260, 320, 340, lineWidth = 4)
canvas.drawPath(
    listOf(GlassCanvas.Point(200, 400), GlassCanvas.Point(320, 360), GlassCanvas.Point(440, 400)),
    lineWidth = 3,
)
```

`show` clears the canvas, then draws a list in order, paced so the glass drops nothing. A
newer `show` replaces one still drawing. Prefer it for anything that redraws.

```kotlin
val canvas = GlassClient.shared.canvas
canvas.enter()

// Clears the canvas, then draws every item in order.
canvas.show(listOf(
    GlassCanvas.Item.Box(220, 150, 200, 90, lineWidth = 4),
    GlassCanvas.Item.Text("Booth 4B", 240, 180),
    GlassCanvas.Item.Line(320, 260, 320, 340, lineWidth = 4),
    GlassCanvas.Item.Path(
        listOf(GlassCanvas.Point(295, 315), GlassCanvas.Point(320, 340), GlassCanvas.Point(345, 315)),
        lineWidth = 4,
    ),
))
```

`canvas.isAvailable` says a glass that can have canvas mode is linked. `enter()` throws
`OPERATION_NOT_SUPPORTED_BY_DEVICE` when the glass lacks the canvas firmware. `clear()`
blanks the surface; `exit()` closes canvas mode.

## Picture on the display

`display.show` takes a `Bitmap`, fits it to 640 × 480 in 256 greys (black is see-through),
and returns once the glass has all of it.

```kotlin
suspend fun showOnGlass(picture: Bitmap) {
    val display = GlassClient.shared.display
    // The last picture stays until the wearer double-taps it away.
    if (display.closesByWearer && display.pictureMayShow()) {
        throw PictureStillShowing()
    }
    display.show(picture) // returns once the glass has the whole picture
}

// Once the wearer says they closed it:
GlassClient.shared.display.markClosed()
```

`pictureMayShow()` outlasts the screen that sent the picture, so any screen can read it; read
it after a failed send too. A picture sent while one still shows garbles the display.

## Photo and video

`takePhoto()` returns JPEG bytes to the phone.

```kotlin
val jpeg = GlassClient.shared.takePhoto()
val photo = BitmapFactory.decodeByteArray(jpeg, 0, jpeg.size)
```

A glass with the `CAMERA` capability also records videos and photos it keeps itself; these
don't come back to the phone. A video stops at its length or when the wearer taps; the phone
can't stop it. Read `videoLength()` again each time the glass links.

```kotlin
val client = GlassClient.shared
if (GlassCapability.CAMERA !in client.state.value.glass?.capabilities.orEmpty()) return

client.camera.setVideoLength(30) // up to GlassCamera.LONGEST_VIDEO_SECONDS
client.camera.startVideo() // stops at its length, or when the wearer taps
client.camera.savePhoto() // a photo the glass keeps
```

The Camera app on the glass menu lets the wearer take photos and videos from the glass.
Changing it **restarts the glass** (the link drops and comes back): call it once, from a
settings screen. `savePhoto()` needs it on: a new glass has it off, and then `savePhoto()`
sends nothing and throws `GLASS_CAMERA_NOT_ON_MENU` (the glass would open photo translation
instead). `startVideo()` works either way.

```kotlin
val camera = GlassClient.shared.camera
if (!camera.isOnGlassMenu()) camera.showOnGlassMenu(true)
```

A glass with `ALBUM` copies what it saved (from `savePhoto()`, `startVideo()` or the wearer)
to the phone over Wi-Fi: the glass joins a 2.4 GHz network the phone is on too, and the
phone fetches the files. **The glass deletes each file once it has sent it**, so the files
in the folder you pass are the only copies. `onCopied` and `progress` run on the main
thread. Cancel the coroutine to stop: it returns what was copied so far with
`stop == GlassAlbumCopyStop.CANCELLED`. A copy that ends early returns with the reason in
`stop`; it throws only when it cannot start. No copy during a live stream.

```kotlin
suspend fun copyAlbum(folder: File, password: String) {
    val album = GlassClient.shared.album
    val counts = album.counts() // photos, videos; countUpdates follows them
    println("${counts.photos} photos, ${counts.videos} videos")
    val result = album.copyToPhone(
        directory = folder,
        network = GlassWifiNetwork("Studio", password),
        onCopied = { file -> println("Saved ${file.file}") },
        progress = { step -> println("${step.done} of ${step.total}") },
    )
    println("Copied ${result.files.size} of ${result.total}")
    result.stop?.let { println("Stopped early: $it") }
}
```

## Live stream

The glass joins a **2.4 GHz** Wi-Fi network and the phone, on the same network, takes the
video. ThinkARKit keeps the network name and password in memory only. A stream keeps running
when the user leaves the screen.

```kotlin
suspend fun goLive(password: String) {
    val live = GlassClient.shared.liveStream
    val network = GlassWifiNetwork("Studio", password)

    live.checkNetwork(network) // optional; up to 30 seconds
    live.start(network)

    live.status.first { it.phase == GlassLiveStreamStatus.Phase.STREAMING }
    live.show("You're live")
}

// The picture: a View. In Compose: AndroidView(factory = ::GlassLiveStreamView).
val picture = GlassLiveStreamView(context)
```

Phases: `IDLE`, `JOINING_NETWORK`, `CONNECTING`, `STARTING_CAMERA`, `STREAMING`,
`RECOVERING`, `STOPPING`, `FAILED` (the status has `errorCode` and `errorMessage`).
`checkNetwork` throws `GLASS_WIFI_JOIN_FAILED` or `GLASS_WIFI_TIMED_OUT`. `show` works only
while `STREAMING`.

```kotlin
val live = GlassClient.shared.liveStream
live.stop()

live.status.value.lastStream?.let { last ->
    Log.i("MyApp", "Streamed ${last.streamed}, ended by ${last.endedBy}") // PHONE, GLASS or FAILURE
}

// Let the wearer start a stream from the glass menu, on this network.
live.showOnGlassMenu(true)
live.setNetworkForGlassStart(GlassWifiNetwork("Studio", password))
```

The network for a glass-started stream is in memory only: set it again after each launch.

### Send the stream to the app's own server

ThinkARKit sends nothing to any server: the app reads the stream and sends it on with the
streaming library the developer picks (RTMP, WebRTC…). Add no encoder: `frames` is already
H.264.

```kotlin
// Each video frame: H.264 (Annex-B), ready for an RTMP or WebRTC library.
suspend fun sendVideo() {
    GlassClient.shared.liveStream.frames.collect { frame ->
        // Start each new connection at a keyframe: it carries the SPS and PPS.
        val kind = if (frame.isKeyframe) "keyframe" else "frame"
        println("${frame.data.size} bytes at ${frame.timestamp} ($kind)")
    }
}

// The sound: 16-bit PCM. Ask for the RECORD_AUDIO permission first.
suspend fun sendAudio() {
    println("${GlassLiveStreamAudio.SAMPLE_RATE} Hz, ${GlassLiveStreamAudio.CHANNEL_COUNT} channel")
    GlassClient.shared.liveStream.audio.collect { chunk ->
        println("${chunk.pcm.size} bytes of PCM")
    }
}
```

- `frames`: Annex-B, a keyframe carries its SPS and PPS, no B-frames; `timestamp` is the
  glass's clock (for spacing frames, not the time of day). Every collector gets the same
  `data` array: read it, don't change it.
- `audio`: 16 kHz, mono, signed 16-bit little-endian. Without the `RECORD_AUDIO` grant the flow
  fails with `GLASS_AI_AGENT_AUDIO_PERMISSION_DENIED`.
- Both flow only while the phase is `STREAMING`, view or no view, and do not end between
  streams: cancel the collector to stop. A slow collector loses the oldest values, never slows
  the view; after a gap, wait for a keyframe.

## Photo translation

Check `PHOTO_TRANSLATION` in `capabilities`. The wearer opens the glass's Photo Translation
window and takes a photo; ThinkARKit hands the app the photo, the app reads and translates
the text with **its own server**, and sends the lines back. ThinkARKit has no translator.

```kotlin
suspend fun answerPhotos() {
    val translation = GlassClient.shared.photoTranslation
    translation.setStatusTexts(GlassPhotoTranslationTexts(pending = "Translating…", failed = "Couldn't translate"))

    translation.events.collect { event ->
        if (event is GlassPhotoTranslationEvent.PhotoReceived) {
            try {
                // Your server reads the text in the JPEG and translates each line.
                val lines = translateOnYourServer(event.photo.jpeg)
                translation.send(lines, event.photo.shotId)
            } catch (error: ThinkARException) {
                println(error)
            }
        }
    }
}
```

Events: `WindowOpened`, `WindowClosed`, `PhotoReceived` (shot id, JPEG, width, height).
`send` takes 1 to `GlassPhotoTranslation.MAX_LINES` (20) `GlassTranslatedLine`s and throws
`INVALID_ARGUMENT` otherwise; for a photo with no text, send one line saying so. The glass
shows the pending line as a photo arrives and the failed line after 20 seconds with no answer.
Lines for an older shot, or after the window closed, are dropped without an error; with no
glass connected, `send` throws `GLASS_NOT_CONNECTED`, so catch it inside `collect`. The status
texts are English until set, need no glass, and last until the app quits.

## Errors

A `ThinkARException` has `code`, `message` (for logs and support; it can change between
releases) and `isRecoverable`. The code list grows: always keep an `else` branch.

```kotlin
try {
    GlassClient.shared.canvas.enter()
} catch (error: ThinkARException) {
    when {
        error.code == ThinkARErrorCode.OPERATION_NOT_PERMITTED_IN_STATE &&
            GlassClient.shared.state.value.glass == null -> showConnectPrompt()
        error.code == ThinkARErrorCode.OPERATION_NOT_SUPPORTED_BY_DEVICE -> hideCanvas()
        else -> show(error.message)
    }
}
```

| Code | Means |
| --- | --- |
| `BLUETOOTH_DISABLED` | Bluetooth is off. |
| `BLUETOOTH_PERMISSION_DENIED` | The app may not use Bluetooth: ask again or send the user to Settings. |
| `DEVICE_NOT_FOUND` | The glass wasn't found nearby. |
| `GLASS_NOT_CONNECTED` | `takePhoto()` with no glass. |
| `OPERATION_NOT_SUPPORTED_BY_DEVICE` | The glass has no such feature. |
| `GLASS_CAMERA_NOT_ON_MENU` | `camera.savePhoto()` with the Camera app off the glass menu: `camera.showOnGlassMenu(true)` turns it on (the glass restarts). |
| `GLASS_REQUIRES_BLUETOOTH_RESET` | The pairing is stuck: the user forgets the glass in the phone's Bluetooth settings and connects again. |
| `OPERATION_NOT_PERMITTED_IN_STATE` | Not now: no glass, a picture still showing, or `configure` called twice. |
| `INVALID_ARGUMENT` | A value is out of range. |
