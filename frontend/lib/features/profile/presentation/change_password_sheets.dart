import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

/// Final confirmation sheet before submitting password update.
Future<bool> showUpdatePasswordConfirmationSheet(
  BuildContext context, {
  required bool signOutOtherSessions,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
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
            Text(
              'Update your password?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your existing password will be replaced with your new password.',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            if (signOutOtherSessions) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Other signed-in sessions on your other devices will also be signed out.',
                  style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Update Password'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Keep Editing'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Confirmation sheet when user taps "Forgot Password?" while editing.
Future<bool> showResetPasswordFlowSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final proceed = await showModalBottomSheet<bool>(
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
            Text(
              'Reset your password?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'You will leave Change Password and enter the password recovery workflow. Any entered passwords here will be cleared.',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Continue to Recovery'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Keep Editing'),
            ),
          ],
        ),
      ),
    ),
  );
  return proceed ?? false;
}

/// Discard entered password fields confirmation sheet.
Future<bool> showDiscardPasswordChangesSheet(BuildContext context) async {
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
            Text(
              'Discard password changes?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your entered passwords will be cleared. Your existing account password will remain unchanged if no update has been submitted.',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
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

/// Password safety tips sheet opened from "Learn More".
Future<void> showPasswordSafetyTipsSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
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
            Row(
              children: [
                Icon(LucideIcons.shieldCheck, color: primaryColor),
                const SizedBox(width: 8),
                Text(
                  'Creating a Strong Password',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '• Combine 3–4 unrelated words into a memorable passphrase (12+ characters).\n'
              '• Never reuse your Healora password on email, banking, or social sites.\n'
              '• Avoid personal details like birthdays, phone numbers, or names.\n'
              '• Consider saving your password in a trusted password manager.',
              style: TextStyle(fontSize: 13, color: subtleText, height: 1.5),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    ),
  );
}
