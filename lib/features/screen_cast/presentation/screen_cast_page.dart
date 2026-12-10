import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../main.dart';
import '../../device_discovery/data/hub_connection_service.dart';
import '../../guest_portal/data/guest_server.dart';
import '../../guest_portal/data/guest_webrtc_bridge.dart';
import '../data/signaled_webrtc_session.dart';

class ScreenCastPage extends StatefulWidget { const ScreenCastPage({super.key}); @override State<ScreenCastPage> createState() => _ScreenCastPageState(); }
class _ScreenCastPageState extends State<ScreenCastPage> {
  late final SignaledWebRtcSession session;
  GuestWebRtcBridge? guestBridge;
  String state = 'Connect to the hub before casting';
  String? guestUrl;
  @override void initState() { super.initState(); session = SignaledWebRtcSession(getIt<HubConnectionService>()); session.state.listen((value) { if (mounted) setState(() => state = value); }); }
  bool initialized = false;
  Future<void> _listen() async {
    try { if (!getIt<HubConnectionService>().isConnected) throw StateError('Connect the SmartCast hub first'); if (!initialized) { await session.initialize(); initialized = true; } setState(() => state = 'Waiting for an incoming peer offer…'); }
    catch (error) { setState(() => state = 'Could not listen: $error'); }
  }
  Future<void> _start(bool screen) async {
    try { if (!getIt<HubConnectionService>().isConnected) throw StateError('Connect the SmartCast hub first'); if (!initialized) { await session.initialize(); initialized = true; } if (screen) { await session.startScreenShare(); } else { await session.startCameraShare(); } setState(() => state = 'Signaling peer…'); }
    catch (error) { if (mounted) setState(() => state = 'Could not start capture: $error'); }
  }
  Future<void> _guest() async {
    if (session.localStream == null) { setState(() => state = 'Start screen or camera sharing first'); return; }
    try { final url = await getIt<GuestServer>().start(); guestBridge = GuestWebRtcBridge(getIt<GuestServer>(), session.localStream!); await guestBridge!.start(); setState(() { guestUrl = url.toString(); state = 'Guest receiver ready'; }); }
    catch (error) { setState(() => state = 'Guest server failed: $error'); }
  }
  @override void dispose() { guestBridge?.dispose(); session.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Screen cast')), body: ListView(padding: const EdgeInsets.all(20), children: [Text(state), const SizedBox(height: 14), Wrap(spacing: 12, runSpacing: 10, children: [OutlinedButton.icon(onPressed: _listen, icon: const Icon(Icons.cast), label: const Text('Receive')), FilledButton.icon(onPressed: () => _start(true), icon: const Icon(Icons.screen_share), label: const Text('Share screen')), OutlinedButton.icon(onPressed: () => _start(false), icon: const Icon(Icons.camera_alt), label: const Text('Share camera')), OutlinedButton.icon(onPressed: _guest, icon: const Icon(Icons.qr_code), label: const Text('Guest QR'))]), if (guestUrl != null) ...[const SizedBox(height: 12), Center(child: QrImageView(data: guestUrl!, size: 190, backgroundColor: Colors.white)), SelectableText('Guest: $guestUrl')], const SizedBox(height: 18), AspectRatio(aspectRatio: 16/9, child: ClipRRect(borderRadius: BorderRadius.circular(18), child: RTCVideoView(session.remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain))), const SizedBox(height: 12), const Text('Screen video is sent peer-to-peer using WebRTC. Signaling uses the hub WebSocket.') ]));
}
