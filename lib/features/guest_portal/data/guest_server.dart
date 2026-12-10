import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';

/// Local receiver/control page only. The host app must expose an authorized stream endpoint separately.
class GuestServer {
  HttpServer? _server;
  String _advertisedHost = '127.0.0.1';
  final Set<WebSocketChannel> _clients = {};
  final _incoming = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get incoming => _incoming.stream;
  Uri? get address => _server == null ? null : Uri(scheme: 'http', host: _advertisedHost, port: _server!.port);
  Future<Uri> start({int port = 8080}) async {
    if (_server != null) return address!;
    final handler = Pipeline().addMiddleware(logRequests()).addHandler((request) {
      if (request.url.path == 'ws') return webSocketHandler((socket) {
        _clients.add(socket);
        socket.stream.listen((dynamic message) {
          try { final decoded = jsonDecode(message as String); if (decoded is Map<String, dynamic>) _incoming.add(decoded); }
          on FormatException catch (error, stack) { _incoming.addError(error, stack); }
        }, onDone: () => _clients.remove(socket));
      })(request);
      if (request.url.path == 'api/status') return Response.ok(jsonEncode({'ready': true}), headers: {'content-type': 'application/json'});
      return Response.ok(_html, headers: {'content-type': 'text/html; charset=utf-8'});
    });
    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port, shared: true);
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false, includeLinkLocal: false);
    final ips = interfaces.expand((interface) => interface.addresses).where((ip) => !ip.isLoopback && !ip.isLinkLocal);
    if (ips.isNotEmpty) _advertisedHost = ips.first.address;
    return address!;
  }
  void broadcast(Map<String, Object?> event) { final data = jsonEncode(event); for (final client in _clients.toList()) { client.sink.add(data); } }
  Future<void> stop() async { for (final client in _clients.toList()) { await client.sink.close(); } _clients.clear(); await _server?.close(force: true); _server = null; }
  static const _html = '''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="dark"><title>SmartCast Guest</title><style>*{box-sizing:border-box}body{margin:0;background:radial-gradient(circle at top,#29254b,#090d18 60%);color:#f7f6ff;font:16px system-ui;min-height:100vh;display:grid;place-items:center;padding:20px}.box{width:min(900px,100%);padding:clamp(20px,5vw,42px);background:#151c2e;border:1px solid #ffffff1a;border-radius:28px;box-shadow:0 24px 90px #0008}h1{margin:0 0 8px}p{color:#b8b7c8;line-height:1.5}video{display:block;width:100%;min-height:220px;max-height:70vh;background:#05070b;border-radius:18px;margin:20px 0;object-fit:contain}button{background:#9a8cff;border:0;border-radius:12px;padding:12px 18px;font-weight:700;color:#101020;cursor:pointer}#state{font-size:14px}</style></head><body><main class="box"><h1>SmartCast</h1><p>Guest watch party</p><video id="v" autoplay playsinline controls></video><p id="state">Connecting to host…</p><button id="reconnect">Reconnect</button></main><script>let ws,pc;const state=document.querySelector('#state'),video=document.querySelector('#v');function send(type,data={}){if(ws&&ws.readyState===1)ws.send(JSON.stringify({type,...data,peer:'guest'}))}async function connect(){if(pc)pc.close();pc=new RTCPeerConnection({iceServers:[{urls:'stun:stun.l.google.com:19302'}]});pc.ontrack=e=>{video.srcObject=e.streams[0];state.textContent='Playing host stream'};pc.onicecandidate=e=>{if(e.candidate)send('ICE_CANDIDATE',{candidate:e.candidate.candidate,sdpMid:e.candidate.sdpMid,sdpMLineIndex:e.candidate.sdpMLineIndex})};ws=new WebSocket((location.protocol==='https:'?'wss://':'ws://')+location.host+'/ws');ws.onopen=()=>{state.textContent='Connected; waiting for host stream';send('GUEST_READY')};ws.onclose=()=>state.textContent='Disconnected. Tap reconnect.';ws.onerror=()=>state.textContent='Connection error';ws.onmessage=async e=>{const m=JSON.parse(e.data);if(m.type==='OFFER'){await pc.setRemoteDescription({type:m.sdpType||'offer',sdp:m.sdp});const answer=await pc.createAnswer();await pc.setLocalDescription(answer);send('ANSWER',{sdp:answer.sdp,sdpType:answer.type,peer:'host'})}else if(m.type==='ICE_CANDIDATE'&&m.candidate){try{await pc.addIceCandidate({candidate:m.candidate,sdpMid:m.sdpMid,sdpMLineIndex:m.sdpMLineIndex})}catch(err){console.warn(err)}}}}document.querySelector('#reconnect').onclick=connect;connect()</script></body></html>''';
}
