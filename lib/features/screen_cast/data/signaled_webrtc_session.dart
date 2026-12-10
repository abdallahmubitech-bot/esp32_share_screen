import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../device_discovery/data/hub_connection_service.dart';

/// WebRTC media remains direct between peers. Hub transports SDP/ICE only.
class SignaledWebRtcSession {
  SignaledWebRtcSession(this._hub);
  final HubConnectionService _hub;
  RTCPeerConnection? _peer;
  final List<RTCIceCandidate> _pendingCandidates = [];
  MediaStream? localStream;
  final remoteRenderer = RTCVideoRenderer();
  StreamSubscription<Map<String, dynamic>>? _events;
  final _state = StreamController<String>.broadcast();
  Stream<String> get state => _state.stream;

  Future<void> initialize() async {
    await remoteRenderer.initialize();
    await _ensurePeer();
    _events = _hub.events.listen(_onEvent);
  }
  Future<void> _ensurePeer() async {
    if (_peer != null) return;
    final pc = await createPeerConnection({'iceServers': [{'urls': 'stun:stun.l.google.com:19302'}], 'sdpSemantics': 'unified-plan'});
    _peer = pc;
    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) _hub.send({'type':'ICE_CANDIDATE','candidate':candidate.candidate,'sdpMid':candidate.sdpMid,'sdpMLineIndex':candidate.sdpMLineIndex});
    };
    pc.onTrack = (event) { if (event.streams.isNotEmpty) remoteRenderer.srcObject = event.streams.first; };
    pc.onConnectionState = (state) => _state.add(state.name);
  }
  Future<void> startScreenShare() async {
    await _ensurePeer();
    localStream = await navigator.mediaDevices.getDisplayMedia({'video': true, 'audio': true});
    for (final track in localStream!.getTracks()) { await _peer!.addTrack(track, localStream!); }
    final offer = await _peer!.createOffer();
    await _peer!.setLocalDescription(offer);
    _hub.send({'type':'OFFER','sdp':offer.sdp,'sdpType':offer.type});
  }
  Future<void> startCameraShare() async {
    await _ensurePeer();
    localStream = await navigator.mediaDevices.getUserMedia({'audio': true, 'video': {'facingMode':'user'}});
    for (final track in localStream!.getTracks()) { await _peer!.addTrack(track, localStream!); }
    final offer = await _peer!.createOffer();
    await _peer!.setLocalDescription(offer);
    _hub.send({'type':'OFFER','sdp':offer.sdp,'sdpType':offer.type});
  }
  Future<void> _onEvent(Map<String, dynamic> event) async {
    // Ignore locally echoed signaling and events for unrelated peers when provided.
    final type = event['type'];
    if (type == 'OFFER') {
      await _ensurePeer();
      await _peer!.setRemoteDescription(RTCSessionDescription(event['sdp'] as String?, event['sdpType'] as String? ?? 'offer'));
      for (final candidate in _pendingCandidates) { await _peer!.addCandidate(candidate); }
      _pendingCandidates.clear();
      final answer = await _peer!.createAnswer();
      await _peer!.setLocalDescription(answer);
      _hub.send({'type':'ANSWER','sdp':answer.sdp,'sdpType':answer.type});
    } else if (type == 'ANSWER') {
      await _peer?.setRemoteDescription(RTCSessionDescription(event['sdp'] as String?, event['sdpType'] as String? ?? 'answer'));
      for (final candidate in _pendingCandidates) { await _peer?.addCandidate(candidate); }
      _pendingCandidates.clear();
    } else if (type == 'ICE_CANDIDATE') {
      final candidate = event['candidate'];
      if (candidate is String) {
        final ice = RTCIceCandidate(candidate, event['sdpMid'] as String?, event['sdpMLineIndex'] as int?);
        if (await _peer?.getRemoteDescription() == null) { _pendingCandidates.add(ice); } else { await _peer?.addCandidate(ice); }
      }
    }
  }
  Future<void> dispose() async {
    await _events?.cancel();
    for (final track in localStream?.getTracks() ?? <MediaStreamTrack>[]) { await track.stop(); }
    await localStream?.dispose(); await _peer?.close(); await remoteRenderer.dispose(); await _state.close();
    _peer = null;
  }
}
