import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Media streams stay peer-to-peer. Signaling must be exchanged over the app's control channel.
class WebRtcCastService {
  RTCPeerConnection? _peer;
  MediaStream? _local;
  final remoteRenderer = RTCVideoRenderer();
  Future<void> initialize() => remoteRenderer.initialize();
  Future<RTCPeerConnection> createPeer({required void Function(RTCIceCandidate) onIceCandidate}) async {
    final peer = await createPeerConnection({'iceServers': [{'urls': 'stun:stun.l.google.com:19302'}], 'sdpSemantics': 'unified-plan'});
    peer.onIceCandidate = onIceCandidate;
    peer.onTrack = (event) { if (event.streams.isNotEmpty) remoteRenderer.srcObject = event.streams.first; };
    _peer = peer;
    return peer;
  }
  Future<MediaStream> startScreenCapture() async {
    final stream = await navigator.mediaDevices.getDisplayMedia({'video': true, 'audio': false});
    _local = stream;
    for (final track in stream.getTracks()) { await _peer?.addTrack(track, stream); }
    return stream;
  }
  Future<void> acceptOffer(RTCSessionDescription offer) async {
    final peer = _peer ?? await createPeer(onIceCandidate: (_) {});
    await peer.setRemoteDescription(offer);
    final answer = await peer.createAnswer();
    await peer.setLocalDescription(answer);
  }
  Future<void> dispose() async {
    for (final track in _local?.getTracks() ?? <MediaStreamTrack>[]) { await track.stop(); }
    await _local?.dispose(); await _peer?.close(); await remoteRenderer.dispose();
    _local = null; _peer = null;
  }
}
