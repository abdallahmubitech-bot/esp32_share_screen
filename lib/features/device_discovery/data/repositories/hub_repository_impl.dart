import '../../../../core/errors/app_failure.dart';
import '../../domain/entities/hub_device.dart';
import '../../domain/repositories/hub_repository.dart';
import '../datasources/hub_remote_data_source.dart';

class HubRepositoryImpl implements HubRepository {
  HubRepositoryImpl(this._remote);
  final HubRemoteDataSource _remote;
  @override
  Future<void> configureWifi({required String ssid, required String password}) async {
    if (ssid.trim().isEmpty) throw const ValidationFailure('Wi-Fi name cannot be empty');
    try { await _remote.configure(ssid.trim(), password); } catch (e) { throw NetworkFailure('Could not provision hub', cause: e); }
  }
  @override
  Future<List<HubDevice>> discover() async {
    try { return await _remote.discover(); } catch (e) { throw NetworkFailure('Hub discovery failed', cause: e); }
  }
  @override
  Future<void> sendCommand(String command, {Map<String, Object?> payload = const {}}) async {
    try { await _remote.sendCommand(command, payload); } catch (e) { throw NetworkFailure('Hub command failed', cause: e); }
  }
}
