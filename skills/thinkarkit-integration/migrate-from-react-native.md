# From @thinkar/react-native-sdk

The React Native SDK now sits on ThinkARKit on both platforms: the device code runs in
ThinkARKit, and the React Native SDK adds the Expo module and its server features. **The
JavaScript API doesn't change.** Each React Native SDK version pins one exact ThinkARKit
version per platform, so the app never adds ThinkARKit itself.

The upgrade is done when `npx expo prebuild --clean` and both native builds succeed, and the
app's glass flows work on a glass.

## iOS

- **iOS 16.4 or later.** Raise the deployment target if it is lower, for example with
  `expo-build-properties` (`ios.deploymentTarget: "16.4"`).
- **ThinkARKit comes in through the config plugin**, which adds it to the Podfile as a
  prebuilt binary checked by its checksum. Keep the plugin in the app config and run
  `npx expo prebuild --clean` after upgrading.

## Android

1. **The Maven repository.** The config plugin adds `https://maven.thinkar.com` to the app's
   repositories. Run `npx expo prebuild` after upgrading. A build machine without internet
   needs that address on its mirror or proxy; it needs no credentials.
2. **One exact version.** Leave `com.thinkar:thinkarkit-android` out of the app's own
   dependencies and force no other version: the React Native SDK pins the one it needs.
3. **Kotlin 2.1 and Android Gradle plugin 8.12 or newer**, which Expo 57 already has.
4. **Calls with no glass.** A native call made before there is a session fails with
   `GLASS_NOT_CONNECTED`. Before, `disconnect`, `stopScan`, the cancels and `unbind` passed
   quietly, and `connect` failed with `DEVICE_NOT_FOUND`. Check the JavaScript that relied on
   that.
5. **Disconnect events.** `unbind`, a factory reset and a dropped link send
   `glassWillDisconnect` only, never a "did" event. Move any handler of a "did" event there.
6. **R8.** ThinkARKit brings its own R8 rules: remove any the app added for the SDK's device
   classes.
7. **One session per process.** An app that made more than one module instance gets the same
   session in each.

## Going native instead

To drop React Native and call ThinkARKit directly, start from ios.md or android.md. The calls
have the same names in Swift and Kotlin, and the error codes are the same list on every
platform: `GLASS_NOT_CONNECTED` in JavaScript and Kotlin is `glassNotConnected` in Swift.
Server features the React Native SDK provided are not in ThinkARKit: the app builds them on
its own backend.
