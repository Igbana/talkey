# Walkie – P2P walkie talkie (Flutter)

No server, no internet. Phones find each other over Bluetooth + Wi-Fi Direct
(Google Nearby Connections, `P2P_CLUSTER`) and form a mesh automatically.

## Setup

```bash
flutter create walkie --platforms=android
# copy pubspec.yaml and lib/ from this folder over the generated project
flutter pub get
```

### android/app/build.gradle(.kts)
Set `minSdk = 23` (required by `record` and Nearby).

### android/app/src/main/AndroidManifest.xml
Add inside `<manifest>` (above `<application>`):

```xml
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.ACCESS_WIFI_STATE"/>
<uses-permission android:name="android.permission.CHANGE_WIFI_STATE"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
<uses-permission android:name="android.permission.NEARBY_WIFI_DEVICES" android:usesPermissionFlags="neverForLocation"/>
```

Run on **two or more real Android phones** (emulators have no radios):

```bash
flutter run --release
```

## Using it
- The radar shows every phone running the app nearby. Green = linked, grey = found but still connecting.
- **Hold the big button** with nothing selected → broadcast to everyone.
- **Tap a dot** (cyan ring) → hold to talk to just that person. Tap it again to go back to everyone.
- Incoming speech shows at the bottom and the sender's dot pulses orange.

## Notes
- Nearby Connections gives presence, not distance or bearing, so dot positions on
  the radar are stable but cosmetic.
- Audio is raw 16 kHz mono PCM in ~100 ms packets: no codec, lowest latency, and
  fine over a local link (~256 kbps per active talker).
- iOS: the `nearby_connections` plugin is Android-only. For iPhone support, swap
  `mesh_service.dart` for a MultipeerConnectivity-based plugin; the UI and audio
  layers stay identical.
