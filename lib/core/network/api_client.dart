import 'package:dio/dio.dart';
import '../constants/app_constants.dart';

class ApiClient {
  ApiClient({String baseUrl = 'http://${AppConstants.hubHost}'}) : dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: AppConstants.connectTimeout,
    receiveTimeout: AppConstants.receiveTimeout,
    headers: const {'Accept': 'application/json'},
  ));
  final Dio dio;
  void setHubAddress(String address) {
    final normalized = address.trim().replaceFirst(RegExp(r'/$'), '');
    dio.options.baseUrl = normalized.contains('://') ? normalized : 'http://$normalized';
  }
}
