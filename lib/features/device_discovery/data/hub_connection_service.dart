import 'dart:async';
import 'package:dio/dio.dart';
import '../../../../core/network/websocket_manager.dart';

class HubConnectionService {
  HubConnectionService(this._dio, this._socket);
  final Dio _dio;
  final WebSocketManager _socket;
  Stream<Map<String, dynamic>> get events => _socket.messages;
  bool get isConnected => _socket.isConnected;

  Future<void> connect() async {
    final uri = Uri.parse(_dio.options.baseUrl);
    final wsUri = uri.replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws', path: '/ws');
    await _socket.connect(wsUri);
  }

  void send(Map<String, Object?> event) => _socket.send(event);
  Future<void> sendCommand(String command, {Map<String, Object?> payload = const {}}) async {
    await _dio.post<void>('/api/command', data: {'command': command, ...payload});
    // WS is the low-latency event path; HTTP is also supported for button/control endpoints.
  }
  Future<void> close() => _socket.disconnect();
}
