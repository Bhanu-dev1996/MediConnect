import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contract for storing sensitive session tokens in OS Keychain / Keystore.
abstract class TokenStorage {
  Future<String?> readAccessToken();
  Future<void> saveAccessToken(String token);
  Future<void> clearTokens();
}

/// Production implementation backed by [FlutterSecureStorage].
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _accessTokenKey = 'mediconnect_access_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);

  @override
  Future<void> saveAccessToken(String token) =>
      _storage.write(key: _accessTokenKey, value: token);

  @override
  Future<void> clearTokens() => _storage.delete(key: _accessTokenKey);
}

/// Lightweight in-memory token store for mock mode and automated tests.
class InMemoryTokenStorage implements TokenStorage {
  String? _accessToken;

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<void> saveAccessToken(String token) async {
    _accessToken = token;
  }

  @override
  Future<void> clearTokens() async {
    _accessToken = null;
  }
}
