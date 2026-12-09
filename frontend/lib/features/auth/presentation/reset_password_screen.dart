import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';
import 'package:mediconnect/core/widgets/password_strength_indicator.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

enum _RecoveryLinkState {
  loading,
  valid,
  expired,
  invalid,
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({
    super.key,
    this.isInvalidLink = false,
    this.email,
    this.recoveryToken,
  });

  final bool isInvalidLink;
  final String? email;
  final String? recoveryToken;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  _RecoveryLinkState _linkState = _RecoveryLinkState.loading;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _hasAttemptedSubmit = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _hasPresetToken =>
      widget.recoveryToken != null && widget.recoveryToken!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_hasPresetToken) {
      _tokenController.text = widget.recoveryToken!.trim();
    }
    _checkSession();
  }

  Future<void> _checkSession() async {
    if (widget.isInvalidLink) {
      if (mounted) setState(() => _linkState = _RecoveryLinkState.invalid);
      return;
    }
    if (_hasPresetToken) {
      if (mounted) setState(() => _linkState = _RecoveryLinkState.valid);
      return;
    }
    final valid = await ref
        .read(authControllerProvider.notifier)
        .hasValidRecoverySession();
    if (mounted) {
      setState(
        () => _linkState =
            valid ? _RecoveryLinkState.valid : _RecoveryLinkState.expired,
      );
    }
  }

  @override
  void dispose() {
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _isPasswordLengthValid {
    final len = _passwordController.text.length;
    return len >= 8 && len <= 72;
  }

  bool get _doPasswordsMatch =>
      _confirmController.text.isNotEmpty &&
      _confirmController.text == _passwordController.text &&
      _isPasswordLengthValid;

  bool get _showLiveMismatch =>
      _confirmController.text.isNotEmpty &&
      _confirmController.text != _passwordController.text;

  Future<void> _submit() async {
    setState(() {
      _hasAttemptedSubmit = true;
      _errorMessage = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(authControllerProvider.notifier).confirmPasswordReset(
            newPassword: _passwordController.text,
            email: widget.email,
            recoveryToken: _tokenController.text.trim().isEmpty
                ? null
                : _tokenController.text.trim(),
          );
      if (mounted) context.go('/reset-success');
    } on AppException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Unable to reset your password. Please check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    if (_linkState == _RecoveryLinkState.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _handleBack,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurface
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      const HealoraBrandHeader(),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_linkState == _RecoveryLinkState.expired ||
                      _linkState == _RecoveryLinkState.invalid)
                    _buildLinkErrorState(
                      context,
                      isExpired: _linkState == _RecoveryLinkState.expired,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                      textTheme: textTheme,
                    )
                  else
                    _buildFormState(
                      context,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                      textTheme: textTheme,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLinkErrorState(
    BuildContext context, {
    required bool isExpired,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final badgeColor = isExpired ? AppColors.warning : AppColors.error;
    final badgeIcon =
        isExpired ? Icons.schedule_rounded : Icons.link_off_rounded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SizedBox(
            width: 124,
            height: 124,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Icon(
                    LucideIcons.shieldAlert,
                    size: 34,
                    color: subtleText,
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(badgeIcon, size: 15, color: badgeColor),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          isExpired ? 'SESSION EXPIRED' : 'INVALID LINK',
          textAlign: TextAlign.center,
          style: textTheme.labelMedium?.copyWith(
            color: badgeColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isExpired ? 'Reset link expired' : 'Invalid reset link',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isExpired
              ? 'This password reset link has expired. Request a new link to continue.'
              : 'This password reset link is invalid or has already been used. Please request a new link.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: subtleText,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 26),
        FilledButton(
          key: const Key('requestNewResetLinkButton'),
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: () => context.go('/forgot-password'),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Request New Reset Link',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          onPressed: () => context.go('/login'),
          child: const Text('Back to Login'),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.shieldCheck,
                size: 17,
                color: subtleText,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isExpired ? 'Security notice' : 'Single-use links',
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isExpired
                          ? 'For your protection, password reset links expire after a short period.'
                          : 'Each password reset link can only be used once. Request a fresh link if needed.',
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormState(
    BuildContext context, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final hasValidationIssue = _hasAttemptedSubmit &&
        (!_isPasswordLengthValid ||
            _confirmController.text != _passwordController.text);
    final hasNetworkError = _errorMessage != null;

    final (badgeColor, badgeIcon) = hasNetworkError
        ? (AppColors.error, Icons.wifi_off_rounded)
        : (hasValidationIssue || _showLiveMismatch)
            ? (AppColors.error, Icons.error_outline_rounded)
            : (primaryColor, LucideIcons.keyRound);

    final headlineColor = isDark ? Colors.white : AppColors.textPrimary;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              width: 124,
              height: 124,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primary.withValues(alpha: 0.16)
                          : const Color(0xFFD6F7EE),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: Icon(
                      LucideIcons.lockKeyhole,
                      size: 34,
                      color: primaryColor,
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: borderColor),
                      ),
                      child: Icon(badgeIcon, size: 15, color: badgeColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'SECURE YOUR ACCOUNT',
            style: textTheme.labelMedium?.copyWith(
              color: primaryColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              text: 'Create a ',
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: headlineColor,
              ),
              children: [
                TextSpan(
                  text: 'new password',
                  style: TextStyle(color: primaryColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose a strong password to keep your Healora account safe and secure.',
            style: textTheme.bodyMedium?.copyWith(
              color: subtleText,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          if (!_hasPresetToken) ...[
            Text(
              'Recovery code from email',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('recoveryCodeField'),
              controller: _tokenController,
              enabled: !_isSubmitting,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {
                if (_errorMessage != null) _errorMessage = null;
              }),
              decoration: const InputDecoration(
                hintText: 'Paste recovery code (if not clicking email link)',
                prefixIcon: Icon(LucideIcons.keyRound, size: 19),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            'New password',
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('newPasswordField'),
            controller: _passwordController,
            enabled: !_isSubmitting,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {
              if (_errorMessage != null) _errorMessage = null;
            }),
            decoration: InputDecoration(
              hintText: 'Enter your new password',
              prefixIcon: const Icon(LucideIcons.lock, size: 19),
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
              ),
            ),
            validator: (v) {
              final s = v ?? '';
              if (s.length < 8 || s.length > 72) {
                return 'Password must be between 8 and 72 characters.';
              }
              return null;
            },
          ),
          if (_passwordController.text.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Must be at least 8 characters with uppercase, lowercase, number and symbol.',
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          ] else
            PasswordStrengthIndicator(password: _passwordController.text),
          const SizedBox(height: 16),
          Text(
            'Confirm new password',
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('confirmNewPasswordField'),
            controller: _confirmController,
            enabled: !_isSubmitting,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {
              if (_errorMessage != null) _errorMessage = null;
            }),
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Re-enter your new password',
              prefixIcon: const Icon(LucideIcons.lock, size: 19),
              suffixIcon: IconButton(
                tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
              ),
            ),
            validator: (v) {
              final s = v ?? '';
              if (s.isEmpty) return 'Please confirm your new password.';
              if (s != _passwordController.text) {
                return 'Passwords do not match.';
              }
              return null;
            },
          ),
          if (_doPasswordsMatch) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 14,
                  color: primaryColor,
                ),
                const SizedBox(width: 6),
                Text(
                  'Passwords match',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ] else if (_showLiveMismatch) ...[
            const SizedBox(height: 6),
            const Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 14,
                  color: AppColors.error,
                ),
                SizedBox(width: 6),
                Text(
                  'Passwords do not match',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF3E1818) : AppColors.errorBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: isDark
                        ? const Color(0xFFFCA5A5)
                        : AppColors.errorText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : AppColors.errorText,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          FilledButton(
            key: const Key('confirmResetPasswordButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: _isSubmitting ? null : _submit,
            child: _isSubmitting
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Resetting password...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasNetworkError) ...[
                        const Icon(Icons.refresh_rounded, size: 18),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          hasNetworkError ? 'Try Again' : 'Reset Password',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!hasNetworkError) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ],
                  ),
          ),
          if (_passwordController.text.isEmpty && _errorMessage == null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3E3A)
                    : AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: primaryColor.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.shieldCheck,
                    size: 18,
                    color: primaryColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Keep your account protected',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "Choose a password you haven't used before for better security.",
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: _isSubmitting ? null : () => context.go('/login'),
              child: Text(
                'Cancel and return to Login',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
