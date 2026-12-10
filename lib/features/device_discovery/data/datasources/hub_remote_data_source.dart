import 'package:dio/dio.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/hub_device.dart';

class HubRemoteDataSource {
  HubRemoteDataSource(this._client);
  final ApiClient _client;
  Future<void> configure(String ssid, String password) async {
    await _client.dio.post<void>('/api/wifi/configure', data: {'ssid': ssid, 'password': password});
  }
  Future<Map<String, dynamic>> status() async {
    final response = await _client.dio.get<Map<String, dynamic>>('/api/status');
    return response.data ?? <String, dynamic>{};
  }
  Future<List<HubDevice>> discover() async {
    try {
      final data = await status();
      return [HubDevice(name: 'SmartCast Hub', host: data['ip'] as String? ?? _client.dio.options.baseUrl,
        floor: data['floor'] as String?, mode: data['mode'] as String? ?? 'unknown')];
    } on DioException {
      rethrow;
    }
  }
  Future<void> sendCommand(String command, Map<String, Object?> payload) async {
    await _client.dio.post<void>('/api/command', data: {'command': command, ...payload});
  }
}
