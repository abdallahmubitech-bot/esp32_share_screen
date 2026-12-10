import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketManager {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messages => _messages.stream;
  bool get isConnected => _channel != null;

  Future<void> connect(Uri uri) async {
    await disconnect();
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    await channel.ready;
    _subscription = channel.stream.listen((dynamic data) {
      try {
        final decoded = jsonDecode(data as String);
        if (decoded is Map<String, dynamic>) _messages.add(decoded);
      } on FormatException catch (error, stack) {
        _messages.addError(error, stack);
      }
    }, onError: _messages.addError, onDone: () => _channel = null);
  }

  void send(Map<String, Object?> message) {
    final channel = _channel;
    if (channel == null) throw StateError('WebSocket is not connected');
    channel.sink.add(jsonEncode(message));
  }

  Future<void> disconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    final old = _channel;
    _channel = null;
    await old?.sink.close();
  }

  Future<void> dispose() async {
    await disconnect();
    await _messages.close();
  }
}
