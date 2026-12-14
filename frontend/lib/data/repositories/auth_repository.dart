import 'package:mediconnect/domain/models/patient.dart';

/// Contract for patient onboarding, authentication, profile, and family state.
///
/// Production compliance note: Replace mock implementation with Supabase Auth +
/// Python FastAPI endpoints; never store auth tokens in plain SharedPreferences.
abstract class AuthRepository {
  Future<bool> hasCompletedOnboarding();
  Future<void> completeOnboarding();
  Future<void> resetOnboarding();

  Future<Patient?> restoreSession();
  Future<Patient> signIn({
    required String email,
    required String password,
    bool rememberMe = true,
  });
  Future<Patient> signInWithGoogle();
  Future<Patient> signInAsDemo();

  Future<void> registerAccount({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  });

  Future<void> resendVerificationEmail(String email);
  Future<Patient?> checkEmailVerification({
    required String email,
    String? otpCode,
  });
  Future<Patient> verifyEmail({
    required String email,
    String? otpCode,
  });

  Future<void> requestPasswordReset(String email);
  Future<bool> hasValidRecoverySession();
  Future<void> confirmPasswordReset({
    required String newPassword,
    String? email,
    String? recoveryToken,
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    bool signOutOtherSessions = true,
  });

  Future<void> requestEmailChange({
    required String newEmail,
    String? currentPassword,
  });

  Future<Patient> confirmEmailChange({
    required String newEmail,
    required String otpCode,
  });

  Future<void> deleteAccount({
    String? currentPassword,
    String? reason,
    String? feedback,
  });

  Future<Patient> updateProfile({
    required String fullName,
    required String phone,
    required String bloodGroup,
    required List<String> allergies,
    DateTime? dateOfBirth,
    String? gender,
  });

  Future<Patient> uploadProfileAvatar({
    required List<int> bytes,
    required String filename,
  });

  Future<Patient> removeProfileAvatar();

  Future<Patient> addFamilyMember(FamilyMember member);
  Future<Patient> removeFamilyMember(String memberId);

  Future<void> signOut();
}
