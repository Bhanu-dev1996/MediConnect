import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

/// Confirmation bottom sheet to restore default appearance preferences
/// (System theme, Default 1.0x text size, Reduce Motion Off).
Future<bool> showResetAppearanceSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.rotateCcw,
                  size: 20,
                  color: primaryColor,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Reset appearance settings?',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              "Restore Healora's default theme, text size and animation preferences.",
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Restores draft defaults:\nTheme: System Default · Text size: Default · Reduce Motion: Off',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subtleText, height: 1.4),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Reset Appearance'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Keep Current Settings'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Discard unsaved appearance changes confirmation sheet.
Future<bool> showDiscardAppearanceChangesSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final discard = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2B2110)
                      : const Color(0xFFFEF3C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.circleAlert,
                  size: 22,
                  color: AppColors.warningText,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Discard appearance changes?',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your current application appearance will remain unchanged.',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Keep Editing'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                foregroundColor: AppColors.error,
                backgroundColor:
                    isDark ? const Color(0xFF281518) : const Color(0xFFFFF5F5),
                side: BorderSide(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: const Text('Discard Changes'),
            ),
          ],
        ),
      ),
    ),
  );
  return discard ?? false;
}
