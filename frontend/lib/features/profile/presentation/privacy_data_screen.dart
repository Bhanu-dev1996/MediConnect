import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/delete_account_screen.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_models.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dedicated Privacy & Data screen giving patients transparent control over
/// consent toggles, app permissions, data exports, local cache, and deletion.
class PrivacyDataScreen extends ConsumerStatefulWidget {
  const PrivacyDataScreen({super.key});

  @override
  ConsumerState<PrivacyDataScreen> createState() => _PrivacyDataScreenState();
}

class _PrivacyDataScreenState extends ConsumerState<PrivacyDataScreen> {
  static const String _authProviderKey = 'healora_auth_provider';

  final GlobalKey _permissionsKey = GlobalKey();
  final GlobalKey _yourDataKey = GlobalKey();

  PrivacyPreferencesData _initialPrefs = const PrivacyPreferencesData();
  PrivacyPreferencesData _draftPrefs = const PrivacyPreferencesData();
  double _cacheMb = 14.2;
  bool _isGoogleSignIn = false;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _cacheClearedBanner = false;
  String? _saveErrorBanner;
  bool _allowPopOnce = false;

  bool get _isDirty => _draftPrefs != _initialPrefs;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var privacyPrefs = await loadPrivacyPreferences();
      if (!kUseMockData) {
        try {
          final remote =
              await ref.read(phase3ApiServiceProvider).fetchPreferences();
          final rawPrivacy = remote['privacy_preferences'];
          if (rawPrivacy is Map<String, dynamic> && rawPrivacy.isNotEmpty) {
            privacyPrefs = PrivacyPreferencesData.fromJson(rawPrivacy);
            await savePrivacyPreferences(privacyPrefs);
          }
        } catch (_) {}
      }
      final savedCache =
          prefs.getDouble(PrivacyPreferencesData.cacheMbStorageKey);
      if (!mounted) return;
      setState(() {
        _initialPrefs = privacyPrefs;
        _draftPrefs = privacyPrefs;
        _cacheMb = savedCache ?? 14.2;
        _isGoogleSignIn = prefs.getString(_authProviderKey) == 'google';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleBackOrPop() async {
    if (_isSaving) return;
    if (_isDirty) {
      final discard = await showDiscardPrivacyChangesSheet(context);
      if (!discard || !mounted) return;
    }
    _allowPopOnce = true;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _savePreferences() async {
    if (_isSaving || !_isDirty) return;
    setState(() {
      _isSaving = true;
      _saveErrorBanner = null;
    });

    try {
      if (!kUseMockData) {
        await ref.read(phase3ApiServiceProvider).updatePreferences({
          'privacy_preferences': _draftPrefs.toJson(),
        });
      }
      await savePrivacyPreferences(_draftPrefs);
      final dateStr = DateFormat('d MMMM yyyy').format(DateTime.now());
      final changedEntries = <PrivacyPreferenceHistoryItem>[];
      if (_draftPrefs.optionalAnalytics != _initialPrefs.optionalAnalytics) {
        changedEntries.add(
          PrivacyPreferenceHistoryItem(
            title: 'Optional Usage Analytics',
            enabled: _draftPrefs.optionalAnalytics,
            dateLabel: dateStr,
          ),
        );
      }
      if (_draftPrefs.personalizedExperience !=
          _initialPrefs.personalizedExperience) {
        changedEntries.add(
          PrivacyPreferenceHistoryItem(
            title: 'Personalized Experience',
            enabled: _draftPrefs.personalizedExperience,
            dateLabel: dateStr,
          ),
        );
      }
      if (_draftPrefs.diagnosticReports != _initialPrefs.diagnosticReports) {
        changedEntries.add(
          PrivacyPreferenceHistoryItem(
            title: 'Optional Diagnostic Reports',
            enabled: _draftPrefs.diagnosticReports,
            dateLabel: dateStr,
          ),
        );
      }
      await appendPrivacyHistory(changedEntries);

      if (!mounted) return;
      setState(() {
        _initialPrefs = _draftPrefs;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Privacy preferences saved.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveErrorBanner =
            'Unable to sync preference changes. Local collection remains paused.';
      });
    }
  }

  Future<void> _clearCache() async {
    final confirmed = await showClearCacheSheet(context);
    if (!confirmed || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(PrivacyPreferencesData.cacheMbStorageKey, 0.0);
    if (!mounted) return;
    setState(() {
      _cacheMb = 0.0;
      _cacheClearedBanner = true;
    });
  }

  Future<void> _handleDeleteAccount(Patient patient) async {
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

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<AppPermissionInfo> _permissions() {
    final mobileCapable = !kIsWeb;
    return [
      AppPermissionInfo(
        id: 'camera',
        title: 'Camera Access',
        shortSummary:
            'Used when you take a profile picture or capture a document.',
        detailDescription:
            'Used when you take a profile picture or capture a document through a supported feature.',
        status: mobileCapable
            ? PermissionAccessStatus.allowed
            : PermissionAccessStatus.notAvailable,
      ),
      AppPermissionInfo(
        id: 'photos',
        title: 'Photos & Files',
        shortSummary:
            'Used when you select a profile picture or upload a document.',
        detailDescription:
            'Used when you select a profile picture or upload a document. Previously uploaded documents are separate from device-level permissions.',
        status: mobileCapable
            ? PermissionAccessStatus.limited
            : PermissionAccessStatus.notAvailable,
      ),
      const AppPermissionInfo(
        id: 'notifications',
        title: 'Notifications',
        shortSummary: 'Used for appointment reminders and account updates.',
        detailDescription:
            'Used for supported appointment reminders, medication reminders and account updates.',
        status: PermissionAccessStatus.allowed,
        hasNotificationShortcut: true,
      ),
      const AppPermissionInfo(
        id: 'location',
        title: 'Location Access',
        shortSummary: 'Used for optional location-based facility discovery.',
        detailDescription:
            'Used only when you choose a supported location-based facility discovery feature. Manual city selection is always available.',
        status: PermissionAccessStatus.notAvailable,
      ),
      AppPermissionInfo(
        id: 'microphone',
        title: 'Microphone Access',
        shortSummary: 'Used during supported online consultation features.',
        detailDescription:
            'Used during supported online video consultation features when joining a call.',
        status: mobileCapable
            ? PermissionAccessStatus.allowed
            : PermissionAccessStatus.notAvailable,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final patient = authState.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;

    if (_isLoading || (authState.isLoading && patient == null)) {
      return Scaffold(
        body: SafeArea(
          child: _PrivacyLoadingSkeleton(
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
          ),
        ),
      );
    }

    if (patient == null) {
      return Scaffold(
        body: SafeArea(
          child: _PrivacyExpiredSessionView(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onSignInAgain: () => context.go('/sign-in'),
          ),
        ),
      );
    }

    return PopScope(
      canPop: _allowPopOnce || !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackOrPop();
      },
      child: Scaffold(
        body: SafeArea(
          child: isTablet
              ? _buildTabletBody(
                  context: context,
                  patient: patient,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                )
              : _buildMobileBody(
                  context: context,
                  patient: patient,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                ),
        ),
      ),
    );
  }

  Widget _buildMobileBody({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      children: [
        _PrivacyTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onBack: _handleBackOrPop,
          onHelp: () => context.push('/help-centre'),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: [
              Text(
                'Your privacy. Your choice.',
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage your personal information and choose how your data is used within Healora.',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              if (_saveErrorBanner != null) ...[
                _PrivacyErrorBanner(
                  message: _saveErrorBanner!,
                  isDark: isDark,
                  onRetry: _savePreferences,
                ),
                const SizedBox(height: 12),
              ],
              _PrivacyHeroCard(
                isDark: isDark,
                onLearnMore: () => context.push('/privacy'),
              ),
              const SizedBox(height: 14),
              _QuickCategoryGrid(
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onPersonalTap: () =>
                    pushPrivacyTarget(context, '/profile/personal-details'),
                onHealthTap: () =>
                    pushPrivacyTarget(context, '/profile/health-profile'),
                onPermissionsTap: () => _scrollToSection(_permissionsKey),
                onDataTap: () => _scrollToSection(_yourDataKey),
              ),
              const SizedBox(height: 18),
              ..._buildRightColumnSections(
                context: context,
                patient: patient,
                isDark: isDark,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                includeAccountInfoAndHelp: true,
              ),
            ],
          ),
        ),
        if (_isDirty)
          _PrivacySaveBottomBar(
            isSaving: _isSaving,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            onSave: _savePreferences,
          ),
      ],
    );
  }

  Widget _buildTabletBody({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
          child: Row(
            children: [
              _BackSquareButton(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onTap: _handleBackOrPop,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Privacy & Data',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Your privacy. Your choice.',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              if (_isDirty) ...[
                FilledButton(
                  onPressed: _isSaving ? null : _savePreferences,
                  child: Text(
                    _isSaving ? 'Saving...' : 'Save Preferences',
                  ),
                ),
                const SizedBox(width: 10),
              ],
              OutlinedButton.icon(
                onPressed: () => context.push('/help-centre'),
                icon: const Icon(LucideIcons.circleHelp, size: 16),
                label: const Text('Privacy Help'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: borderColor),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_saveErrorBanner != null) ...[
                  _PrivacyErrorBanner(
                    message: _saveErrorBanner!,
                    isDark: isDark,
                    onRetry: _savePreferences,
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 320,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PrivacyHeroCard(
                            isDark: isDark,
                            onLearnMore: () => context.push('/privacy'),
                          ),
                          const SizedBox(height: 14),
                          _QuickCategoryGrid(
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            onPersonalTap: () => pushPrivacyTarget(
                              context,
                              '/profile/personal-details',
                            ),
                            onHealthTap: () => pushPrivacyTarget(
                              context,
                              '/profile/health-profile',
                            ),
                            onPermissionsTap: () =>
                                _scrollToSection(_permissionsKey),
                            onDataTap: () => _scrollToSection(_yourDataKey),
                          ),
                          const SizedBox(height: 14),
                          _NecessaryAccountInfoCard(
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            onLearnMore: () => context.push('/privacy'),
                          ),
                          const SizedBox(height: 14),
                          _HavePrivacyQuestionCard(
                            isDark: isDark,
                            subtleText: subtleText,
                            onHelpCentre: () => context.push('/help-centre'),
                            onContactSupport: () => context.push('/support'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _buildRightColumnSections(
                          context: context,
                          patient: patient,
                          isDark: isDark,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                          includeAccountInfoAndHelp: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildRightColumnSections({
    required BuildContext context,
    required Patient patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
    required bool includeAccountInfoAndHelp,
  }) {
    final permissions = _permissions();

    return [
      Text(
        'Privacy Preferences',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _ConsentSwitchRow(
            icon: LucideIcons.barChart2,
            title: 'Optional Usage Analytics',
            subtitle:
                'Allow Healora to collect limited, non-sensitive usage information to improve the application.',
            value: _draftPrefs.optionalAnalytics,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draftPrefs =
                  _draftPrefs.copyWith(optionalAnalytics: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _ConsentSwitchRow(
            icon: LucideIcons.sparkles,
            title: 'Personalized Experience',
            subtitle:
                'Allow Healora to personalize selected application content based on your preferences.',
            value: _draftPrefs.personalizedExperience,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draftPrefs =
                  _draftPrefs.copyWith(personalizedExperience: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _ConsentSwitchRow(
            icon: LucideIcons.bug,
            title: 'Optional Diagnostic Reports',
            subtitle:
                'Share limited technical information to help identify application errors.',
            value: _draftPrefs.diagnosticReports,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draftPrefs =
                  _draftPrefs.copyWith(diagnosticReports: v),
            ),
          ),
        ],
      ),
      if (includeAccountInfoAndHelp) ...[
        const SizedBox(height: 18),
        _NecessaryAccountInfoCard(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onLearnMore: () => context.push('/privacy'),
        ),
      ],
      const SizedBox(height: 18),
      Text(
        'Manage Your Health Information',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _PrivacyNavRow(
            icon: LucideIcons.heartPulse,
            title: 'Health Profile',
            subtitle: 'Review your health information and medical history.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => pushPrivacyTarget(context, '/profile/health-profile'),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.activity,
            title: 'Health Readings',
            subtitle: 'Manage your recorded health measurements.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => pushPrivacyTarget(context, '/health-overview'),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.fileText,
            title: 'Medical Records',
            subtitle: 'Review and manage uploaded documents.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => context.go('/records'),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.pill,
            title: 'Medications',
            subtitle: 'Manage your medication information.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => pushPrivacyTarget(context, '/medications'),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.phoneCall,
            title: 'Emergency Contacts',
            subtitle: 'Review your saved emergency contacts.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () =>
                pushPrivacyTarget(context, '/profile/emergency-contacts'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Health Information Sharing',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFE6F7F4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'No active sharing permissions',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Review information you have explicitly chosen to share through supported Healora features. Automatic sharing of your health information is not enabled in this version of Healora.',
              style: TextStyle(
                fontSize: 12,
                color: subtleText,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Text(
        'App Permissions',
        key: _permissionsKey,
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          for (var i = 0; i < permissions.length; i++) ...[
            Builder(
              builder: (context) {
                final perm = permissions[i];
                final icon = switch (perm.id) {
                  'camera' => LucideIcons.camera,
                  'photos' => LucideIcons.image,
                  'notifications' => LucideIcons.bell,
                  'location' => LucideIcons.mapPin,
                  _ => LucideIcons.mic,
                };
                return _PermissionRow(
                  icon: icon,
                  info: perm,
                  isDark: isDark,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onTap: () => showAppPermissionDetailSheet(
                    context,
                    info: perm,
                    icon: icon,
                    onOpenNotificationSettings: () async {
                      pushPrivacyTarget(
                        context,
                        '/profile/settings/notifications',
                      );
                    },
                  ),
                );
              },
            ),
            if (i != permissions.length - 1)
              Divider(height: 1, color: borderColor),
          ],
        ],
      ),
      const SizedBox(height: 18),
      if (_cacheClearedBanner) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isDark ? const Color(0xFF194B46) : const Color(0xFFB8EAE2),
            ),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.check, size: 16, color: primaryColor),
              const SizedBox(width: 8),
              Text(
                'Temporary files cleared.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: primaryColor,
                ),
              ),
            ],
          ),
        ),
      ],
      Text(
        'Your Data',
        key: _yourDataKey,
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _PrivacyNavRow(
            icon: LucideIcons.download,
            title: 'Download My Data',
            subtitle: 'Request a copy of your Healora account information.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DownloadMyDataScreen(
                  userEmail: patient.email,
                  isGoogleSignIn: _isGoogleSignIn,
                ),
              ),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.history,
            title: 'Data Export History',
            subtitle: 'Review your previous data export requests.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DataExportHistoryScreen(),
              ),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.trash2,
            title: 'Clear Local Cache',
            subtitle:
                'Remove temporary files stored on this device (${_cacheMb.toStringAsFixed(1)} MB).',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: _clearCache,
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.fileSpreadsheet,
            title: 'Privacy Preference History',
            subtitle: 'Review recorded changes to your optional preferences.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyPreferenceHistoryScreen(),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        'Privacy & Legal',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _PrivacyNavRow(
            icon: LucideIcons.shieldCheck,
            title: 'Privacy Policy',
            subtitle: 'Version 2.1 · Effective Dec 1, 2026',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => context.push('/privacy'),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.scale,
            title: 'Terms & Conditions',
            subtitle: 'Version 2.0 · Effective Nov 15, 2026',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => context.push('/terms'),
          ),
          Divider(height: 1, color: borderColor),
          _PrivacyNavRow(
            icon: LucideIcons.headphones,
            title: 'Contact Privacy Support',
            subtitle: 'Get help with privacy or data requests.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => context.push('/support'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        'Account Management',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: _PrivacyNavRow(
          icon: LucideIcons.trash2,
          title: 'Delete Account',
          subtitle:
              'Permanently delete your Healora account and associated information, subject to the applicable deletion policy.',
          destructive: true,
          isDark: isDark,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onTap: () => _handleDeleteAccount(patient),
        ),
      ),
      if (includeAccountInfoAndHelp) ...[
        const SizedBox(height: 18),
        _HavePrivacyQuestionCard(
          isDark: isDark,
          subtleText: subtleText,
          onHelpCentre: () => context.push('/help-centre'),
          onContactSupport: () => context.push('/support'),
        ),
      ],
    ];
  }
}

class _PrivacyTopBar extends StatelessWidget {
  const _PrivacyTopBar({
    required this.surfaceColor,
    required this.borderColor,
    required this.onBack,
    required this.onHelp,
  });

  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onBack;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _BackSquareButton(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Text(
                'Privacy & Data',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            Material(
              color: surfaceColor,
              shape: CircleBorder(side: BorderSide(color: borderColor)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onHelp,
                child: const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(LucideIcons.circleHelp, size: 18),
                ),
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
    required this.onTap,
  });

  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.arrow_back_rounded, size: 20),
        ),
      ),
    );
  }
}

class _PrivacyHeroCard extends StatelessWidget {
  const _PrivacyHeroCard({
    required this.isDark,
    required this.onLearnMore,
  });

  final bool isDark;
  final VoidCallback onLearnMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0A6B60), Color(0xFF064841)]
              : const [Color(0xFF087F72), Color(0xFF066359)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'YOUR PRIVACY MATTERS',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Icon(LucideIcons.shieldCheck, size: 17, color: Colors.white70),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Your health data belongs to you.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Understand, manage and control your information.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.black.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onLearnMore,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(
                  'Learn About Privacy ->',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCategoryGrid extends StatelessWidget {
  const _QuickCategoryGrid({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onPersonalTap,
    required this.onHealthTap,
    required this.onPermissionsTap,
    required this.onDataTap,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onPersonalTap;
  final VoidCallback onHealthTap;
  final VoidCallback onPermissionsTap;
  final VoidCallback onDataTap;

  @override
  Widget build(BuildContext context) {
    Widget tile(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) {
      return Expanded(
        child: Material(
          color: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 17, color: primaryColor),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Stack(
                    children: [
                      ExcludeSemantics(
                        child: Opacity(
                          opacity: 0,
                          child: Text(
                            '\n',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: subtleText,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: subtleText,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(
                LucideIcons.user,
                'Personal Information',
                'Manage your account details.',
                onPersonalTap,
              ),
              const SizedBox(width: 10),
              tile(
                LucideIcons.heartPulse,
                'Health Information',
                'Review your health profile.',
                onHealthTap,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(
                LucideIcons.lock,
                'App Permissions',
                'Control device access.',
                onPermissionsTap,
              ),
              const SizedBox(width: 10),
              tile(
                LucideIcons.database,
                'Your Data',
                'Manage stored information.',
                onDataTap,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NecessaryAccountInfoCard extends StatelessWidget {
  const _NecessaryAccountInfoCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onLearnMore,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onLearnMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Information needed to provide your account.',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Some information is necessary to operate Healora, maintain account security and provide the features you choose to use.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 8),
          Text(
            '• Authentication and account management.\n'
            '• Appointment information.\n'
            '• Patient-created health records.\n'
            '• Essential security events.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.45),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onLearnMore,
            child: Text(
              'Learn More',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primaryColor,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HavePrivacyQuestionCard extends StatelessWidget {
  const _HavePrivacyQuestionCard({
    required this.isDark,
    required this.subtleText,
    required this.onHelpCentre,
    required this.onContactSupport,
  });

  final bool isDark;
  final Color subtleText;
  final VoidCallback onHelpCentre;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF194B46) : const Color(0xFFB8EAE2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Have a privacy question?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Get help understanding your privacy preferences or managing your account information.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onHelpCentre,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Visit Help Centre',
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onContactSupport,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Contact Support',
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.children,
  });

  final Color surfaceColor;
  final Color borderColor;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ConsentSwitchRow extends StatelessWidget {
  const _ConsentSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: value
                  ? (isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4))
                  : (isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF1F5F9)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: value ? primaryColor : subtleText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AppSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _PrivacyNavRow extends StatelessWidget {
  const _PrivacyNavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    this.destructive = false,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconBg = destructive
        ? (isDark ? const Color(0xFF2B1518) : const Color(0xFFFEE2E2))
        : (isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4));
    final iconFg = destructive ? AppColors.error : primaryColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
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
                child: Icon(icon, size: 18, color: iconFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: destructive ? AppColors.error : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: destructive ? AppColors.error : subtleText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.info,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
  });

  final IconData icon;
  final AppPermissionInfo info;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeFg) = switch (info.status) {
      PermissionAccessStatus.allowed => (
          isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
          primaryColor,
        ),
      PermissionAccessStatus.limited => (
          isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF3C7),
          AppColors.warningText,
        ),
      PermissionAccessStatus.denied || PermissionAccessStatus.restricted => (
          isDark ? const Color(0xFF2B1518) : const Color(0xFFFEE2E2),
          AppColors.error,
        ),
      PermissionAccessStatus.notAvailable => (
          isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
          subtleText,
        ),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: primaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      info.shortSummary,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  info.status.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivacySaveBottomBar extends StatelessWidget {
  const _PrivacySaveBottomBar({
    required this.isSaving,
    required this.surfaceColor,
    required this.borderColor,
    required this.onSave,
  });

  final bool isSaving;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: FilledButton(
        onPressed: isSaving ? null : onSave,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        child: Text(isSaving ? 'Saving Preferences...' : 'Save Preferences'),
      ),
    );
  }
}

class _PrivacyErrorBanner extends StatelessWidget {
  const _PrivacyErrorBanner({
    required this.message,
    required this.isDark,
    required this.onRetry,
  });

  final String message;
  final bool isDark;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(0, 34),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _PrivacyExpiredSessionView extends StatelessWidget {
  const _PrivacyExpiredSessionView({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onSignInAgain,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onSignInAgain;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.lock, size: 32, color: AppColors.error),
              const SizedBox(height: 14),
              const Text(
                'Your session has expired.\nPlease sign in again.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Temporary export access and private caches have been cleared.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: subtleText),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: onSignInAgain,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                child: const Text('Sign In Again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivacyLoadingSkeleton extends StatelessWidget {
  const _PrivacyLoadingSkeleton({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final shimmer =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Container(
          height: 150,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 160,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
        ),
      ],
    );
  }
}
