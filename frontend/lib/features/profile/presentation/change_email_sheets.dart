import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

/// Identity verification bottom sheet before initiating an email change.
/// Returns the entered password (for email users) or `'google'` (for Google
/// users), or `null` if cancelled.
Future<String?> showVerifyEmailChangeIdentitySheet(
  BuildContext context, {
  required bool isGoogleSignIn,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  if (isGoogleSignIn) {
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
                "Verify it's you.",
                style: Theme.of(sheetCtx)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Confirm your identity with Google before changing your registered email address.',
                style: Theme.of(sheetCtx)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: subtleText, height: 1.4),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E2C29)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'You sign in with Google. Continue with Google to confirm your identity before requesting an email update.',
                  style: TextStyle(
                    fontSize: 12,
                    color: primaryColor,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(sheetCtx).pop(true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Continue with Google'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(sheetCtx).pop(false),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    return confirmed == true ? 'google' : null;
  }

  final ctrl = TextEditingController();
  bool obscure = true;
  String? errorText;

  final result = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "Verify it's you.",
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Confirm your identity before changing your registered email address.',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtleText, height: 1.4),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Current Password',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: ctrl,
                  obscureText: obscure,
                  onChanged: (_) => setSheetState(() => errorText = null),
                  decoration: InputDecoration(
                    hintText: 'Enter your current password',
                    prefixIcon: const Icon(LucideIcons.lock, size: 17),
                    errorText: errorText,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 18,
                      ),
                      onPressed: () =>
                          setSheetState(() => obscure = !obscure),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      context.push('/forgot-password');
                    },
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FilledButton(
                  onPressed: () {
                    final pw = ctrl.text;
                    if (pw.trim().isEmpty) {
                      setSheetState(() {
                        errorText = 'Please enter your current password.';
                      });
                      return;
                    }
                    Navigator.of(sheetCtx).pop(pw);
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Verify Identity'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  ctrl.dispose();
  return result;
}

/// Final confirmation sheet comparing current vs new email before sending OTP.
Future<bool> showConfirmEmailChangeSheet(
  BuildContext context, {
  required String currentEmail,
  required String newEmail,
}) async {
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
            Text(
              'Change your email address?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your registered email will change after the required verification steps are completed.',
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
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        'Current',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          currentEmail,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Icon(Icons.arrow_downward_rounded, size: 15),
                  ),
                  Row(
                    children: [
                      Text(
                        'New',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          newEmail,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Send Verification'),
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

/// Prompt when user wants to enter a different email during Step 2 verification.
Future<bool> showUseDifferentEmailSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final switchEmail = await showModalBottomSheet<bool>(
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
            Text(
              'Need to use a different email?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Enter the correct email address to start a new verification request.',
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
              child: const Text('Change Email Address'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Continue Verification'),
            ),
          ],
        ),
      ),
    ),
  );
  return switchEmail ?? false;
}

/// Cancel pending email change request sheet.
Future<bool> showCancelEmailChangeSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final cancel = await showModalBottomSheet<bool>(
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
            Text(
              'Cancel email change?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your registered email will remain unchanged if the pending request is cancelled before completion.',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Cancel Email Change'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Keep Request'),
            ),
          ],
        ),
      ),
    ),
  );
  return cancel ?? false;
}

/// Discard unsaved new email input confirmation sheet.
Future<bool> showDiscardEmailChangesSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final discard = await showModalBottomSheet<bool>(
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
            Text(
              'Discard email changes?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your entered email address will be cleared. Your registered email will remain unchanged.',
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
