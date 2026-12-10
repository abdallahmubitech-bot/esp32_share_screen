sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.cause});
  final String message;
  final Object? cause;
  @override
  String toString() => '$runtimeType: $message';
}

final class NetworkFailure extends AppFailure { const NetworkFailure(super.message, {super.cause}); }
final class ServerFailure extends AppFailure { const ServerFailure(super.message, {super.cause}); }
final class HardwareFailure extends AppFailure { const HardwareFailure(super.message, {super.cause}); }
final class PermissionFailure extends AppFailure { const PermissionFailure(super.message, {super.cause}); }
final class ValidationFailure extends AppFailure { const ValidationFailure(super.message, {super.cause}); }

class AppException implements Exception {
  const AppException(this.message, {this.statusCode, this.cause});
  final String message;
  final int? statusCode;
  final Object? cause;
}
