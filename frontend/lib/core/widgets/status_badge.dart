import 'package:flutter/material.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

enum BadgeTone { success, warning, error, info, neutral }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = switch (tone) {
      BadgeTone.success => isDark
          ? (const Color(0xFF143524), AppColors.success)
          : (AppColors.successBg, AppColors.successText),
      BadgeTone.warning => isDark
          ? (const Color(0xFF3A280A), AppColors.warning)
          : (AppColors.warningBg, AppColors.warningText),
      BadgeTone.error => isDark
          ? (const Color(0xFF3E1818), AppColors.error)
          : (AppColors.errorBg, AppColors.errorText),
      BadgeTone.info => isDark
          ? (const Color(0xFF0E2C3E), const Color(0xFF38BDF8))
          : (AppColors.infoBg, AppColors.info),
      BadgeTone.neutral => isDark
          ? (AppColors.darkSurfaceAlt, AppColors.darkTextSecondary)
          : (AppColors.background, AppColors.textSecondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
