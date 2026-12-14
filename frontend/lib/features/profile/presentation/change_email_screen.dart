import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/change_email_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Multi-step Change Email Address workflow (1. Update Email, 2. Verify Email,
/// 3. Complete) matching the Figma design system.
class ChangeEmailScreen extends ConsumerStatefulWidget {
  const ChangeEmailScreen({super.key});

  @override
  ConsumerState<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends ConsumerState<ChangeEmailScreen> {
  static const String _authProviderKey = 'healora_auth_provider';
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final TextEditingController _newEmailController = TextEditingController();
  final TextEditingController _confirmEmailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  bool _isGoogleSignIn = false;
  bool _isLoadingPrefs = true;

  int _currentStep = 1; // 1 = Update Email, 2 = Verify Email, 3 = Complete
  bool _isSubmitting = false;
  bool _isVerifyingCode = false;
  bool _isOffline = false;
  bool _rateLimited = false;
  bool _allowPopOnce = false;

  String? _requestErrorBanner;
  String? _otpErrorText;
  String? _pendingNewEmail;
  String? _verifiedPassword;

  Timer? _resendTimer;
  int _resendSeconds = 0;

  @override
  void initState() {
    super.initState();
    _loadProvider();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _newEmailController.dispose();
    _confirmEmailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _loadProvider() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _isGoogleSignIn = prefs.getString(_authProviderKey) == 'google';
        _isLoadingPrefs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingPrefs = false);
    }
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  bool get _hasAnyInput =>
      _newEmailController.text.isNotEmpty ||
      _confirmEmailController.text.isNotEmpty;

  String _trimmedNewEmail() => _newEmailController.text.trim().toLowerCase();
  String _trimmedConfirmEmail() =>
      _confirmEmailController.text.trim().toLowerCase();

  String? _validateNewEmail(Patient patient) {
    final val = _trimmedNewEmail();
    if (val.isEmpty) return null;
    if (!_emailRegex.hasMatch(val)) {
      return 'Enter a valid email address.';
    }
    if (val == patient.email.trim().toLowerCase()) {
      return 'New email must differ from your current registered email.';
    }
    return null;
  }

  bool _emailsMatch() {
    final next = _trimmedNewEmail();
    final confirm = _trimmedConfirmEmail();
    return next.isNotEmpty && confirm.isNotEmpty && next == confirm;
  }

  bool _canSubmitStep1(Patient patient) {
    if (_isSubmitting || _isOffline || _rateLimited) return false;
    final val = _trimmedNewEmail();
    if (val.isEmpty || _validateNewEmail(patient) != null) return false;
    if (!_emailsMatch()) return false;
    return true;
  }

  String _initials(Patient patient) {
    final parts = patient.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _handleCancelOrBack() async {
    if (_isSubmitting || _isVerifyingCode) return;
    if (_currentStep == 1 && _hasAnyInput) {
      final discard = await showDiscardEmailChangesSheet(context);
      if (!discard || !mounted) return;
    } else if (_currentStep == 2) {
      final cancel = await showCancelEmailChangeSheet(context);
      if (!cancel || !mounted) return;
    }
    _allowPopOnce = true;
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _startVerificationFlow(Patient patient) async {
    setState(() => _requestErrorBanner = null);
    final authTokenOrPw = await showVerifyEmailChangeIdentitySheet(
      context,
      isGoogleSignIn: _isGoogleSignIn,
    );
    if (authTokenOrPw == null || !mounted) return;

    final nextEmail = _trimmedNewEmail();
    final confirmed = await showConfirmEmailChangeSheet(
      context,
      currentEmail: patient.email,
      newEmail: nextEmail,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _isSubmitting = true;
      _requestErrorBanner = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).requestEmailChange(
            newEmail: nextEmail,
            currentPassword: _isGoogleSignIn ? null : authTokenOrPw,
          );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _isOffline = false;
        _pendingNewEmail = nextEmail;
        _verifiedPassword = _isGoogleSignIn ? null : authTokenOrPw;
        _otpController.clear();
        _otpErrorText = null;
        _currentStep = 2;
      });
      _startResendCooldown();
    } on AppException catch (e) {
      if (!mounted) return;
      final lower = e.message.toLowerCase();
      setState(() {
        _isSubmitting = false;
        if (e.type == AppErrorType.network) {
          _isOffline = true;
        } else if (lower.contains('too many')) {
          _rateLimited = true;
        } else {
          _requestErrorBanner = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _requestErrorBanner =
            "We couldn't use this email address. Try another address or contact support.";
      });
    }
  }

  Future<void> _resendVerificationCode() async {
    final targetEmail = _pendingNewEmail;
    if (targetEmail == null || _resendSeconds > 0 || _isVerifyingCode) return;
    setState(() {
      _otpErrorText = null;
      _requestErrorBanner = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).requestEmailChange(
            newEmail: targetEmail,
            currentPassword: _verifiedPassword,
          );
      if (!mounted) return;
      _startResendCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification code resent to $targetEmail.'),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _otpErrorText = e.message);
    }
  }

  Future<void> _confirmCode() async {
    final targetEmail = _pendingNewEmail;
    final code = _otpController.text.trim();
    if (targetEmail == null) return;
    if (code.length < 6) {
      setState(() {
        _otpErrorText = 'Enter the 6-digit verification code sent to $targetEmail.';
      });
      return;
    }

    setState(() {
      _isVerifyingCode = true;
      _otpErrorText = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).confirmEmailChange(
            newEmail: targetEmail,
            otpCode: code,
          );
      if (!mounted) return;
      _resendTimer?.cancel();
      setState(() {
        _isVerifyingCode = false;
        _currentStep = 3;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _isVerifyingCode = false;
        _otpErrorText = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isVerifyingCode = false;
        _otpErrorText =
            'Invalid verification code. Please check and try again.';
      });
    }
  }

  Future<void> _useDifferentEmail() async {
    final switchEmail = await showUseDifferentEmailSheet(context);
    if (!switchEmail || !mounted) return;
    _resendTimer?.cancel();
    setState(() {
      _currentStep = 1;
      _otpController.clear();
      _otpErrorText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;

    if (_isLoadingPrefs) {
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    if (patient == null) {
      return Scaffold(
        body: SafeArea(
          child: _ExpiredSessionCard(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onSignInAgain: () => context.go('/sign-in'),
          ),
        ),
      );
    }

    if (_currentStep == 3) {
      return Scaffold(
        body: SafeArea(
          child: _EmailUpdatedCompleteView(
            newEmail: _pendingNewEmail ?? patient.email,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onBackToSecurity: () {
              _allowPopOnce = true;
              Navigator.of(context).pop(true);
            },
          ),
        ),
      );
    }

    if (_currentStep == 2) {
      return PopScope(
        canPop: _allowPopOnce,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          await _handleCancelOrBack();
        },
        child: Scaffold(
          body: SafeArea(
            child: _VerifyNewEmailStepView(
              currentEmail: patient.email,
              newEmail: _pendingNewEmail ?? '',
              otpController: _otpController,
              otpErrorText: _otpErrorText,
              isVerifying: _isVerifyingCode,
              resendSeconds: _resendSeconds,
              isDark: isDark,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              primaryColor: primaryColor,
              subtleText: subtleText,
              onVerify: _confirmCode,
              onResend: _resendVerificationCode,
              onUseDifferentEmail: _useDifferentEmail,
              onBackOrCancel: _handleCancelOrBack,
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: _allowPopOnce || !_hasAnyInput,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleCancelOrBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: isTablet
              ? _buildTabletStep1(
                  context: context,
                  patient: patient,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                )
              : _buildMobileStep1(
                  context: context,
                  patient: patient,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                ),
        ),
      ),
    );
  }

  Widget _buildMobileStep1({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final canSubmit = _canSubmitStep1(patient);
    return Column(
      children: [
        _EmailTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          textTheme: textTheme,
          onBack: _handleCancelOrBack,
          onCancel: _handleCancelOrBack,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.mail,
                    size: 25,
                    color: primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Keep your account connected.',
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Update your email address to continue receiving important account information and securely accessing Healora.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              if (_isOffline) ...[
                _EmailWarningBanner(
                  title:
                      'You are offline. Verification requests require an internet connection.',
                  isDark: isDark,
                ),
                const SizedBox(height: 12),
              ],
              if (_rateLimited) ...[
                _EmailWarningBanner(
                  title: 'Too many verification attempts.',
                  subtitle:
                      'Please wait before requesting another email change.',
                  isDark: isDark,
                ),
                const SizedBox(height: 12),
              ],
              if (_requestErrorBanner != null) ...[
                _EmailErrorBanner(
                  message: _requestErrorBanner!,
                  isDark: isDark,
                ),
                const SizedBox(height: 12),
              ],
              _EmailIdentityCard(
                patient: patient,
                initials: _initials(patient),
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 12),
              _EmailStepperCard(
                currentStep: 1,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 14),
              _buildNewEmailFormCard(
                patient: patient,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                textTheme: textTheme,
              ),
              const SizedBox(height: 14),
              _VerificationRequiredCard(
                isDark: isDark,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 14),
              _WhatHappensCard(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
              ),
            ],
          ),
        ),
        _EmailBottomBar(
          canSubmit: canSubmit,
          isSubmitting: _isSubmitting,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onSubmit: () => _startVerificationFlow(patient),
          onCancel: _handleCancelOrBack,
        ),
      ],
    );
  }

  Widget _buildTabletStep1({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final canSubmit = _canSubmitStep1(patient);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
          child: Row(
            children: [
              _BackSquareButton(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onTap: _handleCancelOrBack,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Change Email Address',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Keep your account connected.',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: _handleCancelOrBack,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: borderColor),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _EmailIdentityCard(
                        patient: patient,
                        initials: _initials(patient),
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 14),
                      _EmailStepperCard(
                        currentStep: 1,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 14),
                      _VerificationRequiredCard(
                        isDark: isDark,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 14),
                      _WhatHappensCard(
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isOffline) ...[
                        _EmailWarningBanner(
                          title:
                              'You are offline. Verification requests require an internet connection.',
                          isDark: isDark,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_requestErrorBanner != null) ...[
                        _EmailErrorBanner(
                          message: _requestErrorBanner!,
                          isDark: isDark,
                        ),
                        const SizedBox(height: 14),
                      ],
                      _buildNewEmailFormCard(
                        patient: patient,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        textTheme: textTheme,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('changeEmailSubmitButton'),
                        onPressed:
                            canSubmit ? () => _startVerificationFlow(patient) : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(LucideIcons.mail, size: 18),
                        label: Text(
                          _isSubmitting
                              ? 'Sending Verification...'
                              : 'Update Email Address',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewEmailFormCard({
    required Patient patient,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required TextTheme textTheme,
  }) {
    final emailError = _validateNewEmail(patient);
    final confirmNonEmpty = _confirmEmailController.text.trim().isNotEmpty;
    final match = _emailsMatch();
    final mismatch = confirmNonEmpty && !match;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your new email address.',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          const Text(
            'New Email Address *',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('changeEmailNewField'),
            controller: _newEmailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            onChanged: (_) => setState(() => _requestErrorBanner = null),
            decoration: InputDecoration(
              hintText: 'Enter your new email address',
              prefixIcon: const Icon(LucideIcons.mail, size: 17),
              errorText: emailError,
              suffixIcon: _newEmailController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _newEmailController.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Confirm New Email Address *',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('changeEmailConfirmField'),
            controller: _confirmEmailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Re-enter your new email address',
              prefixIcon: const Icon(LucideIcons.mail, size: 17),
              errorText: mismatch ? 'Email addresses do not match.' : null,
              suffixIcon: _confirmEmailController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _confirmEmailController.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          if (confirmNonEmpty && match && emailError == null) ...[
            const SizedBox(height: 6),
            Text(
              'Email addresses match.',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: primaryColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmailTopBar extends StatelessWidget {
  const _EmailTopBar({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.textTheme,
    required this.onBack,
    required this.onCancel,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final TextTheme textTheme;
  final VoidCallback onBack;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _BackSquareButton(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Text(
                'Change Email Address',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: onCancel,
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(48, 36),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackSquareButton extends StatelessWidget {
  const _BackSquareButton({
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.arrow_back_rounded, size: 20),
        ),
      ),
    );
  }
}

class _EmailIdentityCard extends StatelessWidget {
  const _EmailIdentityCard({
    required this.patient,
    required this.initials,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final Patient patient;
  final String initials;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          PatientAvatar(
            radius: 22,
            avatarUrl: patient.avatarUrl,
            fallbackInitials: initials,
            backgroundColor: isDark
                ? const Color(0xFF0E3E3A)
                : const Color(0xFFE6F7F4),
            foregroundColor: primaryColor,
            initialsStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  patient.fullName,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  patient.email,
                  style: TextStyle(fontSize: 12, color: subtleText),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: patient.isEmailVerified
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFE6F7F4))
                            : (isDark
                                ? const Color(0xFF2B2110)
                                : const Color(0xFFFEF3C7)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        patient.isEmailVerified
                            ? 'Verified Email'
                            : 'Unverified Email',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: patient.isEmailVerified
                              ? primaryColor
                              : AppColors.warningText,
                        ),
                      ),
                    ),
                    Text(
                      'Patient account',
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmailStepperCard extends StatelessWidget {
  const _EmailStepperCard({
    required this.currentStep,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final int currentStep;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    Widget node(int step, String label) {
      final completed = currentStep > step;
      final active = currentStep == step;
      final bg = (completed || active)
          ? primaryColor
          : (isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9));
      final fg = (completed || active) ? Colors.white : subtleText;

      return Column(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: completed
                ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                : Text(
                    '$step',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: (completed || active) ? FontWeight.w700 : FontWeight.w500,
              color: (completed || active) ? primaryColor : subtleText,
            ),
          ),
        ],
      );
    }

    Widget connector(bool done) => Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.only(bottom: 18, left: 6, right: 6),
            color: done ? primaryColor : borderColor,
          ),
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          node(1, 'Update Email'),
          connector(currentStep > 1),
          node(2, 'Verify Email'),
          connector(currentStep > 2),
          node(3, 'Complete'),
        ],
      ),
    );
  }
}

class _VerificationRequiredCard extends StatelessWidget {
  const _VerificationRequiredCard({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF194B46) : const Color(0xFFB8EAE2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.mailCheck, size: 18, color: primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Verification is required.',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  "We'll ask you to confirm your email change before updating your account. Confirmation is required via verification code sent to your new email address.",
                  style: TextStyle(
                    fontSize: 12,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhatHappensCard extends StatelessWidget {
  const _WhatHappensCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What happens when you change your email?',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            '• Your new email becomes your registered account email after verification.\n'
            '• Your existing appointments and medical records remain associated with your account.\n'
            '• Future account communications use the confirmed email address.\n'
            '• You may need to sign in again.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _EmailBottomBar extends StatelessWidget {
  const _EmailBottomBar({
    required this.canSubmit,
    required this.isSubmitting,
    required this.surfaceColor,
    required this.borderColor,
    required this.onSubmit,
    required this.onCancel,
  });

  final bool canSubmit;
  final bool isSubmitting;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onSubmit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            key: const Key('changeEmailSubmitButton'),
            onPressed: canSubmit ? onSubmit : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(LucideIcons.mail, size: 18),
            label: Text(
              isSubmitting ? 'Sending Verification...' : 'Update Email Address',
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: isSubmitting ? null : onCancel,
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _VerifyNewEmailStepView extends StatelessWidget {
  const _VerifyNewEmailStepView({
    required this.currentEmail,
    required this.newEmail,
    required this.otpController,
    required this.otpErrorText,
    required this.isVerifying,
    required this.resendSeconds,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onVerify,
    required this.onResend,
    required this.onUseDifferentEmail,
    required this.onBackOrCancel,
  });

  final String currentEmail;
  final String newEmail;
  final TextEditingController otpController;
  final String? otpErrorText;
  final bool isVerifying;
  final int resendSeconds;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onVerify;
  final VoidCallback onResend;
  final VoidCallback onUseDifferentEmail;
  final VoidCallback onBackOrCancel;

  @override
  Widget build(BuildContext context) {
    final cooldownText = resendSeconds > 0
        ? 'Resend available in 00:${resendSeconds.toString().padLeft(2, '0')}'
        : 'Resend Verification';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        Center(
          child: Text(
            'healora.',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _EmailStepperCard(
          currentStep: 2,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 22),
        Center(
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.mailOpen, size: 26, color: primaryColor),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Check your email.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Enter the 6-digit verification code sent to $newEmail to complete the update.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: subtleText, height: 1.4),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Email Address',
                          style: TextStyle(fontSize: 11.5, color: subtleText),
                        ),
                        Text(
                          currentEmail,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFE6F7F4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Confirmed',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              Divider(height: 20, color: borderColor),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'New Email Address',
                          style: TextStyle(fontSize: 11.5, color: subtleText),
                        ),
                        Text(
                          newEmail,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF2B2110)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Confirmation required',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.warningText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('changeEmailOtpField'),
          controller: otpController,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: 6,
          ),
          decoration: InputDecoration(
            labelText: 'Verification Code',
            hintText: '482910',
            counterText: '',
            errorText: otpErrorText,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const Key('changeEmailVerifyOtpButton'),
          onPressed: isVerifying ? null : onVerify,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: isVerifying
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Verify'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: resendSeconds > 0 || isVerifying ? null : onResend,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
          ),
          child: Text(cooldownText),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: onUseDifferentEmail,
              child: const Text('Use Different Email'),
            ),
            Text('·', style: TextStyle(color: subtleText)),
            TextButton(
              onPressed: onBackOrCancel,
              child: const Text('Cancel Request'),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmailUpdatedCompleteView extends StatelessWidget {
  const _EmailUpdatedCompleteView({
    required this.newEmail,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onBackToSecurity,
  });

  final String newEmail;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onBackToSecurity;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        children: [
          Text(
            'healora.',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 14),
          _EmailStepperCard(
            currentStep: 3,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
          ),
          const Spacer(),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.mailCheck,
              size: 30,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Email updated successfully!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Your registered email address has been updated. Use your new email for future sign-ins where applicable.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subtleText, height: 1.45),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              newEmail,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
          const Spacer(),
          FilledButton(
            onPressed: onBackToSecurity,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: const Text('Back to Account & Security'),
          ),
        ],
      ),
    );
  }
}

class _EmailErrorBanner extends StatelessWidget {
  const _EmailErrorBanner({
    required this.message,
    required this.isDark,
  });

  final String message;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.circleAlert, size: 17, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmailWarningBanner extends StatelessWidget {
  const _EmailWarningBanner({
    required this.title,
    required this.isDark,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF7E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF5A4319) : const Color(0xFFF5D89A),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.hourglass,
            size: 16,
            color: AppColors.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warningText,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpiredSessionCard extends StatelessWidget {
  const _ExpiredSessionCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onSignInAgain,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onSignInAgain;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.lock, size: 32, color: AppColors.error),
              const SizedBox(height: 14),
              const Text(
                'Your session has expired.\nPlease sign in again.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Sign in again to continue managing your registered email address.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: subtleText),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: onSignInAgain,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                child: const Text('Sign In Again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
