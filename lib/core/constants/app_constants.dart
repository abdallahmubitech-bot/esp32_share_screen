class AppConstants {
  AppConstants._();
  static const hubHost = 'smartcast.local';
  static const hubPort = 80;
  static const hubServiceType = '_smartcast._tcp';
  static const fallbackHubUrl = 'http://192.168.4.1';
  static const connectTimeout = Duration(seconds: 5);
  static const receiveTimeout = Duration(seconds: 8);
  static const bleServiceUuid = '7a1e0001-8f6b-4c2a-9d8e-1b2c3d4e5f60';
  static const bleRoomUuid = '7a1e0002-8f6b-4c2a-9d8e-1b2c3d4e5f60';
}

enum ConnectionMode { router, offline }
enum HubStatus { disconnected, connecting, connected, error }
