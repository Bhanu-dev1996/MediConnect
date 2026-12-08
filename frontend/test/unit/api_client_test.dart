import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/core/storage/token_storage.dart';

void main() {
  test('InMemoryTokenStorage saves, reads, and clears tokens', () async {
    final storage = InMemoryTokenStorage();
    expect(await storage.readAccessToken(), isNull);

    await storage.saveAccessToken('jwt-demo-token');
    expect(await storage.readAccessToken(), 'jwt-demo-token');

    await storage.clearTokens();
    expect(await storage.readAccessToken(), isNull);
  });

  test('ApiClient injects Authorization header when token exists', () async {
    final storage = InMemoryTokenStorage();
    await storage.saveAccessToken('jwt-abc-123');

    String? capturedAuthHeader;
    final dio = Dio(BaseOptions(baseUrl: 'https://api.mediconnect.local/v1'));
    final client = ApiClient(tokenStorage: storage, dio: dio);
    client.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          capturedAuthHeader = options.headers['Authorization'] as String?;
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: const {'ok': true},
            ),
          );
        },
      ),
    );

    await client.dio.get<Map<String, dynamic>>('/doctors');
    expect(capturedAuthHeader, 'Bearer jwt-abc-123');
  });

  test('ApiClient.mapDioError maps HTTP status codes to AppException types', () {
    AppException mapCode(int code, [String? detail]) {
      final req = RequestOptions(path: '/test');
      return ApiClient.mapDioError(
        DioException(
          requestOptions: req,
          response: Response(
            requestOptions: req,
            statusCode: code,
            data: detail != null ? {'detail': detail} : null,
          ),
          type: DioExceptionType.badResponse,
        ),
      );
    }

    expect(mapCode(401).type, AppErrorType.unauthorized);
    expect(mapCode(404).type, AppErrorType.notFound);
    expect(mapCode(409).type, AppErrorType.conflict);
    expect(mapCode(422, 'Invalid slot').type, AppErrorType.validation);
    expect(mapCode(422, 'Invalid slot').message, 'Invalid slot');
  });
}
