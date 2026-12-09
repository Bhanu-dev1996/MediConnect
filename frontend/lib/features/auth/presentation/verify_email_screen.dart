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
    this.verificationCode,
  });

  final String email;
  final String? verificationCode;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _otpController = TextEditingController();
  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;
  bool _isChecking = false;
  bool _isCompleting = false;
  _VerifyStatus _status = _VerifyStatus.pending;
  String? _statusMessage;

  String get _displayEmail =>
      widget.email.trim().isEmpty ? 'patient@healora.health' : widget.email.trim();

  @override
  void initState() {
    super.initState();
    final preset = widget.verificationCode?.trim() ?? '';
    if (preset.isNotEmpty) {
      _otpController.text = preset;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkVerification();
      });
    }
  }

  @override
  void dispose() {
    _otpController.dispose();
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
    try {
      final code = _otpController.text.trim();
      final verified = await ref
          .read(authControllerProvider.notifier)
          .checkEmailVerification(
            email: _displayEmail,
            otpCode: code.isEmpty ? null : code,
          );
      if (!mounted) return;
      if (verified != null) {
        setState(() {
          _isChecking = false;
          _status = _VerifyStatus.verified;
        });
      } else {
        setState(() {
          _isChecking = false;
          _status = _VerifyStatus.notVerifiedYet;
          _statusMessage =
              'Your email is not verified yet. Open the verification link in your inbox or enter the 6-digit code below.';
        });
      }
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _status = e.type == AppErrorType.validation
            ? _VerifyStatus.notVerifiedYet
            : _VerifyStatus.networkError;
        _statusMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isChecking = false;
        _status = _VerifyStatus.networkError;
        _statusMessage = 'Unable to check verification status. Please try again.';
      });
    }
  }

  Future<void> _continueToProfile() async {
    setState(() => _isCompleting = true);
    try {
      final code = _otpController.text.trim();
      await ref.read(authControllerProvider.notifier).verifyEmail(
            email: _displayEmail,
            otpCode: code.isEmpty ? null : code,
          );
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
    try {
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
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _status = _VerifyStatus.networkError;
          _statusMessage = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = _VerifyStatus.networkError;
          _statusMessage = 'Unable to resend verification email right now.';
        });
      }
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
            width: 140,
            height: 140,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primary.withValues(alpha: 0.10)
                        : const Color(0xFFE6FBF5),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 98,
                  height: 98,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primary.withValues(alpha: 0.20)
                        : const Color(0xFFD0F5EA),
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
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.shield_rounded,
                        size: 38,
                        color: primaryColor,
                      ),
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: isDark ? AppColors.darkBackground : Colors.white,
                      ),
                    ],
                  ),
                ),
                const Positioned(
                  top: 12,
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
      _ => (
          primaryColor,
          _isChecking ? Icons.sync_rounded : LucideIcons.shieldCheck,
        ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SizedBox(
            width: 148,
            height: 148,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 136,
                  height: 136,
                  decoration: BoxDecoration(
                    color: isExpired
                        ? (isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF1F5F9))
                        : (isDark
                            ? AppColors.primary.withValues(alpha: 0.12)
                            : const Color(0xFFE6FBF5)),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: isExpired
                        ? (isDark
                            ? AppColors.darkSurface
                            : const Color(0xFFE2E8F0))
                        : (isDark
                            ? AppColors.primary.withValues(alpha: 0.22)
                            : const Color(0xFFD0F5EA)),
                    shape: BoxShape.circle,
                  ),
                ),
                CustomPaint(
                  size: const Size(84, 78),
                  painter: _VerifyEnvelopePainter(
                    envelopeColor: isExpired
                        ? (isDark ? const Color(0xFF475569) : const Color(0xFF64748B))
                        : AppColors.primary,
                    flapDarkColor: isExpired
                        ? (isDark ? const Color(0xFF334155) : const Color(0xFF475569))
                        : const Color(0xFF0A6C6E),
                    letterColor: isDark ? AppColors.darkSurface : Colors.white,
                    lineColor: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Icon(badge.$2, size: 14, color: badge.$1),
                  ),
                ),
                if (!isExpired)
                  Positioned(
                    bottom: 14,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Icon(
                        LucideIcons.lock,
                        size: 13,
                        color: primaryColor,
                      ),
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
        if (_statusMessage != null && _status != _VerifyStatus.resent) ...[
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
                  content: Text(
                    'Open your email app (Gmail/Mail) and tap Verify Email Address.',
                  ),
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
                'Resend verification email',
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
        if (_status == _VerifyStatus.resent && _statusMessage != null)
          _StatusBanner(
            message: _statusMessage!,
            status: _status,
            isDark: isDark,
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

class _VerifyEnvelopePainter extends CustomPainter {
  const _VerifyEnvelopePainter({
    required this.envelopeColor,
    required this.flapDarkColor,
    required this.letterColor,
    required this.lineColor,
  });

  final Color envelopeColor;
  final Color flapDarkColor;
  final Color letterColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Back flap triangle behind the letter
    final backFlap = Path()
      ..moveTo(w * 0.08, h * 0.36)
      ..lineTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.92, h * 0.36)
      ..lineTo(w * 0.92, h * 0.44)
      ..lineTo(w * 0.08, h * 0.44)
      ..close();
    canvas.drawPath(backFlap, Paint()..color = flapDarkColor);

    // Letter sheet peeking out of the open envelope
    final letterRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.18, h * 0.16, w * 0.64, h * 0.50),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      letterRect,
      Paint()..color = letterColor,
    );
    canvas.drawRRect(
      letterRect,
      Paint()
        ..color = lineColor.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.28, h * 0.29), Offset(w * 0.72, h * 0.29), linePaint);
    canvas.drawLine(Offset(w * 0.28, h * 0.39), Offset(w * 0.66, h * 0.39), linePaint);
    canvas.drawLine(Offset(w * 0.28, h * 0.49), Offset(w * 0.56, h * 0.49), linePaint);

    // Front envelope pocket
    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.08, h * 0.36, w * 0.84, h * 0.54),
      bottomLeft: const Radius.circular(12),
      bottomRight: const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(bodyRect);

    final frontLeft = Path()
      ..moveTo(w * 0.08, h * 0.36)
      ..lineTo(w * 0.50, h * 0.64)
      ..lineTo(w * 0.92, h * 0.36)
      ..lineTo(w * 0.92, h * 0.90)
      ..lineTo(w * 0.08, h * 0.90)
      ..close();
    canvas.drawPath(frontLeft, Paint()..color = envelopeColor);

    final bottomV = Path()
      ..moveTo(w * 0.08, h * 0.90)
      ..lineTo(w * 0.50, h * 0.60)
      ..lineTo(w * 0.92, h * 0.90)
      ..close();
    canvas.drawPath(bottomV, Paint()..color = flapDarkColor.withValues(alpha: 0.32));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VerifyEnvelopePainter oldDelegate) =>
      envelopeColor != oldDelegate.envelopeColor ||
      flapDarkColor != oldDelegate.flapDarkColor ||
      letterColor != oldDelegate.letterColor;
}
