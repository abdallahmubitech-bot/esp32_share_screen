import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'guest_server.dart';

/// Bridges the host's captured stream to browser guests over WebRTC. Signaling is
/// transported over Shelf WebSocket; media is peer-to-peer, not served as HTTP.
class GuestWebRtcBridge {
  GuestWebRtcBridge(this._server, this._localStream);
  final GuestServer _server;
  final MediaStream _localStream;
  RTCPeerConnection? _peer;
  StreamSubscription<Map<String, dynamic>>? _subscription;
  Future<void> start() async { _subscription = _server.incoming.listen(_onMessage); }
  Future<void> _onMessage(Map<String, dynamic> message) async {
    final type = message['type'];
    if (type == 'GUEST_READY') {
      await _peer?.close();
      final pc = await createPeerConnection({'iceServers':[{'urls':'stun:stun.l.google.com:19302'}], 'sdpSemantics':'unified-plan'});
      _peer = pc;
      for (final track in _localStream.getTracks()) { await pc.addTrack(track, _localStream); }
      pc.onIceCandidate = (candidate) { if (candidate.candidate != null) _server.broadcast({'type':'ICE_CANDIDATE','candidate':candidate.candidate,'sdpMid':candidate.sdpMid,'sdpMLineIndex':candidate.sdpMLineIndex}); };
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      _server.broadcast({'type':'OFFER','sdp':offer.sdp,'sdpType':offer.type});
    } else if (type == 'ANSWER') {
      await _peer?.setRemoteDescription(RTCSessionDescription(message['sdp'] as String?, message['sdpType'] as String? ?? 'answer'));
    } else if (type == 'ICE_CANDIDATE' && message['candidate'] is String) {
      await _peer?.addCandidate(RTCIceCandidate(message['candidate'] as String, message['sdpMid'] as String?, message['sdpMLineIndex'] as int?));
    }
  }
  Future<void> dispose() async { await _subscription?.cancel(); await _peer?.close(); _peer = null; }
}
