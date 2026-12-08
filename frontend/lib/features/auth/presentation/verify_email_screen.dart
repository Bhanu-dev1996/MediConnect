import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

enum _VerifyStatus {
  pending,
  resent,
  notVerifiedYet,
  expired,
  verified,
  networkError,
}

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.email,
  });

  final String email;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;
  bool _isChecking = false;
  bool _isCompleting = false;
  _VerifyStatus _status = _VerifyStatus.pending;
  String? _statusMessage;

  String get _displayEmail =>
      widget.email.trim().isEmpty ? 'patient@healora.health' : widget.email.trim();

  @override
  void dispose() {
    _cooldownTimer?.cancel();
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

  Future<void> _checkVerification() async {
    setState(() {
      _isChecking = true;
      _statusMessage = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _status = _VerifyStatus.verified;
    });
  }

  Future<void> _continueToProfile() async {
    setState(() => _isCompleting = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .verifyEmail(email: widget.email);
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _status = _VerifyStatus.networkError;
          _statusMessage = e.message;
        });
      }
    } finally {
      if (mounted) setState(() => _isCompleting = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldownSeconds > 0) return;
    await ref
        .read(authControllerProvider.notifier)
        .resendVerificationEmail(_displayEmail);
    _startCooldown();
    if (mounted) {
      setState(() {
        _status = _VerifyStatus.resent;
        _statusMessage = 'A new verification email has been sent.';
      });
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
                      if (Navigator.of(context).canPop())
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(context).maybePop(),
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
                        )
                      else
                        const SizedBox(width: 40),
                      const HealoraBrandHeader(),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (_status == _VerifyStatus.verified)
                    _buildVerifiedState(
                      context,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                      textTheme: textTheme,
                    )
                  else
                    _buildPendingOrErrorState(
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

  Widget _buildVerifiedState(
    BuildContext context, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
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
                  width: 68,
                  height: 68,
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
                    LucideIcons.shieldCheck,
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
        const SizedBox(height: 24),
        Text(
          'VERIFICATION COMPLETE',
          textAlign: TextAlign.center,
          style: textTheme.labelMedium?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Email verified!',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Your email address has been successfully verified.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 18),
        _EmailPill(
          email: _displayEmail,
          isDark: isDark,
          primaryColor: primaryColor,
        ),
        const SizedBox(height: 28),
        FilledButton(
          key: const Key('continueToProfileButton'),
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor:
                isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: _isCompleting ? null : _continueToProfile,
          child: _isCompleting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'Continue to Complete Profile',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          onPressed: _isCompleting ? null : () => context.go('/login'),
          child: const Text('Go to Login'),
        ),
      ],
    );
  }

  Widget _buildPendingOrErrorState(
    BuildContext context, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final isExpired = _status == _VerifyStatus.expired;
    final badge = switch (_status) {
      _VerifyStatus.resent => (AppColors.success, Icons.check_rounded),
      _VerifyStatus.notVerifiedYet => (AppColors.warning, Icons.schedule_rounded),
      _VerifyStatus.expired => (AppColors.error, Icons.link_off_rounded),
      _VerifyStatus.networkError => (AppColors.error, Icons.wifi_off_rounded),
      _ => (primaryColor, LucideIcons.shieldCheck),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primary.withValues(alpha: 0.16)
                        : const Color(0xFFD6F7EE),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Icon(
                    LucideIcons.mailOpen,
                    size: 36,
                    color: isExpired ? subtleText : primaryColor,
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
                    child: Icon(badge.$2, size: 15, color: badge.$1),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          isExpired ? 'LINK EXPIRED' : 'ONE LAST STEP',
          textAlign: TextAlign.center,
          style: textTheme.labelMedium?.copyWith(
            color: isExpired ? AppColors.error : primaryColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isExpired ? 'Verification link expired' : 'Verify your email',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isExpired
              ? 'Request a new verification link below to activate your account.'
              : "We've sent a verification link to your email address. Open your inbox and follow the link to activate your account.",
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: subtleText,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        _EmailPill(
          email: _displayEmail,
          isDark: isDark,
          primaryColor: primaryColor,
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 14),
          _StatusBanner(
            message: _statusMessage!,
            status: _status,
            isDark: isDark,
          ),
        ],
        const SizedBox(height: 20),
        if (isExpired)
          FilledButton.icon(
            key: const Key('resendVerificationButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor:
                  isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: _cooldownSeconds > 0 ? null : _resend,
            icon: const Icon(LucideIcons.send, size: 18),
            label: Text(
              _cooldownSeconds > 0
                  ? 'Resend email in ${_cooldownSeconds}s'
                  : 'Resend Verification Email',
            ),
          )
        else ...[
          FilledButton(
            key: const Key('verifyOtpButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor:
                  isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: _isChecking ? null : _checkVerification,
            child: _isChecking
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
                      const Text('Verifying...'),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _status == _VerifyStatus.networkError
                              ? 'Try Again'
                              : "I've Verified My Email",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.check_circle_outline_rounded, size: 18),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: borderColor),
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Opening your email inbox (simulated)...'),
                ),
              );
            },
            icon: const Icon(LucideIcons.externalLink, size: 17),
            label: const Text('Open Email App'),
          ),
        ],
        const SizedBox(height: 16),
        if (_isChecking)
          Text(
            'Checking your verification status...',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          )
        else if (!isExpired) ...[
          Text(
            "Didn't receive the email?",
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 6),
          if (_cooldownSeconds > 0)
            Center(
              child: Container(
                key: const Key('resendVerificationButton'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  'Resend email in ${_cooldownSeconds}s',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            TextButton(
              key: const Key('resendVerificationButton'),
              onPressed: _resend,
              child: Text(
                'Resend Verification Email',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
        const SizedBox(height: 4),
        TextButton.icon(
          key: const Key('changeEmailButton'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(LucideIcons.pencil, size: 14, color: subtleText),
          label: Text(
            'Change email address',
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 14),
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
                isExpired ? LucideIcons.info : LucideIcons.circleHelp,
                size: 17,
                color: subtleText,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isExpired
                          ? 'Why did this happen?'
                          : "Can't find the email?",
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isExpired
                          ? 'For your account security, verification links expire after a short period. Request a fresh link above.'
                          : "Check your spam or junk folder. If the verification email doesn't arrive in a few minutes, try resending.",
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

class _EmailPill extends StatelessWidget {
  const _EmailPill({
    required this.email,
    required this.isDark,
    required this.primaryColor,
  });

  final String email;
  final bool isDark;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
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
              email,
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
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.status,
    required this.isDark,
  });

  final String message;
  final _VerifyStatus status;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      _VerifyStatus.resent => (
          isDark ? const Color(0xFF143524) : AppColors.successBg,
          isDark ? AppColors.success : AppColors.successText,
          Icons.check_circle_outline_rounded,
        ),
      _VerifyStatus.notVerifiedYet => (
          isDark ? const Color(0xFF3A280A) : AppColors.warningBg,
          isDark ? AppColors.warning : AppColors.warningText,
          Icons.schedule_rounded,
        ),
      _ => (
          isDark ? const Color(0xFF3E1818) : AppColors.errorBg,
          isDark ? const Color(0xFFFCA5A5) : AppColors.errorText,
          Icons.warning_amber_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: fg, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
