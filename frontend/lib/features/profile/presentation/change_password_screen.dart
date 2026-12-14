import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/change_password_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _PasswordStrength { empty, weak, fair, good, strong }

/// Dedicated Change Password screen with live 4-segment strength meter,
/// requirement checklist, session sign-out option, and confirmation flow.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  static const String _authProviderKey = 'healora_auth_provider';
  static const Set<String> _commonWeakPasswords = {
    'password123',
    'password1234',
    'password123456',
    '123456789012',
    'qwertyuiop12',
    'admin1234567',
    'healora12345',
    'letmein12345',
    'welcome12345',
  };

  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _isGoogleSignIn = false;
  bool _isLoadingPrefs = true;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _signOutOtherSessions = true;

  bool _isSubmitting = false;
  bool _updatedSuccessfully = false;
  bool _isOffline = false;
  bool _rateLimited = false;
  bool _allowPopOnce = false;

  String? _currentFieldError;
  String? _newFieldError;
  String? _requestErrorBanner;

  @override
  void initState() {
    super.initState();
    _loadProvider();
  }

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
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

  bool get _hasAnyInput =>
      _currentController.text.isNotEmpty ||
      _newController.text.isNotEmpty ||
      _confirmController.text.isNotEmpty;

  bool get _hasMinLength => _newController.text.length >= 12;

  bool get _differsFromCurrent {
    final next = _newController.text;
    if (next.isEmpty) return false;
    return next != _currentController.text;
  }

  bool get _isNotCommon {
    final next = _newController.text.trim().toLowerCase();
    if (next.isEmpty) return false;
    return !_commonWeakPasswords.contains(next);
  }

  bool get _passwordsMatch {
    final next = _newController.text;
    final confirm = _confirmController.text;
    return next.isNotEmpty && confirm.isNotEmpty && next == confirm;
  }

  _PasswordStrength _evaluateStrength(String value) {
    if (value.isEmpty) return _PasswordStrength.empty;
    final lower = value.trim().toLowerCase();
    if (_commonWeakPasswords.contains(lower) || value.length < 8) {
      return _PasswordStrength.weak;
    }
    var score = 0;
    if (value.length >= 12) score++;
    if (value.length >= 16) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[a-z]').hasMatch(value)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;

    if (score <= 1) return _PasswordStrength.weak;
    if (score == 2) return _PasswordStrength.fair;
    if (score == 3) return _PasswordStrength.good;
    return _PasswordStrength.strong;
  }

  bool get _canSubmit {
    if (_isSubmitting || _isOffline || _rateLimited) return false;
    if (_currentController.text.isEmpty) return false;
    if (!_hasMinLength || !_differsFromCurrent || !_isNotCommon) return false;
    if (!_passwordsMatch) return false;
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
    if (_isSubmitting) return;
    if (!_updatedSuccessfully && _hasAnyInput) {
      final discard = await showDiscardPasswordChangesSheet(context);
      if (!discard || !mounted) return;
    }
    _allowPopOnce = true;
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _handleForgotPassword(Patient patient) async {
    if (_hasAnyInput) {
      final go = await showResetPasswordFlowSheet(context);
      if (!go || !mounted) return;
    }
    _allowPopOnce = true;
    if (!mounted) return;
    context.push('/forgot-password');
  }

  Future<void> _submitPasswordUpdate() async {
    setState(() {
      _currentFieldError = null;
      _newFieldError = null;
      _requestErrorBanner = null;
    });

    final current = _currentController.text;
    final next = _newController.text;
    if (!_isNotCommon) {
      setState(() {
        _newFieldError =
            'Choose a password that has not been identified as compromised.';
      });
      return;
    }
    if (current == next) {
      setState(() {
        _newFieldError =
            'New password must differ from the current password.';
      });
      return;
    }

    final confirmed = await showUpdatePasswordConfirmationSheet(
      context,
      signOutOtherSessions: _signOutOtherSessions,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(authControllerProvider.notifier).changePassword(
            currentPassword: current,
            newPassword: next,
          );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _updatedSuccessfully = true;
        _isOffline = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      final msgLower = e.message.toLowerCase();
      setState(() {
        _isSubmitting = false;
        if (e.type == AppErrorType.network) {
          _isOffline = true;
          _requestErrorBanner =
              "Unable to update your password. We couldn't complete your request. Please try again.";
        } else if (msgLower.contains('current password') ||
            msgLower.contains('incorrect')) {
          _currentFieldError = 'The current password is incorrect.';
        } else if (msgLower.contains('differ') || msgLower.contains('same')) {
          _newFieldError =
              'New password must differ from the current password.';
        } else if (msgLower.contains('too many')) {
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
            "Unable to update your password. We couldn't complete your request. Please try again.";
      });
    }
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

    if (_updatedSuccessfully) {
      return Scaffold(
        body: SafeArea(
          child: _PasswordUpdatedSuccessView(
            signOutOtherSessions: _signOutOtherSessions,
            isDark: isDark,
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

    if (_isGoogleSignIn) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _PasswordTopBar(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                textTheme: textTheme,
                onBack: () => Navigator.of(context).maybePop(),
                onCancel: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: _GoogleAuthPasswordView(
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  isDark: isDark,
                  onBackToSecurity: () => Navigator.of(context).maybePop(),
                  onManageGoogle: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Manage your Google password at myaccount.google.com/security.',
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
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
              ? _buildTabletBody(
                  context: context,
                  patient: patient,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                )
              : _buildMobileBody(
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

  Widget _buildMobileBody({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      children: [
        _PasswordTopBar(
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
                    LucideIcons.shield,
                    size: 26,
                    color: primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "Let's secure your account.",
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose a strong, unique password to help protect your Healora account and personal information.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              if (_isOffline) ...[
                _WarningNoticeBanner(
                  title:
                      'An internet connection is required to update your password.',
                  isDark: isDark,
                ),
                const SizedBox(height: 12),
              ],
              if (_rateLimited) ...[
                _WarningNoticeBanner(
                  title: 'Too many attempts. Please wait before trying again.',
                  subtitle:
                      'Verification is temporarily paused to protect your account.',
                  isDark: isDark,
                ),
                const SizedBox(height: 12),
              ],
              if (_requestErrorBanner != null) ...[
                _UpdateErrorBanner(
                  message: _requestErrorBanner!,
                  isDark: isDark,
                  onRetry: _submitPasswordUpdate,
                ),
                const SizedBox(height: 12),
              ],
              _IdentitySummaryCard(
                patient: patient,
                initials: _initials(patient),
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 14),
              _buildFormCard(
                patient: patient,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
              ),
              const SizedBox(height: 14),
              _StrongerPasswordTipCard(
                isDark: isDark,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onLearnMore: () => showPasswordSafetyTipsSheet(context),
              ),
              const SizedBox(height: 14),
              _OtherSessionsToggleCard(
                value: _signOutOtherSessions,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onChanged: (v) => setState(() => _signOutOtherSessions = v),
              ),
            ],
          ),
        ),
        _PasswordBottomBar(
          canSubmit: _canSubmit,
          isSubmitting: _isSubmitting,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onSubmit: _submitPasswordUpdate,
          onCancel: _handleCancelOrBack,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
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
                      'Change Password',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Let's secure your account.",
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
                      _IdentitySummaryCard(
                        patient: patient,
                        initials: _initials(patient),
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 16),
                      _StrongerPasswordTipCard(
                        isDark: isDark,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onLearnMore: () => showPasswordSafetyTipsSheet(context),
                      ),
                      const SizedBox(height: 16),
                      _OtherSessionsToggleCard(
                        value: _signOutOtherSessions,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onChanged: (v) =>
                            setState(() => _signOutOtherSessions = v),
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
                        _WarningNoticeBanner(
                          title:
                              'An internet connection is required to update your password.',
                          isDark: isDark,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_requestErrorBanner != null) ...[
                        _UpdateErrorBanner(
                          message: _requestErrorBanner!,
                          isDark: isDark,
                          onRetry: _submitPasswordUpdate,
                        ),
                        const SizedBox(height: 14),
                      ],
                      _buildFormCard(
                        patient: patient,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        textTheme: textTheme,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('changePasswordSubmitButton'),
                        onPressed: _canSubmit ? _submitPasswordUpdate : null,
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
                            : const Icon(LucideIcons.shieldCheck, size: 18),
                        label: Text(
                          _isSubmitting
                              ? 'Updating Password...'
                              : 'Update Password',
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

  Widget _buildFormCard({
    required Patient patient,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final strength = _evaluateStrength(_newController.text);
    final confirmNonEmpty = _confirmController.text.isNotEmpty;
    final mismatchError = confirmNonEmpty && !_passwordsMatch;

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
            'Update your password.',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          const Text(
            'Current Password *',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('changePasswordCurrentField'),
            controller: _currentController,
            obscureText: _obscureCurrent,
            onChanged: (_) => setState(() => _currentFieldError = null),
            decoration: InputDecoration(
              hintText: 'Enter your current password',
              prefixIcon: const Icon(LucideIcons.lock, size: 17),
              errorText: _currentFieldError,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureCurrent ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 18,
                ),
                onPressed: () =>
                    setState(() => _obscureCurrent = !_obscureCurrent),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _handleForgotPassword(patient),
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                minimumSize: const Size(0, 32),
              ),
              child: const Text(
                'Forgot Password?',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'New Password *',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('changePasswordNewField'),
            controller: _newController,
            obscureText: _obscureNew,
            onChanged: (_) => setState(() => _newFieldError = null),
            decoration: InputDecoration(
              hintText: 'Enter your new password',
              prefixIcon: const Icon(LucideIcons.keyRound, size: 17),
              errorText: _newFieldError,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureNew ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 18,
                ),
                onPressed: () => setState(() => _obscureNew = !_obscureNew),
              ),
            ),
          ),
          if (strength != _PasswordStrength.empty) ...[
            const SizedBox(height: 10),
            _StrengthMeter(
              strength: strength,
              isDark: isDark,
              subtleText: subtleText,
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:
                  isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Password requirements.',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                _RequirementRow(
                  met: _hasMinLength,
                  text: 'At least 12 characters',
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                ),
                const SizedBox(height: 5),
                _RequirementRow(
                  met: _differsFromCurrent,
                  text: 'Must differ from the current password',
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                ),
                const SizedBox(height: 5),
                _RequirementRow(
                  met: _isNotCommon && _hasMinLength,
                  text: 'Avoid common or easily guessed passwords',
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tip: Use a long and unique passphrase, or consider using a password manager.',
                  style: TextStyle(
                    fontSize: 11,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Confirm New Password *',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('changePasswordConfirmField'),
            controller: _confirmController,
            obscureText: _obscureConfirm,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Re-enter your new password',
              prefixIcon: const Icon(LucideIcons.lock, size: 17),
              errorText: mismatchError ? 'Passwords do not match.' : null,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 18,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
          ),
          if (confirmNonEmpty && _passwordsMatch) ...[
            const SizedBox(height: 6),
            Text(
              'Passwords match.',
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

class _PasswordTopBar extends StatelessWidget {
  const _PasswordTopBar({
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
                'Change Password',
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

class _IdentitySummaryCard extends StatelessWidget {
  const _IdentitySummaryCard({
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
                    Text(
                      'Patient account',
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                    if (patient.isEmailVerified)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3E3A)
                              : const Color(0xFFE6F7F4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.circleCheck,
                              size: 11,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Verified Email',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: primaryColor,
                              ),
                            ),
                          ],
                        ),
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

class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({
    required this.strength,
    required this.isDark,
    required this.subtleText,
  });

  final _PasswordStrength strength;
  final bool isDark;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    final (bars, label, color) = switch (strength) {
      _PasswordStrength.empty => (0, '', subtleText),
      _PasswordStrength.weak => (1, 'Weak', AppColors.error),
      _PasswordStrength.fair => (2, 'Fair', AppColors.warning),
      _PasswordStrength.good => (3, 'Good', AppColors.secondary),
      _PasswordStrength.strong => (4, 'Strong', AppColors.primary),
    };
    final trackColor =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < bars ? color : trackColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              if (i != 3) const SizedBox(width: 5),
            ],
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Text(
              'Password strength',
              style: TextStyle(fontSize: 11, color: subtleText),
            ),
            const Spacer(),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({
    required this.met,
    required this.text,
    required this.primaryColor,
    required this.subtleText,
  });

  final bool met;
  final String text;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          size: 15,
          color: met ? primaryColor : subtleText,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: met ? FontWeight.w600 : FontWeight.w400,
              color: met ? primaryColor : subtleText,
            ),
          ),
        ),
      ],
    );
  }
}

class _StrongerPasswordTipCard extends StatelessWidget {
  const _StrongerPasswordTipCard({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onLearnMore,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onLearnMore;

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
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 17,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'A stronger password, a safer account.',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  "Use a password you haven't used for other accounts. Never share your password or verification codes.",
                  style: TextStyle(
                    fontSize: 12,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: onLearnMore,
                  child: Text(
                    'Learn More',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                      decoration: TextDecoration.underline,
                    ),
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

class _OtherSessionsToggleCard extends StatelessWidget {
  const _OtherSessionsToggleCard({
    required this.value,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onChanged,
  });

  final bool value;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Other signed-in sessions.',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  value
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: value ? primaryColor : borderColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sign out other sessions after updating my password.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Helps protect your account on other devices. Some existing access tokens may remain valid until they expire.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: subtleText,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordBottomBar extends StatelessWidget {
  const _PasswordBottomBar({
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
            key: const Key('changePasswordSubmitButton'),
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
                : const Icon(LucideIcons.shieldCheck, size: 18),
            label: Text(
              isSubmitting ? 'Updating Password...' : 'Update Password',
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

class _PasswordUpdatedSuccessView extends StatelessWidget {
  const _PasswordUpdatedSuccessView({
    required this.signOutOtherSessions,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onBackToSecurity,
  });

  final bool signOutOtherSessions;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onBackToSecurity;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 14),
          Text(
            'healora.',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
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
              LucideIcons.shieldCheck,
              size: 30,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Password updated successfully!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Your Healora account password has been updated. Use your new password the next time you sign in.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subtleText, height: 1.45),
          ),
          if (signOutOtherSessions) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Other signed-in sessions have been signed out.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
            ),
          ],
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

class _GoogleAuthPasswordView extends StatelessWidget {
  const _GoogleAuthPasswordView({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.isDark,
    required this.onBackToSecurity,
    required this.onManageGoogle,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final bool isDark;
  final VoidCallback onBackToSecurity;
  final VoidCallback onManageGoogle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.lock, size: 24, color: primaryColor),
          ),
          const SizedBox(height: 16),
          const Text(
            'You sign in with Google.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Your Healora account currently uses Google authentication. Manage your Google account password through your Google Account settings.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subtleText, height: 1.45),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: onBackToSecurity,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Back to Account & Security'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: onManageGoogle,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            child: const Text('Manage Google Account'),
          ),
        ],
      ),
    );
  }
}

class _UpdateErrorBanner extends StatelessWidget {
  const _UpdateErrorBanner({
    required this.message,
    required this.isDark,
    required this.onRetry,
  });

  final String message;
  final bool isDark;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.circleAlert,
                size: 17,
                color: AppColors.error,
              ),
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
          const SizedBox(height: 10),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(0, 34),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _WarningNoticeBanner extends StatelessWidget {
  const _WarningNoticeBanner({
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
            LucideIcons.triangleAlert,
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
                'All entered password values and cached data have been cleared.',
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
