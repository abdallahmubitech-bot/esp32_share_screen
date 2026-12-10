import 'dart:async';
import 'package:bonsoir/bonsoir.dart';

/// Browses local HTTP services using mDNS/DNS-SD. Manual IP remains available
/// because multicast discovery is commonly blocked by guest Wi-Fi/VLANs.
class BonjourDiscoveryService {
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _subscription;
  final _services = StreamController<BonsoirService>.broadcast();
  Stream<BonsoirService> get services => _services.stream;

  Future<void> start() async {
    await stopDiscovery();
    final discovery = BonsoirDiscovery(type: '_smartcast._tcp');
    _discovery = discovery;
    await discovery.initialize();
    _subscription = discovery.eventStream!.listen((event) {
      if (event is BonsoirDiscoveryServiceFound) {
        discovery.resolveService(event.service);
      } else if (event is BonsoirDiscoveryServiceResolved) {
        _services.add(event.service);
      }
    });
    await discovery.start();
  }

  Future<void> stopDiscovery() async {
    await _subscription?.cancel();
    _subscription = null;
    final discovery = _discovery;
    _discovery = null;
    if (discovery != null) await discovery.stop();
  }

  Future<void> dispose() async {
    await stopDiscovery();
    await _services.close();
  }
}
