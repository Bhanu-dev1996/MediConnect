import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/account_security_screen.dart';
import 'package:mediconnect/features/profile/presentation/appearance_screen.dart';
import 'package:mediconnect/features/profile/presentation/change_email_screen.dart';
import 'package:mediconnect/features/profile/presentation/change_password_screen.dart';
import 'package:mediconnect/features/profile/presentation/delete_account_screen.dart';
import 'package:mediconnect/features/profile/presentation/language_screen.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_data.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_screen.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_screen.dart';
import 'package:mediconnect/features/profile/presentation/profile_sheets.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/help_centre_screen.dart';
import 'package:mediconnect/features/support/presentation/help_centre_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dedicated Settings screen organizing account, preferences, security,
/// support, legal information, and session actions with live search.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const String _langPrefKey = 'healora_app_language';
  static const String _apptRemPrefKey = 'healora_appt_reminders';
  static const String _medRemPrefKey = 'healora_med_reminders';
  static const String _authProviderKey = 'healora_auth_provider';
  static const String _openTicketsCountKey = 'healora_open_tickets_count';

  static const List<String> _popularSearchTerms = [
    'Password',
    'Notifications',
    'Dark mode',
    'Language',
    'Privacy',
    'Support',
  ];

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  bool _apptReminders = true;
  bool _medReminders = true;
  int _notifEnabledCount = 5;
  bool _notifChannelsPaused = false;
  String _language = 'English';
  bool _isGoogleSignIn = false;
  bool _remoteSyncFailed = false;
  bool _isOffline = false;
  bool _isSyncing = false;
  int _openTicketsCount = 0;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_onSearchFocusChanged);
    _loadPreferences();
  }

  @override
  void dispose() {
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final notifPrefs = await loadLocalNotificationPreferences();
    final tickets = await loadRecentSupportTickets();
    if (!mounted) return;
    setState(() {
      _language = prefs.getString(_langPrefKey) ?? 'English';
      _apptReminders = notifPrefs.appointmentReminders;
      _medReminders = notifPrefs.medicationReminders;
      _notifEnabledCount = notifPrefs.enabledCategoryCount;
      _notifChannelsPaused = notifPrefs.allDeliveryChannelsOff;
      _isGoogleSignIn = prefs.getString(_authProviderKey) == 'google';
      final activeCount = tickets.where((t) => t.isActive).length;
      _openTicketsCount = tickets.isNotEmpty
          ? activeCount
          : (prefs.getInt(_openTicketsCountKey) ?? 0);
    });

    if (const bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false)) {
      return;
    }

    await _fetchRemotePreferences();
  }

  Future<void> _fetchRemotePreferences() async {
    if (mounted) setState(() => _isSyncing = true);
    try {
      final res = await ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>('/preferences');
      final data = res.data;
      if (!mounted) return;
      if (data != null) {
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
          _remoteSyncFailed = false;
          _isOffline = false;
          _isSyncing = false;
        });
      } else {
        setState(() {
          _remoteSyncFailed = false;
          _isOffline = false;
          _isSyncing = false;
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final noNetwork = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout;
      setState(() {
        _remoteSyncFailed = true;
        _isOffline = noNetwork;
        _isSyncing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _remoteSyncFailed = true;
        _isSyncing = false;
      });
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
      if (mounted) {
        setState(() {
          _remoteSyncFailed = false;
          _isOffline = false;
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _remoteSyncFailed = true;
        _isOffline = e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout;
      });
    } catch (_) {
      if (mounted) setState(() => _remoteSyncFailed = true);
    }
  }

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  String _notificationsSummary() {
    if (_remoteSyncFailed) return 'Unavailable';
    if (_notifChannelsPaused || _notifEnabledCount == 0) return 'Paused';
    if (_apptReminders && _medReminders && _notifEnabledCount == 5) {
      return 'Customized';
    }
    return '$_notifEnabledCount of 8';
  }

  String _initials(Patient patient) {
    final parts = patient.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'H';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openNotifications() async {
    final router = GoRouter.maybeOf(context);
    final updated = router != null
        ? await router.push<bool>('/profile/settings/notifications')
        : await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => const NotificationPreferencesScreen(),
            ),
          );
    if (!mounted) return;
    await _loadPreferences();
    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification preferences updated.'),
        ),
      );
    }
  }

  Future<void> _openAppearance() async {
    final router = GoRouter.maybeOf(context);
    final updated = router != null
        ? await router.push<bool>('/profile/settings/appearance')
        : await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => const AppearanceScreen(),
            ),
          );
    if (updated == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appearance updated successfully.'),
        ),
      );
    }
  }

  Future<void> _openLanguage() async {
    final router = GoRouter.maybeOf(context);
    final chosen = router != null
        ? await router.push<String>('/profile/settings/language')
        : await Navigator.of(context).push<String>(
            MaterialPageRoute<String>(
              builder: (_) => const LanguageScreen(),
            ),
          );
    if (chosen == null || !mounted) return;
    setState(() => _language = chosen);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Language updated successfully.'),
      ),
    );
  }

  Future<void> _openAccountSecurity() async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/profile/settings/account-security');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const AccountSecurityScreen(),
        ),
      );
    }
    if (mounted) {
      await _loadPreferences();
    }
  }

  Future<void> _handleChangePassword(Patient patient) async {
    if (_isOffline) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/profile/settings/change-password');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ChangePasswordScreen(),
        ),
      );
    }
  }

  Future<void> _showChangeEmailDialog(Patient patient) async {
    if (_isOffline) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/profile/settings/change-email');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ChangeEmailScreen(),
        ),
      );
    }
  }

  Future<void> _openPrivacyData() async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/profile/settings/privacy-data');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const PrivacyDataScreen(),
        ),
      );
    }
  }

  void _showGoogleSecurityInfo() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Google Account Security'),
        content: const Text(
          'Your Healora session uses Google Sign-In. Manage your password, recovery email, and two-step verification from myaccount.google.com/security.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSupportTicketsSheet() async {
    final tickets = await loadRecentSupportTickets();
    if (!mounted) return;
    await showMySupportTicketsSheet(
      context,
      tickets: tickets,
      onContactSupport: () {
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.push('/support');
        }
      },
    );
    await _loadPreferences();
  }

  Future<void> _openHelpCentre() async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/help-centre');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const HelpCentreScreen()),
      );
    }
    await _loadPreferences();
  }

  Future<void> _handleLogOut() async {
    final patient = ref.read(authControllerProvider).value;
    await showLogoutConfirmationSheet(
      context,
      patient: patient,
      isOffline: _isOffline,
      onPerformSignOut: () =>
          ref.read(authControllerProvider.notifier).signOut(),
    );
  }

  Future<void> _handleDeleteAccount() async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/profile/settings/delete-account');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const DeleteAccountScreen(),
        ),
      );
    }
  }

  void _navigateToAccount(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/profile/personal-details');
    } else {
      Navigator.of(context).maybePop();
    }
  }

  List<_SettingsSectionData> _buildSections({
    required Patient? patient,
    required ThemeMode themeMode,
    required bool isDark,
  }) {
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final hasAccount = patient != null;

    final preferencesSection = _SettingsSectionData(
      title: 'Preferences',
      trailingNote: !_remoteSyncFailed && !_isOffline ? 'Synced with account' : null,
      items: [
        _SettingsItemData(
          id: 'notifications',
          icon: !_notifChannelsPaused && _notifEnabledCount > 0
              ? LucideIcons.bell
              : LucideIcons.bellOff,
          title: 'Notifications',
          subtitle: _isOffline
              ? 'Saved locally on this device.'
              : '$_notifEnabledCount of 8 categories enabled.',
          trailingLabel: _notificationsSummary(),
          trailingTone: _remoteSyncFailed
              ? _BadgeTone.neutral
              : (!_notifChannelsPaused && _notifEnabledCount > 0
                  ? _BadgeTone.teal
                  : _BadgeTone.amber),
          keywords: const [
            'notifications',
            'alerts',
            'reminders',
            'medication',
            'appointment',
          ],
          onTap: _openNotifications,
        ),
        _SettingsItemData(
          id: 'appearance',
          icon: LucideIcons.palette,
          title: 'Appearance',
          subtitle: _isOffline
              ? 'Saved locally on this device.'
              : 'Theme, text size & motion.',
          trailingLabel: _themeLabel(themeMode),
          trailingTone: _BadgeTone.teal,
          keywords: const ['appearance', 'theme', 'dark mode', 'light mode', 'system'],
          onTap: _openAppearance,
        ),
        _SettingsItemData(
          id: 'language',
          icon: LucideIcons.globe,
          title: 'Language',
          subtitle: _isOffline
              ? 'Saved locally on this device.'
              : 'Choose your preferred language.',
          trailingLabel: _language == 'System Default' ? 'System' : _language,
          trailingTone: _BadgeTone.teal,
          keywords: const ['language', 'english', 'hindi', 'tamil', 'telugu', 'kannada'],
          onTap: _openLanguage,
        ),
      ],
    );

    final securityItems = <_SettingsItemData>[
      if (hasAccount)
        _SettingsItemData(
          id: 'account_security',
          icon: LucideIcons.shieldCheck,
          title: 'Account & Security',
          subtitle: _isGoogleSignIn
              ? 'Connected via Google Account.'
              : 'Manage your sign-in and account protection.',
          trailingLabel: _isGoogleSignIn ? 'Google' : null,
          trailingTone: _BadgeTone.teal,
          keywords: const ['account', 'security', 'sign in', 'password', 'protection'],
          onTap: _openAccountSecurity,
        ),
      if (hasAccount && !_isGoogleSignIn) ...[
        _SettingsItemData(
          id: 'change_password',
          icon: _isOffline ? LucideIcons.cloudOff : LucideIcons.lock,
          title: 'Change Password',
          subtitle: _isOffline
              ? 'Requires internet connection.'
              : 'Update your account password.',
          disabled: _isOffline,
          keywords: const ['password', 'change password', 'reset password', 'security'],
          onTap: _isOffline ? null : () => _handleChangePassword(patient),
        ),
        _SettingsItemData(
          id: 'change_email',
          icon: _isOffline ? LucideIcons.cloudOff : LucideIcons.mail,
          title: 'Change Email Address',
          subtitle: _isOffline
              ? 'Requires internet connection.'
              : 'Manage your account email.',
          disabled: _isOffline,
          keywords: const ['email', 'change email', 'account email', 'security'],
          onTap: _isOffline ? null : () => _showChangeEmailDialog(patient),
        ),
      ],
      _SettingsItemData(
        id: 'privacy_data',
        icon: LucideIcons.eye,
        title: 'Privacy & Data',
        subtitle: _remoteSyncFailed
            ? 'Remote consent status couldn\'t be verified.'
            : 'Manage your personal information and privacy.',
        trailingLabel: _remoteSyncFailed ? 'Unavailable' : null,
        trailingTone: _BadgeTone.neutral,
        keywords: const ['privacy', 'data', 'personal information', 'delete'],
        onTap: () => _openPrivacyData(),
      ),
    ];

    final accountSecuritySection = _SettingsSectionData(
      title: 'Account & Security',
      customFooter: hasAccount && _isGoogleSignIn
          ? _GoogleManagedPasswordCard(
              isDark: isDark,
              primaryColor: primaryColor,
              onOpenSecurity: _showGoogleSecurityInfo,
            )
          : null,
      items: securityItems,
    );

    final helpSupportSection = _SettingsSectionData(
      title: 'Help & Support',
      items: [
        _SettingsItemData(
          id: 'help_centre',
          icon: LucideIcons.circleHelp,
          title: 'Help Centre',
          subtitle: 'Find answers and helpful guides.',
          keywords: const ['help', 'faq', 'faqs', 'centre', 'center', 'support', 'guides'],
          onTap: _openHelpCentre,
        ),
        _SettingsItemData(
          id: 'contact_support',
          icon: LucideIcons.headphones,
          title: 'Contact Support',
          subtitle: 'Get assistance with your account.',
          keywords: const ['contact', 'support', 'assistance', 'help'],
          onTap: () => context.push('/support'),
        ),
        _SettingsItemData(
          id: 'support_tickets',
          icon: LucideIcons.ticket,
          title: 'My Support Tickets',
          subtitle: 'View your support requests.',
          trailingLabel: _openTicketsCount > 0 ? '$_openTicketsCount open' : null,
          trailingTone: _BadgeTone.teal,
          keywords: const ['tickets', 'support', 'requests'],
          onTap: _showSupportTicketsSheet,
        ),
        _SettingsItemData(
          id: 'send_feedback',
          icon: LucideIcons.messageSquare,
          title: 'Send Feedback',
          subtitle: 'Help us improve Healora.',
          keywords: const ['feedback', 'review', 'rate', 'support'],
          onTap: () => showSendFeedbackSheet(context, ref),
        ),
      ],
    );

    final legalSection = _SettingsSectionData(
      title: 'Legal & Information',
      items: [
        _SettingsItemData(
          id: 'terms',
          icon: LucideIcons.fileText,
          title: 'Terms & Conditions',
          subtitle: 'Read the application terms.',
          keywords: const ['terms', 'conditions', 'legal', 'agreement'],
          onTap: () => context.push('/terms'),
        ),
        _SettingsItemData(
          id: 'privacy_policy',
          icon: LucideIcons.shieldCheck,
          title: 'Privacy Policy',
          subtitle: 'Learn how information is handled.',
          keywords: const ['privacy', 'policy', 'legal', 'data'],
          onTap: () => context.push('/privacy'),
        ),
        _SettingsItemData(
          id: 'about_healora',
          icon: LucideIcons.info,
          title: 'About Healora',
          subtitle: 'Learn more about the application.',
          keywords: const ['about', 'healora', 'version', 'info'],
          onTap: () => showAboutHealoraSheet(context),
        ),
      ],
    );

    final accountActionsSection = _SettingsSectionData(
      title: 'Account Actions',
      items: [
        _SettingsItemData(
          id: 'logout',
          icon: LucideIcons.logOut,
          title: _isOffline ? 'Log Out (Local)' : 'Log Out',
          subtitle: 'Sign out of your current session.',
          destructive: true,
          keywords: const ['log out', 'logout', 'sign out', 'session'],
          onTap: _handleLogOut,
        ),
        if (hasAccount)
          _SettingsItemData(
            id: 'delete_account',
            icon: LucideIcons.trash2,
            title: 'Delete Account',
            subtitle: 'Manage permanent account deletion.',
            destructive: true,
            keywords: const ['delete', 'delete account', 'remove account', 'erase'],
            onTap: _handleDeleteAccount,
          ),
      ],
    );

    if (!hasAccount) {
      return [
        preferencesSection,
        helpSupportSection,
        legalSection,
      ];
    }

    return [
      preferencesSection,
      accountSecuritySection,
      helpSupportSection,
      legalSection,
      accountActionsSection,
    ];
  }

  List<_SettingsSectionData> _filterSections(
    List<_SettingsSectionData> sections,
    String query,
  ) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return sections;
    final terms = normalized
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final filtered = <_SettingsSectionData>[];
    for (final section in sections) {
      final matchingItems = section.items.where((item) {
        final haystack = [
          item.title,
          item.subtitle,
          section.title,
          ...item.keywords,
        ].join(' ').toLowerCase();
        return terms.every(haystack.contains);
      }).toList();
      if (matchingItems.isNotEmpty) {
        filtered.add(
          _SettingsSectionData(
            title: section.title,
            trailingNote: section.trailingNote,
            items: matchingItems,
          ),
        );
      }
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final patient = authState.value;
    final isLoading = authState.isLoading && patient == null;
    final hasAccountError = !authState.isLoading && patient == null;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final query = _searchController.text;
    final trimmedQuery = query.trim();
    final isSearching = trimmedQuery.isNotEmpty;
    final showPopularChips =
        _searchFocusNode.hasFocus && trimmedQuery.isEmpty;

    final allSections = _buildSections(
      patient: patient,
      themeMode: themeMode,
      isDark: isDark,
    );
    final visibleSections =
        isSearching ? _filterSections(allSections, trimmedQuery) : allSections;
    final totalMatches = visibleSections.fold<int>(
      0,
      (sum, section) => sum + section.items.length,
    );

    final width = MediaQuery.sizeOf(context).width;
    final isTablet = width >= 760;

    return Scaffold(
      body: SafeArea(
        child: isLoading
            ? _SettingsLoadingSkeleton(
                isDark: isDark,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
              )
            : isTablet
                ? _buildTabletBody(
                    context: context,
                    patient: patient,
                    hasAccountError: hasAccountError,
                    isDark: isDark,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                    visibleSections: visibleSections,
                    trimmedQuery: trimmedQuery,
                    isSearching: isSearching,
                    showPopularChips: showPopularChips,
                    totalMatches: totalMatches,
                  )
                : _buildMobileBody(
                    context: context,
                    patient: patient,
                    hasAccountError: hasAccountError,
                    isDark: isDark,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                    visibleSections: visibleSections,
                    trimmedQuery: trimmedQuery,
                    isSearching: isSearching,
                    showPopularChips: showPopularChips,
                    totalMatches: totalMatches,
                  ),
      ),
    );
  }

  Widget _buildMobileBody({
    required BuildContext context,
    required Patient? patient,
    required bool hasAccountError,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
    required List<_SettingsSectionData> visibleSections,
    required String trimmedQuery,
    required bool isSearching,
    required bool showPopularChips,
    required int totalMatches,
  }) {
    return Column(
      children: [
        _SettingsTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          textTheme: textTheme,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
            children: [
              if (!isSearching && !showPopularChips) ...[
                if (patient != null) ...[
                  Text(
                    'Make Healora yours.',
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Personalize your experience and manage your account preferences.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: subtleText,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsHeroCard(
                    patient: patient,
                    initials: _initials(patient),
                    isGoogleSignIn: _isGoogleSignIn,
                    isDark: isDark,
                    onManageAccount: () => _navigateToAccount(context),
                  ),
                  const SizedBox(height: 14),
                ] else if (hasAccountError) ...[
                  _AccountUnavailableCard(
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    subtleText: subtleText,
                    onRetry: () => ref.invalidate(authControllerProvider),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
              if (_remoteSyncFailed || _isOffline) ...[
                _SyncStatusBanner(
                  isOffline: _isOffline,
                  isSyncing: _isSyncing,
                  isDark: isDark,
                  onRetrySync: _fetchRemotePreferences,
                ),
                const SizedBox(height: 14),
              ],
              _SettingsSearchBar(
                controller: _searchController,
                focusNode: _searchFocusNode,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                onChanged: (_) => setState(() {}),
                onClear: () {
                  _searchController.clear();
                  setState(() {});
                },
              ),
              if (showPopularChips) ...[
                const SizedBox(height: 14),
                _PopularSearchChips(
                  terms: _popularSearchTerms,
                  activeTerm: trimmedQuery,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onSelect: (term) {
                    _searchController.text = term;
                    _searchController.selection = TextSelection.fromPosition(
                      TextPosition(offset: term.length),
                    );
                    setState(() {});
                  },
                ),
              ],
              const SizedBox(height: 18),
              if (isSearching && totalMatches == 0)
                _EmptySearchCard(
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onClearSearch: () {
                    _searchController.clear();
                    setState(() {});
                  },
                )
              else if (!showPopularChips) ...[
                if (isSearching) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      '$totalMatches matching ${totalMatches == 1 ? 'setting' : 'settings'}',
                      style: textTheme.labelMedium?.copyWith(
                        color: subtleText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                for (var i = 0; i < visibleSections.length; i++) ...[
                  _SettingsSectionBlock(
                    section: visibleSections[i],
                    query: trimmedQuery,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                  ),
                  if (i != visibleSections.length - 1)
                    const SizedBox(height: 18),
                ],
                if (!isSearching && patient != null) ...[
                  const SizedBox(height: 18),
                  _PrivacyHighlightCard(
                    isDark: isDark,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    onManagePrivacy: () => _openPrivacyData(),
                  ),
                ],
                if (!isSearching) ...[
                  const SizedBox(height: 22),
                  _SettingsBrandFooter(
                    isDark: isDark,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required BuildContext context,
    required Patient? patient,
    required bool hasAccountError,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
    required List<_SettingsSectionData> visibleSections,
    required String trimmedQuery,
    required bool isSearching,
    required bool showPopularChips,
    required int totalMatches,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _BackSquareButton(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Settings',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Personalize your experience and manage your account preferences.',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              SizedBox(
                width: 300,
                child: _SettingsSearchBar(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  onChanged: (_) => setState(() {}),
                  onClear: () {
                    _searchController.clear();
                    setState(() {});
                  },
                ),
              ),
            ],
          ),
          if (showPopularChips) ...[
            const SizedBox(height: 12),
            _PopularSearchChips(
              terms: _popularSearchTerms,
              activeTerm: trimmedQuery,
              isDark: isDark,
              borderColor: borderColor,
              surfaceColor: surfaceColor,
              primaryColor: primaryColor,
              subtleText: subtleText,
              onSelect: (term) {
                _searchController.text = term;
                setState(() {});
              },
            ),
          ],
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 320,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (patient != null)
                      _SettingsHeroCard(
                        patient: patient,
                        initials: _initials(patient),
                        isGoogleSignIn: _isGoogleSignIn,
                        isDark: isDark,
                        onManageAccount: () => _navigateToAccount(context),
                      )
                    else if (hasAccountError)
                      _AccountUnavailableCard(
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                        onRetry: () => ref.invalidate(authControllerProvider),
                      ),
                    const SizedBox(height: 16),
                    _PrivacyHighlightCard(
                      isDark: isDark,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onManagePrivacy: () => _openPrivacyData(),
                    ),
                    const SizedBox(height: 16),
                    _SettingsBrandFooter(
                      isDark: isDark,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      asCard: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_remoteSyncFailed || _isOffline) ...[
                      _SyncStatusBanner(
                        isOffline: _isOffline,
                        isSyncing: _isSyncing,
                        isDark: isDark,
                        onRetrySync: _fetchRemotePreferences,
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (isSearching && totalMatches == 0)
                      _EmptySearchCard(
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onClearSearch: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    else ...[
                      if (isSearching)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            '$totalMatches matching ${totalMatches == 1 ? 'setting' : 'settings'}',
                            style: textTheme.labelMedium?.copyWith(
                              color: subtleText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      for (var i = 0; i < visibleSections.length; i++) ...[
                        _SettingsSectionBlock(
                          section: visibleSections[i],
                          query: trimmedQuery,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                        ),
                        if (i != visibleSections.length - 1)
                          const SizedBox(height: 18),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsTopBar extends StatelessWidget {
  const _SettingsTopBar({
    required this.surfaceColor,
    required this.borderColor,
    required this.textTheme,
  });

  final Color surfaceColor;
  final Color borderColor;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _BackSquareButton(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
              ),
            ),
            Text(
              'Settings',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackSquareButton extends StatelessWidget {
  const _BackSquareButton({
    required this.surfaceColor,
    required this.borderColor,
  });

  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        key: const Key('settingsBackButton'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.arrow_back_rounded, size: 20),
        ),
      ),
    );
  }
}

class _SettingsHeroCard extends StatelessWidget {
  const _SettingsHeroCard({
    required this.patient,
    required this.initials,
    required this.isGoogleSignIn,
    required this.isDark,
    required this.onManageAccount,
  });

  final Patient patient;
  final String initials;
  final bool isGoogleSignIn;
  final bool isDark;
  final VoidCallback onManageAccount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0A6B60), Color(0xFF064841)]
              : const [Color(0xFF087F72), Color(0xFF066359)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.2),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PatientAvatar(
                radius: 26,
                avatarUrl: patient.avatarUrl,
                fallbackInitials: initials,
                backgroundColor: Colors.white.withValues(alpha: 0.18),
                foregroundColor: Colors.white,
                initialsStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patient.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patient.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (isGoogleSignIn)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Signed in with Google',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      Text(
                        'Patient Account',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.76),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Material(
            color: Colors.black.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const Key('settingsManageAccountButton'),
              borderRadius: BorderRadius.circular(12),
              onTap: onManageAccount,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Manage Account',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSearchBar extends StatelessWidget {
  const _SettingsSearchBar({
    required this.controller,
    required this.focusNode,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final active = focusNode.hasFocus || controller.text.trim().isNotEmpty;
    return TextField(
      key: const Key('settingsSearchField'),
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search settings',
        filled: true,
        fillColor: surfaceColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        prefixIcon: Icon(
          LucideIcons.search,
          size: 18,
          color: active ? primaryColor : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                key: const Key('settingsSearchClearButton'),
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onClear,
              )
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: active ? primaryColor : borderColor,
            width: active ? 1.5 : 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryColor, width: 1.6),
        ),
      ),
    );
  }
}

class _PopularSearchChips extends StatelessWidget {
  const _PopularSearchChips({
    required this.terms,
    required this.activeTerm,
    required this.isDark,
    required this.borderColor,
    required this.surfaceColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onSelect,
  });

  final List<String> terms;
  final String activeTerm;
  final bool isDark;
  final Color borderColor;
  final Color surfaceColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Popular searches',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: subtleText,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final term in terms)
              Builder(
                builder: (context) {
                  final selected =
                      activeTerm.toLowerCase() == term.toLowerCase();
                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => onSelect(term),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFE6F7F4))
                            : surfaceColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? primaryColor : borderColor,
                        ),
                      ),
                      child: Text(
                        term,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? primaryColor : null,
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _SettingsSectionBlock extends StatelessWidget {
  const _SettingsSectionBlock({
    required this.section,
    required this.query,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
  });

  final _SettingsSectionData section;
  final String query;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  section.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (section.trailingNote != null && query.isEmpty)
                Text(
                  section.trailingNote!,
                  style: textTheme.labelSmall?.copyWith(
                    color: subtleText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < section.items.length; i++) ...[
                _SettingsRowTile(
                  item: section.items[i],
                  query: query,
                  isDark: isDark,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                ),
                if (i != section.items.length - 1 ||
                    section.customFooter != null)
                  Divider(height: 1, thickness: 1, color: borderColor),
              ],
              if (section.customFooter != null) section.customFooter!,
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsRowTile extends StatelessWidget {
  const _SettingsRowTile({
    required this.item,
    required this.query,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
  });

  final _SettingsItemData item;
  final String query;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    final iconBg = item.destructive
        ? (isDark ? const Color(0xFF2B1518) : const Color(0xFFFEE2E2))
        : item.disabled
            ? (isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9))
            : (isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4));
    final iconFg = item.destructive
        ? AppColors.error
        : item.disabled
            ? subtleText
            : primaryColor;

    final trailingColor = switch (item.trailingTone) {
      _BadgeTone.teal => primaryColor,
      _BadgeTone.amber => AppColors.warningText,
      _BadgeTone.neutral => subtleText,
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('settingsItem_${item.id}'),
        onTap: item.disabled ? null : item.onTap,
        child: Opacity(
          opacity: item.disabled ? 0.65 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(item.icon, size: 18, color: iconFg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HighlightedTitle(
                        text: item.title,
                        query: query,
                        color: item.destructive ? AppColors.error : null,
                        highlightBg: isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFCCFBF1),
                        highlightFg: primaryColor,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: subtleText,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.trailingLabel != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    flex: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: item.trailingTone == _BadgeTone.teal
                            ? (isDark
                                ? const Color(0xFF0E3330)
                                : const Color(0xFFE6F7F4))
                            : (isDark
                                ? AppColors.darkSurfaceAlt
                                : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        item.trailingLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: trailingColor,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: item.destructive ? AppColors.error : subtleText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedTitle extends StatelessWidget {
  const _HighlightedTitle({
    required this.text,
    required this.query,
    required this.highlightBg,
    required this.highlightFg,
    this.color,
  });

  final String text;
  final String query;
  final Color? color;
  final Color highlightBg;
  final Color highlightFg;

  @override
  Widget build(BuildContext context) {
    final q = query.trim();
    final baseStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
    if (q.isEmpty) {
      return Text(text, style: baseStyle);
    }
    final lower = text.toLowerCase();
    final qLower = q.toLowerCase();
    final idx = lower.indexOf(qLower);
    if (idx < 0) {
      return Text(text, style: baseStyle);
    }

    final before = text.substring(0, idx);
    final match = text.substring(idx, idx + q.length);
    final after = text.substring(idx + q.length);

    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: highlightBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                match,
                style: baseStyle.copyWith(
                  color: highlightFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }
}

class _GoogleManagedPasswordCard extends StatelessWidget {
  const _GoogleManagedPasswordCard({
    required this.isDark,
    required this.primaryColor,
    required this.onOpenSecurity,
  });

  final bool isDark;
  final Color primaryColor;
  final VoidCallback onOpenSecurity;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.lock, size: 17, color: primaryColor),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Password Managed by Google',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Your account uses Google Sign-In. Update your password or two-step verification directly in your Google Account settings.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onOpenSecurity,
              icon: const Icon(LucideIcons.externalLink, size: 15),
              label: const Text('Open Google Security'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyHighlightCard extends StatelessWidget {
  const _PrivacyHighlightCard({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onManagePrivacy,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onManagePrivacy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF194B46) : const Color(0xFFB8EAE2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.shieldCheck,
                  size: 18,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your privacy matters.',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Review your preferences and manage the personal information you choose to share.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: subtleText,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.eye, size: 15, color: primaryColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Control who can view your health profile',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(LucideIcons.bell, size: 15, color: primaryColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Update communication and sharing settings anytime',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('settingsManagePrivacyButton'),
            onPressed: onManagePrivacy,
            child: const Text('Manage Privacy ->'),
          ),
        ],
      ),
    );
  }
}

class _SettingsBrandFooter extends StatelessWidget {
  const _SettingsBrandFooter({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.borderColor,
    required this.surfaceColor,
    this.asCard = false,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final Color borderColor;
  final Color surfaceColor;
  final bool asCard;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
            shape: BoxShape.circle,
          ),
          child: Icon(
            LucideIcons.heartHandshake,
            size: 18,
            color: primaryColor,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'healora.',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Healthcare, closer to you.',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Version 1.0.0',
                style: TextStyle(fontSize: 11, color: subtleText),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Portfolio Demo',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    if (!asCard) return Center(child: content);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: content,
    );
  }
}

class _EmptySearchCard extends StatelessWidget {
  const _EmptySearchCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onClearSearch,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.searchX, size: 22, color: primaryColor),
          ),
          const SizedBox(height: 14),
          const Text(
            'No settings found.',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Try searching with a different keyword.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subtleText),
          ),
          const SizedBox(height: 18),
          FilledButton(
            key: const Key('settingsEmptyClearSearchButton'),
            onPressed: onClearSearch,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
            child: const Text('Clear Search'),
          ),
        ],
      ),
    );
  }
}

class _SyncStatusBanner extends StatelessWidget {
  const _SyncStatusBanner({
    required this.isOffline,
    required this.isSyncing,
    required this.isDark,
    required this.onRetrySync,
  });

  final bool isOffline;
  final bool isSyncing;
  final bool isDark;
  final VoidCallback onRetrySync;

  @override
  Widget build(BuildContext context) {
    final bgColor = isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF7E6);
    final border = isDark ? const Color(0xFF5A4319) : const Color(0xFFF5D89A);
    final fg = isDark ? const Color(0xFFFBBF24) : AppColors.warningText;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOffline ? LucideIcons.wifiOff : LucideIcons.cloudOff,
                size: 18,
                color: fg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isOffline
                      ? "You're offline."
                      : "Couldn't sync remote preferences",
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isOffline
                ? 'Some account settings may be unavailable until you reconnect.'
                : 'Showing your last confirmed settings where available. Some synced preferences may be out of date.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: isSyncing ? null : onRetrySync,
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: Text(isSyncing ? 'Retrying...' : 'Retry Sync'),
            style: OutlinedButton.styleFrom(
              foregroundColor: fg,
              side: BorderSide(color: border),
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountUnavailableCard extends StatelessWidget {
  const _AccountUnavailableCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onRetry,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.wifiOff, size: 20, color: subtleText),
          ),
          const SizedBox(height: 12),
          const Text(
            'Account Information Unavailable',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            "We couldn't load your account details right now. You can still adjust local app preferences below.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 16),
            label: const Text('Retry'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsLoadingSkeleton extends StatelessWidget {
  const _SettingsLoadingSkeleton({
    required this.isDark,
    required this.borderColor,
    required this.surfaceColor,
  });

  final bool isDark;
  final Color borderColor;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    final shimmer =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    return Column(
      children: [
        _SettingsTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          textTheme: Theme.of(context).textTheme,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Container(
                height: 136,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0A6B60)
                      : const Color(0xFF087F72),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 14,
                                width: 140,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.24),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                height: 11,
                                width: 180,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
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
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                height: 14,
                width: 96,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: shimmer,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: shimmer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                height: 14,
                                decoration: BoxDecoration(
                                  color: shimmer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i != 2) Divider(height: 1, color: borderColor),
                    ],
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

enum _BadgeTone { teal, amber, neutral }

class _SettingsSectionData {
  const _SettingsSectionData({
    required this.title,
    required this.items,
    this.trailingNote,
    this.customFooter,
  });

  final String title;
  final String? trailingNote;
  final List<_SettingsItemData> items;
  final Widget? customFooter;
}

class _SettingsItemData {
  const _SettingsItemData({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailingLabel,
    this.trailingTone = _BadgeTone.neutral,
    this.destructive = false,
    this.disabled = false,
    this.keywords = const [],
    this.onTap,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailingLabel;
  final _BadgeTone trailingTone;
  final bool destructive;
  final bool disabled;
  final List<String> keywords;
  final VoidCallback? onTap;
}
