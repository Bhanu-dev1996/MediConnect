import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/patient.dart';

enum AutoLockTiming {
  immediately('Immediately'),
  oneMinute('After 1 minute'),
  fiveMinutes('After 5 minutes'),
  fifteenMinutes('After 15 minutes');

  const AutoLockTiming(this.label);

  final String label;
}

/// Enable Biometric App Lock confirmation sheet.
Future<bool> showEnableAppLockSheet(BuildContext context) async {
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
              'Enable App Lock?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              "Use your device's authentication method to protect access to Healora.",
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
                'Your device will prompt for fingerprint, face, or passcode verification.',
                style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Enable App Lock'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Turn Off Biometric App Lock confirmation sheet.
Future<bool> showTurnOffAppLockSheet(BuildContext context) async {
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
              'Turn off App Lock?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Healora will no longer require device authentication when reopening the application.',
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
              child: const Text('Turn Off App Lock'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Keep App Lock Enabled'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Device authentication verification dialog matching Strip 3 frame 4.
Future<bool> showDeviceAuthConfirmDialog(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dCtx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.fingerprint,
              size: 26,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Confirm with Device Auth',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Confirm fingerprint, face recognition, or device passcode to update App Lock.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.of(dCtx).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
            child: const Text('Authenticate'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
  return confirmed ?? false;
}

/// Automatically Lock timing picker sheet.
Future<AutoLockTiming?> showAutoLockTimingSheet(
  BuildContext context, {
  required AutoLockTiming current,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;

  return showModalBottomSheet<AutoLockTiming>(
    context: context,
    showDragHandle: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Automatically Lock',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final opt in AutoLockTiming.values) ...[
              Builder(
                builder: (context) {
                  final selected = current == opt;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected
                          ? (isDark
                              ? const Color(0xFF0E3330)
                              : const Color(0xFFE6F7F4))
                          : surfaceColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected ? primaryColor : borderColor,
                          width: selected ? 1.4 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(sheetCtx).pop(opt),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  opt.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 20,
                                color: selected ? primaryColor : borderColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Sign out other sessions confirmation sheet.
Future<bool> showSignOutOtherSessionsSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final confirmed = await showModalBottomSheet<bool>(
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
              'Sign out other sessions?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Other signed-in sessions will be revoked. Some existing access tokens may remain valid until they expire.',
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
              child: const Text('Sign Out Other Sessions'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Sign out everywhere confirmation sheet.
Future<bool> showSignOutEverywhereSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final confirmed = await showModalBottomSheet<bool>(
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
              'Sign out everywhere?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'You will need to sign in again to access Healora across all devices.',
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
              child: const Text('Sign Out Everywhere'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Verify Identity screen/modal ("Verify it's you.") for sensitive actions.
Future<bool> showVerifyIdentitySheet(
  BuildContext context, {
  required String email,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
  final passwordCtrl = TextEditingController();
  String? errorText;

  final verified = await showModalBottomSheet<bool>(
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.shieldCheck,
                      size: 20,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  "Verify it's you.",
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'For your protection, confirm your identity for $email before continuing.',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtleText, height: 1.4),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Current Password',
                    hintText: 'Enter your current password',
                    errorText: errorText,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    if (passwordCtrl.text.trim().length < 4) {
                      setSheetState(() {
                        errorText = 'Please enter your current password.';
                      });
                      return;
                    }
                    Navigator.of(sheetCtx).pop(true);
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Continue'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  passwordCtrl.dispose();
  return verified ?? false;
}

/// Recent Security Activity modal sheet (matches Strip 5 frame 5).
Future<void> showRecentSecurityActivitySheet(
  BuildContext context, {
  required Patient patient,
  required bool isGoogleSignIn,
  required bool biometricLockEnabled,
  List<Map<String, dynamic>> recentActivity = const [],
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  await showModalBottomSheet<void>(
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
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Recent Security Activity',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  if (recentActivity.isNotEmpty)
                    for (var i = 0; i < recentActivity.length && i < 5; i++) ...[
                      if (i > 0) Divider(height: 1, color: borderColor),
                      Builder(
                        builder: (_) {
                          final item = recentActivity[i];
                          final eventType = item['event_type'] as String? ?? '';
                          final icon = switch (eventType) {
                            'password_changed' => LucideIcons.keyRound,
                            'email_changed' => LucideIcons.mail,
                            'app_lock_toggled' => LucideIcons.fingerprint,
                            'sessions_revoked' ||
                            'sessions_revoked_all' =>
                              LucideIcons.logOut,
                            _ => LucideIcons.shieldCheck,
                          };
                          final rawTs = item['created_at'] as String? ?? '';
                          final dt = DateTime.tryParse(rawTs)?.toLocal();
                          final when = dt != null
                              ? DateFormat('d MMM yyyy, h:mm a').format(dt)
                              : 'Recent';
                          final device =
                              item['device_label'] as String? ?? 'Healora App';
                          return ListTile(
                            leading: Icon(icon, color: primaryColor),
                            title: Text(
                              item['description'] as String? ??
                                  'Security event',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '$device · $when',
                              style: TextStyle(fontSize: 12, color: subtleText),
                            ),
                          );
                        },
                      ),
                    ]
                  else ...[
                    ListTile(
                      leading: Icon(LucideIcons.keyRound, color: primaryColor),
                      title: Text(
                        isGoogleSignIn
                            ? 'Google Sign-In Active'
                            : 'Email & Password Sign-In',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Signed in as ${patient.email}',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading: Icon(LucideIcons.mail, color: primaryColor),
                      title: Text(
                        patient.isEmailVerified
                            ? 'Primary email verified'
                            : 'Email verification pending',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        patient.email,
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                    ),
                    Divider(height: 1, color: borderColor),
                    ListTile(
                      leading:
                          Icon(LucideIcons.fingerprint, color: primaryColor),
                      title: const Text(
                        'Device App Lock',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        biometricLockEnabled
                            ? 'Enabled for this device'
                            : 'Currently turned off on this device',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Interactive App Lock screen view matching Strip 4 frame 3 ("Healora is locked.").
class HealoraAppLockPreviewScreen extends StatelessWidget {
  const HealoraAppLockPreviewScreen({
    super.key,
    required this.onSignOut,
  });

  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 16),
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
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.lock, size: 28, color: primaryColor),
              ),
              const SizedBox(height: 18),
              const Text(
                'Healora is locked.',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Authenticate to continue to your account.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: subtleText),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () async {
                  final ok = await showDeviceAuthConfirmDialog(context);
                  if (ok && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: const Icon(LucideIcons.fingerprint, size: 18),
                label: const Text('Unlock Healora'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await onSignOut();
                },
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
