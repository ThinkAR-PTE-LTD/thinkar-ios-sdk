# From ThinkARKit for iOS to Android

There was no earlier native Android SDK, so the Android app is set up from scratch with
android.md. Code already written on ThinkARKit for iOS carries over: the Android SDK has the
same features under the same names, in Kotlin's terms.

| Swift | Kotlin |
| --- | --- |
| `ThinkAR.configure(options)`, optional | `ThinkAR.configure(context, options)`, required, in `Application.onCreate` |
| `async` calls | `suspend` functions |
| `state` and the `states` stream | `state`, a `StateFlow` (`state.value` for now) |
| `scan()`, an `AsyncThrowingStream` | `scan()`, a `Flow` |
| `ObservableGlass` in SwiftUI | `state.collectAsStateWithLifecycle()` in Compose |
| `ThinkARError` | `ThinkARException` |
| Codes like `glassNotConnected` | The same codes, like `GLASS_NOT_CONNECTED` |
| `connect(to:userID:)` | `connect(glassId, userId)` |
| `GlassSetting.brightness(60)` | `GlassSetting.Brightness(60)` |
| `.autoBrightness` capability | `GlassCapability.AUTO_BRIGHTNESS` |
| `GlassCanvas.Item.box(...)`, `GlassCanvas.width` | `GlassCanvas.Item.Box(...)`, `GlassCanvas.WIDTH` |
| `GlassCamera.longestVideo` | `GlassCamera.LONGEST_VIDEO_SECONDS` |
| `nextRetryIn`, a time interval | `nextRetryInSeconds` |
| `display.show(CGImage)` | `display.show(Bitmap)` |
| `live.start(on: network)`, `live.show(text:)` | `live.start(network)`, `live.show(text)` |
| `GlassLiveStreamView(frame:)`, a `UIView` | `GlassLiveStreamView(context)`, a `View` |

## Only on one side

- **iOS only:** the `tokenStore` and `ownershipCheck` options, and `connectAttended`. An iOS
  app that relies on them needs its Android flow designed with the developer.
- **Android only:** the `notificationListener` option and the listener declaration for the
  notification relays, the foreground service that keeps the link, and the runtime Bluetooth
  and notification permissions (android.md, What the manifest merges).

## The same Info.plist work, done the Android way

The iOS usage keys and background mode have no Android twin. The Android app asks for the
Bluetooth permissions at run time instead, before the first scan.
