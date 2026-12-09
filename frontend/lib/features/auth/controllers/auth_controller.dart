import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';

final onboardingControllerProvider =
    AsyncNotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
  retry: (_, _) => null,
);

class OnboardingController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() {
    return ref.read(authRepositoryProvider).hasCompletedOnboarding();
  }

  Future<void> completeOnboarding() async {
    await ref.read(authRepositoryProvider).completeOnboarding();
    state = const AsyncData(true);
  }

  Future<void> resetOnboarding() async {
    await ref.read(authRepositoryProvider).resetOnboarding();
    state = const AsyncData(false);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, Patient?>(
  AuthController.new,
  retry: (_, _) => null,
);

class AuthController extends AsyncNotifier<Patient?> {
  @override
  Future<Patient?> build() {
    return ref.read(authRepositoryProvider).restoreSession();
  }

  Future<Patient> signIn({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final patient = await repo.signIn(
      email: email,
      password: password,
      rememberMe: rememberMe,
    );
    state = AsyncData(patient);
    ref.invalidate(onboardingControllerProvider);
    return patient;
  }

  Future<Patient> signInWithGoogle() async {
    final patient = await ref.read(authRepositoryProvider).signInWithGoogle();
    state = AsyncData(patient);
    ref.invalidate(onboardingControllerProvider);
    return patient;
  }

  Future<Patient> signInAsDemo() async {
    final repo = ref.read(authRepositoryProvider);
    final patient = await repo.signInAsDemo();
    state = AsyncData(patient);
    ref.invalidate(onboardingControllerProvider);
    return patient;
  }

  Future<void> registerAccount({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  }) {
    return ref.read(authRepositoryProvider).registerAccount(
          fullName: fullName,
          email: email,
          password: password,
          phone: phone,
        );
  }

  Future<void> resendVerificationEmail(String email) {
    return ref.read(authRepositoryProvider).resendVerificationEmail(email);
  }

  Future<Patient?> checkEmailVerification({
    required String email,
    String? otpCode,
  }) {
    return ref.read(authRepositoryProvider).checkEmailVerification(
          email: email,
          otpCode: otpCode,
        );
  }

  Future<Patient> verifyEmail({
    required String email,
    String? otpCode,
  }) async {
    final patient = await ref.read(authRepositoryProvider).verifyEmail(
          email: email,
          otpCode: otpCode,
        );
    state = AsyncData(patient);
    ref.invalidate(onboardingControllerProvider);
    return patient;
  }

  Future<void> requestPasswordReset(String email) {
    return ref.read(authRepositoryProvider).requestPasswordReset(email);
  }

  Future<bool> hasValidRecoverySession() {
    return ref.read(authRepositoryProvider).hasValidRecoverySession();
  }

  Future<void> confirmPasswordReset({
    required String newPassword,
    String? email,
    String? recoveryToken,
  }) {
    return ref.read(authRepositoryProvider).confirmPasswordReset(
          newPassword: newPassword,
          email: email,
          recoveryToken: recoveryToken,
        );
  }

  Future<Patient> updateProfile({
    required String fullName,
    required String phone,
    required String bloodGroup,
    required List<String> allergies,
    DateTime? dateOfBirth,
    String? gender,
  }) async {
    final updated = await ref.read(authRepositoryProvider).updateProfile(
          fullName: fullName,
          phone: phone,
          bloodGroup: bloodGroup,
          allergies: allergies,
          dateOfBirth: dateOfBirth,
          gender: gender,
        );
    state = AsyncData(updated);
    return updated;
  }

  Future<Patient> uploadProfileAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    final updated = await ref.read(authRepositoryProvider).uploadProfileAvatar(
          bytes: bytes,
          filename: filename,
        );
    state = AsyncData(updated);
    return updated;
  }

  Future<Patient> removeProfileAvatar() async {
    final updated = await ref.read(authRepositoryProvider).removeProfileAvatar();
    state = AsyncData(updated);
    return updated;
  }

  Future<Patient> addFamilyMember(FamilyMember member) async {
    final updated =
        await ref.read(authRepositoryProvider).addFamilyMember(member);
    state = AsyncData(updated);
    return updated;
  }

  Future<Patient> removeFamilyMember(String memberId) async {
    final updated =
        await ref.read(authRepositoryProvider).removeFamilyMember(memberId);
    state = AsyncData(updated);
    return updated;
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(null);
  }
}
