import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/core/storage/private_cache_cleaner.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/repositories/auth_repository.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef GoogleTokenPair = ({String? idToken, String? accessToken});
typedef GoogleSignInFetcher = Future<GoogleTokenPair> Function();

const String _googleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
  defaultValue:
      '199265157859-229ssjb9670ehtvevv38h10m9j1g25rs.apps.googleusercontent.com',
);

class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository(
    this._client, {
    required TokenStorage tokenStorage,
    SharedPreferences? preferences,
    GoogleSignInFetcher? googleSignInFetcher,
  })  : _tokenStorage = tokenStorage,
        _preferences = preferences,
        _googleSignInFetcher = googleSignInFetcher;

  static const String _rememberKey = 'mediconnect_remember_session';
  static const String _onboardingKey = 'mediconnect_onboarding_completed';
  static const String _recoveryEmailKey = 'mediconnect_recovery_email';
  static const String _cachedPatientKey = 'mediconnect_cached_patient_v1';
  static Future<void>? _googleInitFuture;

  final ApiClient _client;
  final TokenStorage _tokenStorage;
  final SharedPreferences? _preferences;
  final GoogleSignInFetcher? _googleSignInFetcher;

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

  Future<void> _cachePatientJson(
    SharedPreferences prefs,
    Map<String, dynamic> data,
  ) async {
    try {
      await prefs.setString(_cachedPatientKey, jsonEncode(data));
    } catch (_) {}
  }

  Patient? _readCachedPatient(SharedPreferences prefs) {
    final raw = prefs.getString(_cachedPatientKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return patientFromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<Patient?> restoreSession() async {
    final prefs = await _prefs();
    final remember = prefs.getBool(_rememberKey) ?? true;
    if (!remember) {
      await _tokenStorage.clearTokens();
      await prefs.remove(_cachedPatientKey);
      return null;
    }
    final token = await _tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) {
      return null;
    }
    try {
      final response = await _client.dio.get<Map<String, dynamic>>('/profile/me');
      final data = response.data;
      if (data == null) return _readCachedPatient(prefs);
      await _cachePatientJson(prefs, data);
      return patientFromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 404) {
        await _tokenStorage.clearTokens();
        await prefs.remove(_cachedPatientKey);
        return null;
      }
      return _readCachedPatient(prefs);
    } catch (_) {
      return _readCachedPatient(prefs);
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
      final patientMap = body['patient'] as Map<String, dynamic>;
      await _cachePatientJson(prefs, patientMap);
      return patientFromJson(patientMap);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<GoogleTokenPair> _defaultGoogleSignIn() async {
    if (!kIsWeb &&
        defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      throw const AppException(
        'Google Sign-In is only available on Web, Android, iOS, and macOS. Please use email or Demo Login on desktop.',
        type: AppErrorType.validation,
      );
    }

    try {
      final clientId = _googleWebClientId.trim();
      _googleInitFuture ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb && clientId.isNotEmpty ? clientId : null,
        serverClientId: !kIsWeb && clientId.isNotEmpty ? clientId : null,
      );
      await _googleInitFuture;
    } catch (_) {
      _googleInitFuture = null;
      rethrow;
    }

    // google_sign_in v7 on Web does not support authenticate(); requesting the
    // userinfo scopes interactively opens the Google OAuth consent popup and
    // returns an access token accepted by POST /auth/google.
    if (kIsWeb || !GoogleSignIn.instance.supportsAuthenticate()) {
      final authz =
          await GoogleSignIn.instance.authorizationClient.authorizeScopes(
        const <String>['email', 'profile'],
      );
      return (idToken: null, accessToken: authz.accessToken);
    }

    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    String? accessToken;
    if (idToken == null || idToken.isEmpty) {
      final silentAuthz =
          await account.authorizationClient.authorizationForScopes(
        const <String>['email', 'profile'],
      );
      if (silentAuthz != null && silentAuthz.accessToken.isNotEmpty) {
        accessToken = silentAuthz.accessToken;
      } else {
        final interactiveAuthz =
            await account.authorizationClient.authorizeScopes(
          const <String>['email', 'profile'],
        );
        accessToken = interactiveAuthz.accessToken;
      }
    }
    return (idToken: idToken, accessToken: accessToken);
  }

  @override
  Future<Patient> signInWithGoogle() async {
    try {
      final fetcher = _googleSignInFetcher ?? _defaultGoogleSignIn;
      final tokens = await fetcher();
      final hasIdToken = tokens.idToken != null && tokens.idToken!.isNotEmpty;
      final hasAccessToken =
          tokens.accessToken != null && tokens.accessToken!.isNotEmpty;
      if (!hasIdToken && !hasAccessToken) {
        throw const AppException(
          'Google Sign-In did not return a valid credential token.',
          type: AppErrorType.unauthorized,
        );
      }

      final response = await _client.dio.post<Map<String, dynamic>>(
        '/auth/google',
        data: {
          if (hasIdToken) 'id_token': tokens.idToken,
          if (hasAccessToken) 'access_token': tokens.accessToken,
        },
      );
      final body = response.data!;
      final token = body['access_token'] as String;
      await _tokenStorage.saveAccessToken(token);
      final prefs = await _prefs();
      await prefs.setBool(_rememberKey, true);
      await prefs.setBool(_onboardingKey, true);
      final patientMap = body['patient'] as Map<String, dynamic>;
      await _cachePatientJson(prefs, patientMap);
      return patientFromJson(patientMap);
    } on AppException {
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AppException(
          'Google sign-in was canceled.',
          type: AppErrorType.unauthorized,
        );
      }
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
        throw const AppException(
          'Google Sign-In configuration error. Verify the OAuth Client ID and authorized origins/SHA-1 in Google Cloud Console.',
          type: AppErrorType.validation,
        );
      }
      if (e.code == GoogleSignInExceptionCode.uiUnavailable) {
        throw const AppException(
          'Google Sign-In window could not open. Please allow popups or try again.',
          type: AppErrorType.unauthorized,
        );
      }
      throw AppException(
        e.description ?? 'Google sign-in failed. Please try again.',
        type: AppErrorType.unauthorized,
      );
    } on MissingPluginException {
      throw const AppException(
        'Google Sign-In plugin is unavailable on this platform. Please restart the app or use email login.',
        type: AppErrorType.validation,
      );
    } on PlatformException catch (e) {
      throw AppException(
        e.message ?? 'Google sign-in error (${e.code}). Please try again.',
        type: AppErrorType.unauthorized,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    } catch (e) {
      if (e is UnsupportedError || e is UnimplementedError) {
        throw const AppException(
          'Google Sign-In is not supported on this device or browser.',
          type: AppErrorType.validation,
        );
      }
      throw AppException(
        'Unable to complete Google sign-in ($e).',
        type: AppErrorType.unknown,
      );
    }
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
      final patientMap = body['patient'] as Map<String, dynamic>;
      await _cachePatientJson(prefs, patientMap);
      return patientFromJson(patientMap);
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
  Future<Patient?> checkEmailVerification({
    required String email,
    String? otpCode,
  }) async {
    try {
      final trimmedOtp = otpCode?.trim() ?? '';
      if (trimmedOtp.isNotEmpty) {
        final response = await _client.dio.post<Map<String, dynamic>>(
          '/auth/verify-email',
          data: {
            'email': email.trim(),
            'otp_code': trimmedOtp,
          },
        );
        final patient = patientFromJson(response.data!);
        return patient.isEmailVerified ? patient : null;
      }

      final response = await _client.dio.get<Map<String, dynamic>>(
        '/auth/verification-status',
      );
      final patient = patientFromJson(response.data!);
      return patient.isEmailVerified ? patient : null;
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
      final trimmedOtp = otpCode?.trim() ?? '';
      final Patient patient;
      if (trimmedOtp.isNotEmpty) {
        final response = await _client.dio.post<Map<String, dynamic>>(
          '/auth/verify-email',
          data: {
            'email': email.trim(),
            'otp_code': trimmedOtp,
          },
        );
        patient = patientFromJson(response.data!);
      } else {
        final response = await _client.dio.get<Map<String, dynamic>>(
          '/auth/verification-status',
        );
        patient = patientFromJson(response.data!);
        if (!patient.isEmailVerified) {
          throw const AppException(
            'Your email is not verified yet. Open the link in your inbox or enter the 6-digit code.',
            type: AppErrorType.validation,
          );
        }
      }
      final prefs = await _prefs();
      await prefs.setBool(_rememberKey, true);
      await prefs.setBool(_onboardingKey, true);
      return patient;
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
    String? email,
    String? recoveryToken,
  }) async {
    final prefs = await _prefs();
    final targetEmail =
        (email != null && email.trim().isNotEmpty)
            ? email.trim()
            : prefs.getString(_recoveryEmailKey);
    if (targetEmail == null || targetEmail.isEmpty) {
      throw const AppException(
        'Recovery session expired. Please request a new reset link.',
        type: AppErrorType.unauthorized,
      );
    }
    final token = recoveryToken?.trim() ?? '';
    if (token.isEmpty) {
      throw const AppException(
        'Please enter the recovery code from your email, or click the link in your email.',
        type: AppErrorType.validation,
      );
    }
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/auth/reset-password',
        data: {
          'email': targetEmail,
          'recovery_token': token,
          'new_password': newPassword,
        },
      );
      await prefs.remove(_recoveryEmailKey);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    bool signOutOtherSessions = true,
  }) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/auth/change-password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
          'sign_out_other_sessions': signOutOtherSessions,
        },
      );
      final freshToken = res.data?['access_token'] as String?;
      if (freshToken != null && freshToken.isNotEmpty) {
        await _tokenStorage.saveAccessToken(freshToken);
      }
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> requestEmailChange({
    required String newEmail,
    String? currentPassword,
  }) async {
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/auth/change-email/request',
        data: {
          'new_email': newEmail.trim(),
          if (currentPassword != null && currentPassword.isNotEmpty)
            'current_password': currentPassword,
        },
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Patient> confirmEmailChange({
    required String newEmail,
    required String otpCode,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/auth/change-email/confirm',
        data: {
          'new_email': newEmail.trim(),
          'otp_code': otpCode.trim(),
        },
      );
      return patientFromJson(response.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> deleteAccount({
    String? currentPassword,
    String? reason,
    String? feedback,
  }) async {
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/account/deletion/requests',
        data: {
          if (currentPassword != null && currentPassword.isNotEmpty)
            'current_password': currentPassword,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
          if (feedback != null && feedback.isNotEmpty) 'feedback': feedback,
        },
      );
      await _tokenStorage.clearTokens();
      final prefs = await _prefs();
      await prefs.remove(_rememberKey);
      await clearPrivateUserCaches();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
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
  Future<Patient> uploadProfileAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename.isEmpty ? 'avatar.jpg' : filename,
        ),
      });
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/profile/avatar',
        data: formData,
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      return patientFromJson(response.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Patient> removeProfileAvatar() async {
    try {
      final response = await _client.dio.delete<Map<String, dynamic>>(
        '/profile/avatar',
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
      if (_googleInitFuture != null) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }
      await _tokenStorage.clearTokens();
      await clearPrivateUserCaches();
    }
  }
}
