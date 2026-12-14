import 'dart:convert';

import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/auth_repository.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(
    this._store, {
    TokenStorage? tokenStorage,
    SharedPreferences? preferences,
    this.delay = const Duration(milliseconds: 200),
  })  : _tokenStorage = tokenStorage ?? InMemoryTokenStorage(),
        _preferences = preferences;

  static const String _rememberKey = 'mediconnect_remember_session';
  static const String demoOtpCode = '123456';

  final MockDataStore _store;
  final TokenStorage _tokenStorage;
  final SharedPreferences? _preferences;
  final Duration delay;

  bool _onboardingCompleted = false;
  Patient? _pendingRegistration;
  bool _hasRecoverySession = false;

  Future<SharedPreferences> _prefs() async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<bool> hasCompletedOnboarding() async => _onboardingCompleted;

  @override
  Future<void> completeOnboarding() async {
    _onboardingCompleted = true;
  }

  @override
  Future<void> resetOnboarding() async {
    _onboardingCompleted = false;
  }

  @override
  Future<Patient?> restoreSession() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final prefs = await _prefs();
    final remember = prefs.getBool(_rememberKey) ?? true;
    if (!remember) {
      await _tokenStorage.clearTokens();
      return null;
    }
    final token = await _tokenStorage.readAccessToken();
    if (token != null && token.isNotEmpty) {
      return _store.demoPatient;
    }
    return null;
  }

  @override
  Future<Patient> signIn({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      throw const AppException(
        'Please enter your email address.',
        type: AppErrorType.validation,
      );
    }
    if (!trimmedEmail.contains('@') || !trimmedEmail.contains('.')) {
      throw const AppException(
        'Please enter a valid email address.',
        type: AppErrorType.validation,
      );
    }
    if (password.isEmpty) {
      throw const AppException(
        'Please enter your password.',
        type: AppErrorType.validation,
      );
    }
    if (password.length < 6) {
      throw const AppException(
        'Incorrect email or password. Please check your details and try again.',
        type: AppErrorType.unauthorized,
      );
    }

    final updated = _store.demoPatient.copyWith(
      email: trimmedEmail,
      isEmailVerified: true,
    );
    _store.demoPatient = updated;

    final prefs = await _prefs();
    await prefs.setBool(_rememberKey, rememberMe);
    _onboardingCompleted = true;
    await _tokenStorage.saveAccessToken('demo-jwt-${updated.id}');
    return updated;
  }

  @override
  Future<Patient> signInWithGoogle() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final updated = _store.demoPatient.copyWith(
      isEmailVerified: true,
    );
    _store.demoPatient = updated;

    final prefs = await _prefs();
    await prefs.setBool(_rememberKey, true);
    _onboardingCompleted = true;
    await _tokenStorage.saveAccessToken('demo-google-jwt-${updated.id}');
    return updated;
  }

  @override
  Future<Patient> signInAsDemo() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final prefs = await _prefs();
    await prefs.setBool(_rememberKey, true);
    _onboardingCompleted = true;
    await _tokenStorage.saveAccessToken('demo-jwt-${_store.demoPatient.id}');
    return _store.demoPatient;
  }

  @override
  Future<void> registerAccount({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final trimmedName = fullName.trim();
    if (trimmedName.length < 2 || trimmedName.length > 80) {
      throw const AppException(
        'Full name must be between 2 and 80 characters.',
        type: AppErrorType.validation,
      );
    }
    final trimmedEmail = email.trim();
    if (!trimmedEmail.contains('@') || !trimmedEmail.contains('.')) {
      throw const AppException(
        'Please enter a valid email address.',
        type: AppErrorType.validation,
      );
    }
    if (password.length < 8 || password.length > 72) {
      throw const AppException(
        'Password must be between 8 and 72 characters.',
        type: AppErrorType.validation,
      );
    }

    _pendingRegistration = _store.demoPatient.copyWith(
      fullName: trimmedName,
      email: trimmedEmail,
      phone: phone.trim(),
      isEmailVerified: false,
      isProfileCompleted: false,
    );
    _store.demoPatient = _pendingRegistration!;
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
  }

  @override
  Future<Patient?> checkEmailVerification({
    required String email,
    String? otpCode,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (otpCode != null &&
        otpCode.trim().isNotEmpty &&
        otpCode.trim() != demoOtpCode) {
      throw const AppException(
        'Invalid verification code. Use 123456 in demo mode.',
        type: AppErrorType.validation,
      );
    }
    final targetEmail = email.trim().isNotEmpty
        ? email.trim()
        : _store.demoPatient.email;
    return (_pendingRegistration ??
            _store.demoPatient.copyWith(email: targetEmail))
        .copyWith(isEmailVerified: true);
  }

  @override
  Future<Patient> verifyEmail({
    required String email,
    String? otpCode,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (otpCode != null &&
        otpCode.trim().isNotEmpty &&
        otpCode.trim() != demoOtpCode) {
      throw const AppException(
        'Invalid verification code. Use 123456 in demo mode.',
        type: AppErrorType.validation,
      );
    }

    final patient = (_pendingRegistration ??
            _store.demoPatient.copyWith(email: email.trim()))
        .copyWith(isEmailVerified: true);
    _pendingRegistration = null;
    _store.demoPatient = patient;

    final prefs = await _prefs();
    await prefs.setBool(_rememberKey, true);
    _onboardingCompleted = true;
    await _tokenStorage.saveAccessToken('demo-jwt-${patient.id}');
    return patient;
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      throw const AppException(
        'Please enter your email address.',
        type: AppErrorType.validation,
      );
    }
    if (!trimmed.contains('@') || !trimmed.contains('.')) {
      throw const AppException(
        'Please enter a valid email address.',
        type: AppErrorType.validation,
      );
    }
    _hasRecoverySession = true;
  }

  @override
  Future<bool> hasValidRecoverySession() async => _hasRecoverySession;

  @override
  Future<void> confirmPasswordReset({
    required String newPassword,
    String? email,
    String? recoveryToken,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (!_hasRecoverySession) {
      throw const AppException(
        'Recovery link expired or unauthorized. Request a new reset link.',
        type: AppErrorType.unauthorized,
      );
    }
    if (newPassword.length < 8 || newPassword.length > 72) {
      throw const AppException(
        'Password must be between 8 and 72 characters.',
        type: AppErrorType.validation,
      );
    }
    _hasRecoverySession = false;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    bool signOutOtherSessions = true,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (currentPassword.length < 6) {
      throw const AppException(
        'The current password is incorrect.',
        type: AppErrorType.validation,
      );
    }
    if (currentPassword == newPassword) {
      throw const AppException(
        'New password must differ from the current password.',
        type: AppErrorType.validation,
      );
    }
    if (newPassword.length < 12 || newPassword.length > 72) {
      throw const AppException(
        'Password must be between 12 and 72 characters.',
        type: AppErrorType.validation,
      );
    }
  }

  @override
  Future<void> requestEmailChange({
    required String newEmail,
    String? currentPassword,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final normalized = newEmail.trim().toLowerCase();
    if (normalized == _store.demoPatient.email.trim().toLowerCase()) {
      throw const AppException(
        'New email must differ from your current registered email.',
        type: AppErrorType.validation,
      );
    }
    if (currentPassword != null && currentPassword.length < 6) {
      throw const AppException(
        'The current password is incorrect.',
        type: AppErrorType.validation,
      );
    }
  }

  @override
  Future<Patient> confirmEmailChange({
    required String newEmail,
    required String otpCode,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (otpCode.trim() != demoOtpCode) {
      throw const AppException(
        'Invalid verification code. Please check and try again.',
        type: AppErrorType.validation,
      );
    }
    final updated = _store.demoPatient.copyWith(
      email: newEmail.trim().toLowerCase(),
      isEmailVerified: true,
    );
    _store.demoPatient = updated;
    return updated;
  }

  @override
  Future<void> deleteAccount({
    String? currentPassword,
    String? reason,
    String? feedback,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (currentPassword != null && currentPassword.length < 6) {
      throw const AppException(
        'The password you entered is incorrect. Please try again.',
        type: AppErrorType.validation,
      );
    }
    await _tokenStorage.clearTokens();
    final prefs = await _prefs();
    await prefs.remove(_rememberKey);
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
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fullName.trim().length < 2) {
      throw const AppException(
        'Name must be at least 2 characters.',
        type: AppErrorType.validation,
      );
    }
    if (dateOfBirth != null && dateOfBirth.isAfter(DateTime.now())) {
      throw const AppException(
        'Date of birth cannot be in the future.',
        type: AppErrorType.validation,
      );
    }
    _store.demoPatient = _store.demoPatient.copyWith(
      fullName: fullName.trim(),
      phone: phone.trim(),
      bloodGroup: bloodGroup.trim(),
      allergies: allergies,
      dateOfBirth: dateOfBirth,
      gender: gender,
      isProfileCompleted: true,
    );
    return _store.demoPatient;
  }

  @override
  Future<Patient> uploadProfileAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (bytes.isEmpty) {
      throw const AppException(
        'Selected image file is empty.',
        type: AppErrorType.validation,
      );
    }
    if (bytes.length > 2 * 1024 * 1024) {
      throw const AppException(
        'Profile photo must be 2 MB or smaller.',
        type: AppErrorType.validation,
      );
    }
    final lower = filename.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
    final encoded = base64Encode(bytes);
    _store.demoPatient = _store.demoPatient.copyWith(
      avatarUrl: 'data:$mime;base64,$encoded',
    );
    return _store.demoPatient;
  }

  @override
  Future<Patient> removeProfileAvatar() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    _store.demoPatient = _store.demoPatient.copyWith(clearAvatar: true);
    return _store.demoPatient;
  }

  @override
  Future<Patient> addFamilyMember(FamilyMember member) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (member.fullName.trim().length < 2) {
      throw const AppException(
        'Family member name is required.',
        type: AppErrorType.validation,
      );
    }
    _store.demoPatient = _store.demoPatient.copyWith(
      familyMembers: [..._store.demoPatient.familyMembers, member],
    );
    return _store.demoPatient;
  }

  @override
  Future<Patient> removeFamilyMember(String memberId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    _store.demoPatient = _store.demoPatient.copyWith(
      familyMembers: _store.demoPatient.familyMembers
          .where((m) => m.id != memberId)
          .toList(),
    );
    return _store.demoPatient;
  }

  @override
  Future<void> signOut() async {
    await _tokenStorage.clearTokens();
  }
}
