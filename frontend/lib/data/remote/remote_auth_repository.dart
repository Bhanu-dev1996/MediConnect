import 'package:dio/dio.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/repositories/auth_repository.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository(
    this._client, {
    required TokenStorage tokenStorage,
    SharedPreferences? preferences,
  })  : _tokenStorage = tokenStorage,
        _preferences = preferences;

  static const String _rememberKey = 'mediconnect_remember_session';
  static const String _onboardingKey = 'mediconnect_onboarding_completed';
  static const String _recoveryEmailKey = 'mediconnect_recovery_email';

  final ApiClient _client;
  final TokenStorage _tokenStorage;
  final SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<bool> hasCompletedOnboarding() async {
    final prefs = await _prefs();
    return prefs.getBool(_onboardingKey) ?? false;
  }

  @override
  Future<void> completeOnboarding() async {
    final prefs = await _prefs();
    await prefs.setBool(_onboardingKey, true);
  }

  @override
  Future<void> resetOnboarding() async {
    final prefs = await _prefs();
    await prefs.setBool(_onboardingKey, false);
  }

  @override
  Future<Patient?> restoreSession() async {
    final prefs = await _prefs();
    final remember = prefs.getBool(_rememberKey) ?? true;
    if (!remember) {
      await _tokenStorage.clearTokens();
      return null;
    }
    final token = await _tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) {
      return null;
    }
    try {
      final response = await _client.dio.get<Map<String, dynamic>>('/profile/me');
      final data = response.data;
      if (data == null) return null;
      return patientFromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 404) {
        await _tokenStorage.clearTokens();
        return null;
      }
      return null;
    }
  }

  @override
  Future<Patient> signIn({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {
          'email': email.trim(),
          'password': password,
          'remember_me': rememberMe,
        },
      );
      final body = response.data!;
      final token = body['access_token'] as String;
      await _tokenStorage.saveAccessToken(token);
      final prefs = await _prefs();
      await prefs.setBool(_rememberKey, rememberMe);
      await prefs.setBool(_onboardingKey, true);
      return patientFromJson(body['patient'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Patient> signInWithGoogle() async {
    throw const AppException(
      'Google OAuth is not configured on this standalone APK build. Please use Email & Password or Demo Sign-In.',
      type: AppErrorType.unauthorized,
    );
  }

  @override
  Future<Patient> signInAsDemo() async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/auth/demo-login',
      );
      final body = response.data!;
      final token = body['access_token'] as String;
      await _tokenStorage.saveAccessToken(token);
      final prefs = await _prefs();
      await prefs.setBool(_rememberKey, true);
      await prefs.setBool(_onboardingKey, true);
      return patientFromJson(body['patient'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> registerAccount({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'full_name': fullName.trim(),
          'email': email.trim(),
          'password': password,
          'phone': phone.trim(),
        },
      );
      final body = response.data;
      final token = body?['access_token'] as String?;
      if (token != null && token.isNotEmpty) {
        await _tokenStorage.saveAccessToken(token);
      }
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/auth/resend-verification',
        data: {'email': email.trim()},
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Patient> verifyEmail({
    required String email,
    String? otpCode,
  }) async {
    try {
      final code =
          (otpCode != null && otpCode.trim().isNotEmpty) ? otpCode.trim() : '123456';
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/auth/verify-email',
        data: {
          'email': email.trim(),
          'otp_code': code,
        },
      );
      final prefs = await _prefs();
      await prefs.setBool(_rememberKey, true);
      await prefs.setBool(_onboardingKey, true);
      return patientFromJson(response.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      final trimmed = email.trim();
      await _client.dio.post<Map<String, dynamic>>(
        '/auth/forgot-password',
        data: {'email': trimmed},
      );
      final prefs = await _prefs();
      await prefs.setString(_recoveryEmailKey, trimmed);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<bool> hasValidRecoverySession() async {
    final prefs = await _prefs();
    final email = prefs.getString(_recoveryEmailKey);
    return email != null && email.isNotEmpty;
  }

  @override
  Future<void> confirmPasswordReset({
    required String newPassword,
  }) async {
    final prefs = await _prefs();
    final email = prefs.getString(_recoveryEmailKey);
    if (email == null || email.isEmpty) {
      throw const AppException(
        'Recovery session expired. Please request a new reset link.',
        type: AppErrorType.unauthorized,
      );
    }
    throw const AppException(
      'Password reset confirmation requires the email recovery token sent to your inbox. In this demo environment, please sign in or create a new account.',
      type: AppErrorType.validation,
    );
  }

  @override
  Future<Patient> updateProfile({
    required String fullName,
    required String phone,
    required String bloodGroup,
    required List<String> allergies,
    DateTime? dateOfBirth,
    String? gender,
  }) async {
    try {
      String? dobIso;
      if (dateOfBirth != null) {
        final y = dateOfBirth.year.toString().padLeft(4, '0');
        final m = dateOfBirth.month.toString().padLeft(2, '0');
        final d = dateOfBirth.day.toString().padLeft(2, '0');
        dobIso = '$y-$m-$d';
      }
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/profile/complete',
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'date_of_birth': dobIso,
          'gender': gender,
          'blood_group': bloodGroup.trim(),
          'allergies': allergies,
        },
      );
      return patientFromJson(response.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Patient> addFamilyMember(FamilyMember member) async {
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/profile/family',
        data: {
          'full_name': member.fullName.trim(),
          'relationship': member.relationship.trim(),
          'blood_group': member.bloodGroup.trim(),
          'age': member.age,
        },
      );
      final me = await _client.dio.get<Map<String, dynamic>>('/profile/me');
      return patientFromJson(me.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Patient> removeFamilyMember(String memberId) async {
    try {
      await _client.dio.delete<void>('/profile/family/$memberId');
      final me = await _client.dio.get<Map<String, dynamic>>('/profile/me');
      return patientFromJson(me.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.dio.post<void>('/auth/logout');
    } catch (_) {
      // Ignore network/expired-token errors when clearing local session.
    } finally {
      await _tokenStorage.clearTokens();
    }
  }
}
