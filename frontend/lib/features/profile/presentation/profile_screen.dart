import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/profile_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  static const String _langPrefKey = 'healora_app_language';
  static const String _apptRemPrefKey = 'healora_appt_reminders';
  static const String _medRemPrefKey = 'healora_med_reminders';

  bool _apptReminders = true;
  bool _medReminders = true;
  String _language = 'English';

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _language = prefs.getString(_langPrefKey) ?? 'English';
      _apptReminders = prefs.getBool(_apptRemPrefKey) ?? true;
      _medReminders = prefs.getBool(_medRemPrefKey) ?? true;
    });

    if (const bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false)) {
      return;
    }
    try {
      final res = await ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>('/preferences');
      final data = res.data;
      if (data == null || !mounted) return;
      final themeStr = data['theme_mode'] as String?;
      if (themeStr == 'dark') {
        ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
      } else if (themeStr == 'system') {
        ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system);
      } else if (themeStr == 'light') {
        ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
      }
      setState(() {
        _apptReminders =
            (data['appointment_reminders'] as bool?) ?? _apptReminders;
        _medReminders =
            (data['medication_reminders'] as bool?) ?? _medReminders;
      });
    } catch (_) {
      // Ignore offline or test-mode preference fetch failures cleanly.
    }
  }

  Future<void> _syncPreferences({
    ThemeMode? themeMode,
    bool? apptReminders,
    bool? medReminders,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (apptReminders != null) {
      await prefs.setBool(_apptRemPrefKey, apptReminders);
    }
    if (medReminders != null) {
      await prefs.setBool(_medRemPrefKey, medReminders);
    }
    if (const bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false)) {
      return;
    }
    try {
      final payload = <String, dynamic>{};
      if (themeMode != null) {
        payload['theme_mode'] = switch (themeMode) {
          ThemeMode.dark => 'dark',
          ThemeMode.system => 'system',
          ThemeMode.light => 'light',
        };
      }
      if (apptReminders != null) {
        payload['appointment_reminders'] = apptReminders;
      }
      if (medReminders != null) {
        payload['medication_reminders'] = medReminders;
      }
      if (payload.isNotEmpty) {
        await ref
            .read(apiClientProvider)
            .dio
            .patch<Map<String, dynamic>>('/preferences', data: payload);
      }
    } catch (_) {
      // Ignore offline sync failures cleanly.
    }
  }

  int _computeCompletionPercent(Patient patient) {
    var score = 0;
    if (patient.fullName.trim().length >= 2 && patient.email.trim().isNotEmpty) {
      score += 20;
    }
    if (patient.phone.trim().isNotEmpty) score += 20;
    if (patient.bloodGroup.trim().isNotEmpty) score += 20;
    if (patient.gender != null &&
        patient.gender!.trim().isNotEmpty &&
        patient.gender != 'Prefer not to say') {
      score += 20;
    }
    if ((patient.avatarUrl?.isNotEmpty ?? false) ||
        patient.allergies.isNotEmpty ||
        patient.familyMembers.isNotEmpty) {
      score += 20;
    }
    return score.clamp(20, 100);
  }

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  Future<void> _handleLogOut() async {
    final confirmed = await showLogoutConfirmationSheet(context);
    if (confirmed && mounted) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final patient = authState.value;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    if (patient == null) {
      return _ProfileLoadingSkeleton(
        isDark: isDark,
        borderColor: borderColor,
        surfaceColor: surfaceColor,
        subtleText: subtleText,
      );
    }

    final completionPercent = _computeCompletionPercent(patient);
    final initials = patient.firstName.isNotEmpty
        ? patient.firstName.substring(0, 1).toUpperCase()
        : 'A';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My Profile',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Manage your account and healthcare preferences.',
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  key: const Key('profileSettingsHeaderButton'),
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => showNotificationPreferencesSheet(
                    context,
                    appointmentReminders: _apptReminders,
                    medicationReminders: _medReminders,
                    onSave: (appt, med) async {
                      setState(() {
                        _apptReminders = appt;
                        _medReminders = med;
                      });
                      await _syncPreferences(
                        apptReminders: appt,
                        medReminders: med,
                      );
                    },
                  ),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(
                      LucideIcons.settings,
                      size: 18,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ProfileHeroCard(
              patient: patient,
              initials: initials,
              completionPercent: completionPercent,
              isDark: isDark,
              onEditTap: () => context.push('/profile/edit'),
              onCompleteTap: () => context.push('/profile/edit'),
            ),
            const SizedBox(height: 20),
            _SectionLabel(label: 'Personal Information'),
            const SizedBox(height: 8),
            _ProfileMenuGroup(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              items: [
                _ProfileMenuItem(
                  key: const Key('profilePersonalDetailsTile'),
                  icon: LucideIcons.user,
                  title: 'Personal Details',
                  subtitle: 'Name, contact info & basic information',
                  onTap: () => context.push('/profile/personal-details'),
                ),
                _ProfileMenuItem(
                  key: const Key('profileHealthProfileTile'),
                  icon: LucideIcons.heartPulse,
                  title: 'Health Profile',
                  subtitle: 'Blood group, allergies & family members',
                  onTap: () =>
                      showHealthProfileSheet(context, patient: patient),
                ),
                _ProfileMenuItem(
                  key: const Key('profileEmergencyContactsTile'),
                  icon: LucideIcons.phoneCall,
                  title: 'Emergency Contacts',
                  subtitle: 'Manage emergency contact information',
                  onTap: () => showEmergencyContactsSheet(
                    context,
                    userId: patient.id,
                  ),
                ),
                _ProfileMenuItem(
                  key: const Key('profileAddressesTile'),
                  icon: LucideIcons.mapPin,
                  title: 'Manage Addresses',
                  subtitle: 'Manage your saved addresses',
                  onTap: () => showManageAddressesSheet(
                    context,
                    userId: patient.id,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionLabel(label: 'My Healthcare'),
            const SizedBox(height: 8),
            _ProfileMenuGroup(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              items: [
                _ProfileMenuItem(
                  icon: LucideIcons.calendarCheck,
                  title: 'My Appointments',
                  subtitle: 'View upcoming and past appointments',
                  onTap: () => context.go('/appointments'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.bookmarkCheck,
                  title: 'Saved Doctors',
                  subtitle: 'View bookmarked healthcare professionals',
                  onTap: () => context.push('/doctors/saved'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.fileText,
                  title: 'Medical Records',
                  subtitle: 'Access personal medical documents',
                  onTap: () => context.go('/records'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.pill,
                  title: 'My Medications',
                  subtitle: 'Manage medication schedules & reminders',
                  onTap: () => context.push('/medications'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.creditCard,
                  title: 'Payments & Transactions',
                  subtitle: 'Invoices and payment history',
                  onTap: () => context.push('/payments'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionLabel(label: 'Preferences & Security'),
            const SizedBox(height: 8),
            _ProfileMenuGroup(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              items: [
                _ProfileMenuItem(
                  icon: LucideIcons.bell,
                  title: 'Notification Preferences',
                  subtitle: 'Manage healthcare and appointment alerts',
                  onTap: () => showNotificationPreferencesSheet(
                    context,
                    appointmentReminders: _apptReminders,
                    medicationReminders: _medReminders,
                    onSave: (appt, med) async {
                      setState(() {
                        _apptReminders = appt;
                        _medReminders = med;
                      });
                      await _syncPreferences(
                        apptReminders: appt,
                        medReminders: med,
                      );
                    },
                  ),
                ),
                _ProfileMenuItem(
                  key: const Key('profileAppearanceTile'),
                  icon: LucideIcons.palette,
                  title: 'Appearance',
                  subtitle: 'Manage Light, Dark and System theme',
                  trailingBadge: _themeLabel(themeMode),
                  onTap: () => showAppearanceSheet(
                    context,
                    ref,
                    onSyncTheme: (mode) => _syncPreferences(themeMode: mode),
                  ),
                ),
                _ProfileMenuItem(
                  key: const Key('profileLanguageTile'),
                  icon: LucideIcons.languages,
                  title: 'Language',
                  subtitle: 'Manage application language',
                  trailingBadge: _language,
                  onTap: () async {
                    final chosen = await showLanguageSheet(
                      context,
                      currentLanguage: _language,
                    );
                    if (chosen != null && mounted) {
                      setState(() => _language = chosen);
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString(_langPrefKey, chosen);
                    }
                  },
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.shield,
                  title: 'Account & Security',
                  subtitle: 'Manage password, email and access',
                  onTap: () => showAccountSecuritySheet(
                    context,
                    ref,
                    patient: patient,
                  ),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.lock,
                  title: 'Privacy & Data',
                  subtitle: 'Personal info, privacy & account deletion',
                  onTap: () => showPrivacyDataSheet(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionLabel(label: 'Help & Information'),
            const SizedBox(height: 8),
            _ProfileMenuGroup(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              items: [
                _ProfileMenuItem(
                  icon: LucideIcons.circleHelp,
                  title: 'Help & Support',
                  subtitle: 'Access the Help Center and support',
                  onTap: () => context.push('/support'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.messageSquare,
                  title: 'Send Feedback',
                  subtitle: 'Share feedback about the application',
                  onTap: () => showSendFeedbackSheet(context, ref),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.fileCheck,
                  title: 'Terms & Conditions',
                  subtitle: 'Review terms of service',
                  onTap: () => context.push('/terms'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.shieldCheck,
                  title: 'Privacy Policy',
                  subtitle: 'How Healora protects your data',
                  onTap: () => context.push('/privacy'),
                ),
                _ProfileMenuItem(
                  icon: LucideIcons.info,
                  title: 'About Healora',
                  subtitle: 'App version, information and team',
                  onTap: () => showAboutHealoraSheet(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const Key('profileLogOutButton'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                foregroundColor: AppColors.error,
                backgroundColor: isDark
                    ? const Color(0xFF281518)
                    : const Color(0xFFFFF5F5),
                side: BorderSide(
                  color: AppColors.error.withValues(alpha: 0.45),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _handleLogOut,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text(
                'Log Out',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Healora v1.0.0',
              textAlign: TextAlign.center,
              style: textTheme.labelSmall?.copyWith(color: primaryColor),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.patient,
    required this.initials,
    required this.completionPercent,
    required this.isDark,
    required this.onEditTap,
    required this.onCompleteTap,
  });

  final Patient patient;
  final String initials;
  final int completionPercent;
  final bool isDark;
  final VoidCallback onEditTap;
  final VoidCallback onCompleteTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isComplete = completionPercent >= 100;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0A6C63), Color(0xFF073E3B)]
              : const [Color(0xFF0A8577), Color(0xFF065F5B)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: onEditTap,
                customBorder: const CircleBorder(),
                child: Stack(
                  children: [
                    PatientAvatar(
                      radius: 28,
                      avatarUrl: patient.avatarUrl,
                      fallbackInitials: initials,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      foregroundColor: Colors.white,
                      initialsStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF065F5B),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 11,
                          color: Color(0xFF065F5B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Patient account',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patient.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      patient.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                key: const Key('profileHeroEditButton'),
                borderRadius: BorderRadius.circular(18),
                onTap: onEditTap,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.pencil,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Profile completion',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isComplete) ...[
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          '$completionPercent%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: completionPercent / 100.0,
                    minHeight: 6,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (!isComplete)
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Complete your profile for a more personal care experience.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TextButton(
                        key: const Key('heroCompleteProfileButton'),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF065F5B),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: onCompleteTap,
                        child: const Text(
                          'Complete Profile',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  const Text(
                    'Profile completed — your healthcare preferences are all set.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _ProfileMenuItem {
  const _ProfileMenuItem({
    this.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailingBadge,
    required this.onTap,
  });

  final Key? key;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailingBadge;
  final VoidCallback onTap;
}

class _ProfileMenuGroup extends StatelessWidget {
  const _ProfileMenuGroup({
    required this.surfaceColor,
    required this.borderColor,
    required this.items,
  });

  final Color surfaceColor;
  final Color borderColor;
  final List<_ProfileMenuItem> items;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final iconBg = isDark ? const Color(0xFF0F3B36) : const Color(0xFFE6F7F4);
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            InkWell(
              key: items[i].key,
              onTap: items[i].onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        items[i].icon,
                        size: 18,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (items[i].trailingBadge != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        items[i].trailingBadge!,
                        style: textTheme.labelSmall?.copyWith(
                          color: primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: subtleText,
                    ),
                  ],
                ),
              ),
            ),
            if (i < items.length - 1)
              Divider(
                height: 1,
                indent: 64,
                color: borderColor.withValues(alpha: 0.7),
              ),
          ],
        ],
      ),
    );
  }
}

class _ProfileLoadingSkeleton extends StatelessWidget {
  const _ProfileLoadingSkeleton({
    required this.isDark,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
  });

  final bool isDark;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    final shimmerColor =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Profile',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Loading account details...',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: subtleText),
                    ),
                  ],
                ),
                CircleAvatar(radius: 20, backgroundColor: shimmerColor),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              height: 180,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(radius: 26, backgroundColor: shimmerColor),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 14,
                              width: 140,
                              decoration: BoxDecoration(
                                color: shimmerColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 11,
                              width: 180,
                              decoration: BoxDecoration(
                                color: shimmerColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: shimmerColor.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Container(
              height: 16,
              width: 130,
              decoration: BoxDecoration(
                color: shimmerColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
