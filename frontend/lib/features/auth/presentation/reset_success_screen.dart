import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';

class ResetSuccessScreen extends StatelessWidget {
  const ResetSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final headlineColor = isDark ? Colors.white : AppColors.textPrimary;

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: HealoraBrandHeader()),
                  const SizedBox(height: 36),
                  Center(
                    child: SizedBox(
                      width: 152,
                      height: 152,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.primary.withValues(alpha: 0.12)
                                  : const Color(0xFFE6FBF5),
                              shape: BoxShape.circle,
                            ),
                          ),
                          Container(
                            width: 108,
                            height: 108,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.primary.withValues(alpha: 0.22)
                                  : const Color(0xFFD0F5EA),
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(
                            width: 78,
                            height: 78,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Icon(
                                  Icons.shield_rounded,
                                  size: 76,
                                  color: primaryColor,
                                ),
                                Icon(
                                  Icons.check_rounded,
                                  size: 32,
                                  color: isDark
                                      ? AppColors.darkBackground
                                      : Colors.white,
                                ),
                              ],
                            ),
                          ),
                          const Positioned(
                            top: 12,
                            right: 14,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: AppColors.success,
                              child: Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 14,
                            right: 16,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : Colors.white,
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
                                LucideIcons.lockKeyhole,
                                size: 13,
                                color: primaryColor,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 18,
                            left: 20,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 22,
                            left: 16,
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'ALL SET!',
                    textAlign: TextAlign.center,
                    style: textTheme.labelMedium?.copyWith(
                      color: primaryColor,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      text: 'Password reset\n',
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: headlineColor,
                        height: 1.18,
                      ),
                      children: [
                        TextSpan(
                          text: 'successful!',
                          style: TextStyle(color: primaryColor),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Your password has been successfully updated. You can now log in to your Healora account using your new password.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: subtleText,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3E3A)
                          : AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          size: 19,
                          color: primaryColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Password updated',
                                style: textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: headlineColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Your new password is ready to use. Keep it private to help protect your account.',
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
                  const SizedBox(height: 28),
                  FilledButton(
                    key: const Key('backToLoginButton'),
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                    ),
                    onPressed: () => context.go('/login'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Back to Login',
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
                  Text(
                    'Log in with your new password to continue your health journey.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
