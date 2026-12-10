# Platform permission setup

These files are reference additions for a Flutter project generated with `flutter create`. Merge into the generated files rather than replacing Flutter's standard activity, styles, icons, or existing keys.

## Android

See `platform-config/android/app/src/main/AndroidManifest.xml` for the complete relevant permission/manifest example, and copy the `network_security_config.xml` into `android/app/src/main/res/xml/`. Add runtime permission flows for camera, microphone, and Android 12+ `BLUETOOTH_SCAN`/`BLUETOOTH_CONNECT`; declaration alone is not consent. Screen capture uses Android's system MediaProjection consent UI through the WebRTC plugin; there is no user-granting permission dialog to replace with a manifest-only permission. Android 14+ foreground media-projection requirements depend on the WebRTC plugin version/platform implementation.

`usesCleartextTraffic="true"` is development-only to permit HTTP to the local simulator. It is intentionally not production-hardening: ship TLS or a narrowly scoped network policy for production.

## iOS

`platform-config/ios/Runner/Info.plist` shows required local network, Bonjour, camera, microphone, and Bluetooth purpose strings. Merge those keys with the generated plist (do not replace its existing bundle metadata). Screen recording/capture is user initiated and controlled by iOS ReplayKit/Screen Broadcast UI; no Info.plist key grants it. iOS does not allow an app to silently capture another app's screen. The `NSAllowsArbitraryLoads` setting is development-only; prefer HTTPS and remove it for production.

## Network and mDNS

mDNS uses UDP multicast (224.0.0.251:5353). Discovery can be blocked by a phone hotspot, VPN, guest Wi-Fi client isolation, or VLAN boundaries. Enter the PC's LAN IP and simulator port manually when discovery fails. Ensure the host firewall allows inbound TCP 8080 and UDP 5353 on the private network. On the browser guest device, open the exact HTTP address shown by the app.
