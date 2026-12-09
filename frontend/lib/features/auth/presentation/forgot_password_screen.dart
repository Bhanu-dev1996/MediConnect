import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;
  bool _hasAttemptedSubmit = false;
  bool _linkRequested = false;
  bool _isSubmitting = false;
  bool _resentConfirmed = false;
  String? _errorMessage;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _isEmailValid => _emailRegex.hasMatch(_emailController.text.trim());

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _sendResetLink() async {
    setState(() {
      _hasAttemptedSubmit = true;
      _errorMessage = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .requestPasswordReset(_emailController.text.trim());
      if (mounted) {
        setState(() {
          _linkRequested = true;
          _resentConfirmed = false;
        });
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Unable to send reset link. Please check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _resendResetLink() async {
    if (_cooldownSeconds > 0 || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .requestPasswordReset(_emailController.text.trim());
      _startCooldown();
      if (mounted) setState(() => _resentConfirmed = true);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _handleBack() {
    if (_linkRequested) {
      setState(() {
        _linkRequested = false;
        _resentConfirmed = false;
        _errorMessage = null;
      });
      return;
    }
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
                  if (_linkRequested)
                    _buildCheckEmailView(
                      context,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                      textTheme: textTheme,
                    )
                  else
                    _buildRequestFormView(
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

  Widget _buildRequestFormView(
    BuildContext context, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final hasValidationError = _hasAttemptedSubmit && !_isEmailValid;
    final hasNetworkError = _errorMessage != null;

    final (badgeColor, badgeIcon) = hasNetworkError
        ? (AppColors.error, Icons.wifi_off_rounded)
        : hasValidationError
            ? (AppColors.error, Icons.error_outline_rounded)
            : (primaryColor, LucideIcons.keyRound);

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
            'ACCOUNT RECOVERY',
            style: textTheme.labelMedium?.copyWith(
              color: primaryColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Forgot your password?',
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Enter the email address associated with your account and we'll send you a link to reset your password.",
            style: textTheme.bodyMedium?.copyWith(
              color: subtleText,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Email address',
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('resetEmailField'),
            controller: _emailController,
            enabled: !_isSubmitting,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {
              if (_errorMessage != null) _errorMessage = null;
            }),
            onFieldSubmitted: (_) => _sendResetLink(),
            decoration: InputDecoration(
              hintText: 'Enter your email address',
              prefixIcon: const Icon(LucideIcons.mail, size: 19),
              suffixIcon: _isEmailValid
                  ? Icon(
                      Icons.check_circle_rounded,
                      color: primaryColor,
                      size: 20,
                    )
                  : hasValidationError
                      ? const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.error,
                          size: 20,
                        )
                      : null,
            ),
            validator: (value) {
              final s = value?.trim() ?? '';
              if (s.isEmpty) return 'Please enter your email address.';
              if (!_emailRegex.hasMatch(s)) {
                return 'Please enter a valid email address.';
              }
              return null;
            },
          ),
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
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('resetActionButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor:
                  isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: _isSubmitting ? null : _sendResetLink,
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
                          'Sending reset link...',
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
                          hasNetworkError ? 'Try Again' : 'Send Reset Link',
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
          if (_errorMessage == null) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.info, size: 15, color: subtleText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "For your security, we'll check if this account exists and send you a password reset link.",
                    style: textTheme.bodySmall?.copyWith(
                      color: subtleText,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Text(
                'Remember your password?',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => context.go('/login'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    'Log In',
                    style: textTheme.bodySmall?.copyWith(
                      color: primaryColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCheckEmailView(
    BuildContext context, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final displayEmail = _emailController.text.trim();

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
                    LucideIcons.mail,
                    size: 34,
                    color: primaryColor,
                  ),
                ),
                const Positioned(
                  top: 10,
                  right: 12,
                  child: CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.success,
                    child: Icon(Icons.check, size: 14, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'CHECK YOUR EMAIL',
          textAlign: TextAlign.center,
          style: textTheme.labelMedium?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Check your email',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Follow the instructions in the email we've sent to your inbox to reset your password.",
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: subtleText,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.mail, size: 15, color: primaryColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  displayEmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          key: const Key('openEmailAppButton'),
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Opening your email inbox (simulated)...'),
                action: SnackBarAction(
                  label: 'Enter Reset Code',
                  onPressed: () => context.push(
                    '/reset-password?email=${Uri.encodeComponent(displayEmail)}',
                  ),
                ),
              ),
            );
          },
          icon: const Icon(LucideIcons.externalLink, size: 17),
          label: const Text(
            'Open Email App',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('backToLoginButton'),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          onPressed: () => context.go('/login'),
          child: const Text('Back to Login'),
        ),
        const SizedBox(height: 18),
        Text(
          "Didn't receive the email?",
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 6),
        if (_cooldownSeconds > 0)
          Center(
            child: Container(
              key: const Key('resendResetLinkButton'),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                'Resend reset link in ${_cooldownSeconds}s',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        else
          TextButton(
            key: const Key('resendResetLinkButton'),
            onPressed: _isSubmitting ? null : _resendResetLink,
            child: Text(
              'Resend reset link',
              style: TextStyle(
                color: primaryColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        TextButton.icon(
          key: const Key('changeResetEmailButton'),
          onPressed: _handleBack,
          icon: Icon(LucideIcons.pencil, size: 14, color: subtleText),
          label: Text(
            'Change email address',
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TextButton.icon(
          key: const Key('openRecoveryLinkButton'),
          onPressed: () => context.push(
            '/reset-password?email=${Uri.encodeComponent(displayEmail)}',
          ),
          icon: Icon(LucideIcons.keyRound, size: 14, color: primaryColor),
          label: Text(
            'Enter Recovery Code Manually',
            style: textTheme.bodySmall?.copyWith(
              color: primaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_resentConfirmed)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF143524) : AppColors.successBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: isDark ? AppColors.success : AppColors.successText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reset link sent. Check your inbox and spam folder.',
                    style: TextStyle(
                      color: isDark ? AppColors.success : AppColors.successText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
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
                  LucideIcons.circleHelp,
                  size: 17,
                  color: subtleText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Can't find the email?",
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        "Check your spam or junk folder. If you still don't see it within a few minutes, try resending.",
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
}
