import '../entities/hub_device.dart';

abstract interface class HubRepository {
  Future<void> configureWifi({required String ssid, required String password});
  Future<List<HubDevice>> discover();
  Future<void> sendCommand(String command, {Map<String, Object?> payload = const {}});
}
