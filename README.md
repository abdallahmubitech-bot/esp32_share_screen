# SmartCast — Flutter + ESP32 control-plane starter

## Run now with the Virtual ESP32

Install Python dependencies with `python -m pip install fastapi 'uvicorn[standard]' websockets zeroconf`. Run `python virtual_esp32.py --floor Floor-1 --port 8080` (or choose a free port); permit inbound TCP on that port and UDP 5353 in your computer firewall. The terminal accepts `h`, `p`, `+`, `-`, `t`, `1`, `2`, `a`, and `s`. In the app, tap Find hub or enter `http://<computer-LAN-IP>:8080` manually and Connect. This simulates hub state and WebSocket control; AP mode changes are simulated state only—the Python process cannot create a real Wi-Fi access point.

A feature-first foundation for multi-room screen casting and synchronized watch parties. WebRTC carries media directly between devices; the ESP32 is strictly a control-plane hub (room discovery, session events, provisioning and physical buttons).

## Phase 1 — Flutter app foundation

- Strict Dart analysis, Material 3 dark-first theme, responsive breakpoints, Dio and WebSocket infrastructure, failure types, `get_it`, Riverpod and GoRouter.
- Run `flutter pub get`, then `flutter analyze` and `flutter test` on supported Flutter stable.
- Configure platform permissions before use: camera/microphone and screen-capture permissions for the platform, local-network permission on iOS, and nearby-device/Bluetooth permissions on Android. WebRTC screen capture is platform-dependent; desktop/mobile implementations require native permission handling.

## Phase 2 — Discovery and hardware control

The starter exposes the hub REST contract (`GET /api/status`, `POST /api/wifi/configure`, `POST /api/command`) and the websocket endpoint at `/ws`. The repository boundary isolates device discovery and ESP32 commands. For production deployment, add platform-specific mDNS browsing (`nsd`) and BLE scanning with `flutter_blue_plus`, lifecycle cleanup, permission prompts, and reconnection/backoff. mDNS is not guaranteed to traverse VLANs; use a routable hub IP or DNS entry across segmented networks.

Provisioning payload: `{"ssid":"office-wifi","password":"secret"}`. Credentials are persisted by firmware in NVS and are never returned by the status endpoint. Provisioning intentionally reboots the hub to establish the new network. Protect the endpoint with a per-install pairing secret before deploying beyond a trusted LAN.

## Phase 3 — Media, watch parties and guests

- `WebRtcCastService` establishes peer connections and acquires display capture. Exchange SDP and ICE through an authenticated signaling channel; do not send media through ESP32.
- `PlaybackSync` emits millisecond positions plus epoch time and compensates for modest transit delay. Use a room/session identifier, host authority, sequence numbers, and drift correction policy in a production signaling service.
- `GuestServer` serves a responsive browser receiver on port 8080; `GuestWebRtcBridge` negotiates a browser WebRTC peer and sends media peer-to-peer when invoked with an active local capture stream. `ScreenCastPage` wires capture, guest server, and bridge. It is development-LAN code with no guest authentication; add short-lived access tokens and authorization before production. Browsers cannot play an arbitrary app stream without WebRTC negotiation.

Guest networking requires the host and guest to share a reachable LAN. `smartcast.local` resolution varies by OS; provide a QR URL with the host's actual LAN address as fallback. On Android/iOS, declare local network and cleartext/LAN transport policies as appropriate. Never expose the guest server to untrusted networks without an access token.

## Phase 4 — ESP32 firmware

Open `firmware/SmartCastHub/SmartCastHub.ino` as an Arduino sketch. Select a compatible ESP32 board and install:

- ESPAsyncWebServer (ESP32Async maintained fork) and AsyncTCP (ESP32Async)
- ArduinoJson 7
- NimBLE-Arduino
- Optional OLED: Adafruit SSD1306 and Adafruit GFX
- Optional IR: IRremoteESP8266

Edit `Config.h` before compiling. Change the sample AP password to a unique 8+ character value and select the physical floor name. Start in AP mode at `192.168.4.1`; connect phone to `SmartCast-Hub`, then configure router Wi-Fi from the app. When saved STA credentials are present, the ESP32 tries them for up to 10 seconds then brings up AP fallback. WebSocket room messages are control events only.

### Wiring (ESP32 DevKit)

| Function | GPIO | Wiring |
|---|---:|---|
| Play/Pause button | 25 | GPIO to momentary switch to GND (internal pull-up) |
| Volume Up button | 26 | GPIO to momentary switch to GND |
| Volume Down button | 27 | GPIO to momentary switch to GND |
| TV Power button | 14 | GPIO to momentary switch to GND |
| IR LED signal (optional) | 4 | Use transistor driver and current-limiting resistor; do not drive high-power LED directly |
| I2C OLED SDA/SCL (optional) | 21 / 22 | SSD1306 at 0x3C, 3.3V logic |
| Status LED | 2 | onboard LED if supported |

Buttons use non-blocking loop-based debounce. The initial Wi-Fi join has a bounded 10-second startup wait as requested; after startup, the event loop does not wait on network operations. Set `ENABLE_OLED`/`ENABLE_IR` to `true` only when those libraries/hardware are installed. The sample IR NEC code is illustrative and must be replaced with the target TV's code. BLE advertises the configured floor as service data/name; it is not cryptographic proof of room proximity.

## Production hardening checklist

Pairing/authentication and TLS or trusted-LAN policy; secure credential storage and reset procedure; authorization for control commands; explicit session/room IDs and event ordering; resilient STA reconnect and AP coexistence testing; WebRTC TURN fallback for networks that block direct connectivity; platform permission UX; telemetry without secrets; automated widget/unit/integration tests; and verified firmware build against the chosen Arduino core/library versions.
