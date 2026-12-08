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
                      defaultValue: 'https://mediconnect-e922.onrender.com/api/v1',
                    ),
                connectTimeout: const Duration(seconds: 25),
                receiveTimeout: const Duration(seconds: 30),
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
    final data = error.response?.data;
    String? detail;
    if (data is Map<String, dynamic>) {
      final errObj = data['error'];
      if (errObj is Map<String, dynamic> && errObj['message'] is String) {
        detail = errObj['message'] as String;
      } else if (data['detail'] is String) {
        detail = data['detail'] as String;
      }
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const AppException(
        'Server is waking up or timed out. Please try again in a few seconds.',
        type: AppErrorType.network,
      );
    }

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
