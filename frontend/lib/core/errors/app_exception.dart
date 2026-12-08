enum AppErrorType { network, validation, conflict, notFound, unauthorized, unknown }

/// Typed application error surfaced by repositories and controllers.
class AppException implements Exception {
  const AppException(
    this.message, {
    this.type = AppErrorType.unknown,
  });

  final String message;
  final AppErrorType type;

  @override
  String toString() => message;
}
