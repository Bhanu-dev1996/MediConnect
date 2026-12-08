import 'package:dio/dio.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/storage/token_storage.dart';

/// Configured [Dio] client targeting the MediConnect Python FastAPI backend.
///
/// Pass `--dart-define=API_BASE_URL=https://...` to point at staging/production.
class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    String? baseUrl,
    Dio? dio,
  }) : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ??
                    const String.fromEnvironment(
                      'API_BASE_URL',
                      defaultValue: 'https://api.mediconnect.local/v1',
                    ),
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokenStorage.readAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;

  /// Converts a [DioException] into a domain [AppException].
  static AppException mapDioError(DioException error) {
    final status = error.response?.statusCode;
    final detail = error.response?.data is Map<String, dynamic>
        ? (error.response!.data['detail'] as String?)
        : null;

    if (status == 401) {
      return AppException(
        detail ?? 'Your session expired. Please sign in again.',
        type: AppErrorType.unauthorized,
      );
    }
    if (status == 404) {
      return AppException(
        detail ?? 'Requested resource was not found.',
        type: AppErrorType.notFound,
      );
    }
    if (status == 409) {
      return AppException(
        detail ?? 'The requested slot or resource is no longer available.',
        type: AppErrorType.conflict,
      );
    }
    if (status == 400 || status == 422) {
      return AppException(
        detail ?? 'Please verify the submitted information.',
        type: AppErrorType.validation,
      );
    }
    return AppException(
      detail ?? 'Network error communicating with MediConnect API.',
      type: AppErrorType.network,
    );
  }
}
