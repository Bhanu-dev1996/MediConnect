import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/account_security_sheets.dart';
import 'package:mediconnect/features/profile/presentation/change_email_screen.dart';
import 'package:mediconnect/features/profile/presentation/change_password_screen.dart';
import 'package:mediconnect/features/profile/presentation/delete_account_screen.dart';
import 'package:mediconnect/features/profile/presentation/logout_confirmation_sheet.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dedicated Account & Security screen managing credentials, sign-in methods,
/// biometric app lock, active sessions, privacy controls, and security help.
class AccountSecurityScreen extends ConsumerStatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  ConsumerState<AccountSecurityScreen> createState() =>
      _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends ConsumerState<AccountSecurityScreen> {
  static const String _authProviderKey = 'healora_auth_provider';
  static const String _biometricLockKey = 'healora_biometric_lock';
  static const String _autoLockTimingKey = 'healora_auto_lock_timing';

  bool _isLoadingPrefs = true;
  bool _isGoogleSignIn = false;
  bool _biometricLock = false;
  AutoLockTiming _autoLockTiming = AutoLockTiming.immediately;
  bool _showTotpNotice = false;
  bool _authCancelledBanner = false;
  String? _sessionErrorBanner;
  List<Map<String, dynamic>> _recentActivity = const [];

  @override
  void initState() {
    super.initState();
    _loadSecurityPrefs();
  }

  Future<void> _loadSecurityPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var appLock = prefs.getBool(_biometricLockKey) ?? false;
      var timingName = prefs.getString(_autoLockTimingKey);
      var activity = const <Map<String, dynamic>>[];
      if (!kUseMockData) {
        try {
          final status =
              await ref.read(phase3ApiServiceProvider).fetchAccountStatus();
          if (status['app_lock_enabled'] is bool) {
            appLock = status['app_lock_enabled'] as bool;
            await prefs.setBool(_biometricLockKey, appLock);
          }
          if (status['auto_lock_timing'] is String) {
            timingName = status['auto_lock_timing'] as String;
            await prefs.setString(_autoLockTimingKey, timingName);
          }
          final rawActivity = status['recent_activity'];
          if (rawActivity is List) {
            activity = rawActivity.whereType<Map<String, dynamic>>().toList();
          }
        } catch (_) {}
      }
      final timing = AutoLockTiming.values.firstWhere(
        (t) => t.name == timingName,
        orElse: () => AutoLockTiming.immediately,
      );
      if (!mounted) return;
      setState(() {
        _isGoogleSignIn = prefs.getString(_authProviderKey) == 'google';
        _biometricLock = appLock;
        _autoLockTiming = timing;
        _recentActivity = activity;
        _isLoadingPrefs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingPrefs = false);
    }
  }

  String _initials(Patient patient) {
    final parts = patient.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _platformLabel() {
    if (kIsWeb) return 'Web browser';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android application',
      TargetPlatform.iOS => 'iOS application',
      TargetPlatform.windows => 'Windows application',
      TargetPlatform.macOS => 'macOS application',
      TargetPlatform.linux => 'Linux application',
      TargetPlatform.fuchsia => 'Healora application',
    };
  }

  Future<void> _toggleBiometricLock(bool enable) async {
    setState(() => _authCancelledBanner = false);
    if (enable) {
      final proceed = await showEnableAppLockSheet(context);
      if (!proceed || !mounted) return;
      final authed = await showDeviceAuthConfirmDialog(context);
      if (!authed) {
        if (mounted) setState(() => _authCancelledBanner = true);
        return;
      }
    } else {
      final proceed = await showTurnOffAppLockSheet(context);
      if (!proceed || !mounted) return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricLockKey, enable);
    if (!kUseMockData) {
      try {
        await ref
            .read(phase3ApiServiceProvider)
            .updatePreferences({'app_lock_enabled': enable});
        final status =
            await ref.read(phase3ApiServiceProvider).fetchAccountStatus();
        final rawActivity = status['recent_activity'];
        if (rawActivity is List && mounted) {
          setState(() {
            _recentActivity =
                rawActivity.whereType<Map<String, dynamic>>().toList();
          });
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _biometricLock = enable);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enable
                ? 'Biometric App Lock enabled.'
                : 'Biometric App Lock turned off.',
          ),
        ),
      );
    }
  }

  Future<void> _pickAutoLockTiming() async {
    final chosen = await showAutoLockTimingSheet(
      context,
      current: _autoLockTiming,
    );
    if (chosen == null || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_autoLockTimingKey, chosen.name);
    if (!kUseMockData) {
      try {
        await ref
            .read(phase3ApiServiceProvider)
            .updatePreferences({'auto_lock_timing': chosen.name});
      } catch (_) {}
    }
    if (mounted) setState(() => _autoLockTiming = chosen);
  }

  Future<void> _handleChangeEmail(Patient patient) async {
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

  Future<void> _handleChangePassword(Patient patient) async {
    if (_isGoogleSignIn) return;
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

  Future<void> _handleSignOutOtherSessions() async {
    setState(() => _sessionErrorBanner = null);
    final confirmed = await showSignOutOtherSessionsSheet(context);
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        final newToken =
            await ref.read(phase3ApiServiceProvider).revokeOtherSessions();
        if (newToken.isNotEmpty) {
          await ref.read(tokenStorageProvider).saveAccessToken(newToken);
        }
        try {
          final status =
              await ref.read(phase3ApiServiceProvider).fetchAccountStatus();
          final rawActivity = status['recent_activity'];
          if (rawActivity is List && mounted) {
            setState(() {
              _recentActivity =
                  rawActivity.whereType<Map<String, dynamic>>().toList();
            });
          }
        } catch (_) {}
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _sessionErrorBanner =
              "We couldn't sign out your other sessions right now. Please try again.";
        });
        return;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Other signed-in sessions have been revoked.'),
      ),
    );
  }

  Future<void> _handleSignOutEverywhere() async {
    final confirmed = await showSignOutEverywhereSheet(context);
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).revokeAllSessions();
      } catch (_) {}
    }
    await ref.read(authControllerProvider.notifier).signOut();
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

    if ((authState.isLoading && patient == null) || _isLoadingPrefs) {
      return Scaffold(
        body: SafeArea(
          child: _SecurityLoadingSkeleton(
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
          child: _SessionExpiredView(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onSignInAgain: () => context.go('/sign-in'),
          ),
        ),
      );
    }

    return Scaffold(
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
        _SecurityTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          textTheme: textTheme,
          onHelp: () => context.push('/help-centre'),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.shield,
                      size: 19,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your account. Your protection.',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Manage how you sign in and keep your Healora account protected.',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_authCancelledBanner) ...[
                _AuthCancelledBanner(isDark: isDark, subtleText: subtleText),
                const SizedBox(height: 12),
              ],
              if (_sessionErrorBanner != null) ...[
                _SessionErrorBanner(
                  message: _sessionErrorBanner!,
                  isDark: isDark,
                  onRetry: _handleSignOutOtherSessions,
                ),
                const SizedBox(height: 12),
              ],
              _SecurityHeroCard(
                emailVerified: patient.isEmailVerified,
                isGoogleSignIn: _isGoogleSignIn,
                biometricLock: _biometricLock,
                isDark: isDark,
              ),
              const SizedBox(height: 18),
              _AccountInfoSection(
                patient: patient,
                initials: _initials(patient),
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                onVerifyEmail: () => context.push(
                  '/verify-email?email=${Uri.encodeComponent(patient.email)}',
                ),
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
              ),
              const SizedBox(height: 18),
              _KeepProtectedCard(
                isDark: isDark,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onLearnMore: () => showRecentSecurityActivitySheet(
                  context,
                  patient: patient,
                  isGoogleSignIn: _isGoogleSignIn,
                  biometricLockEnabled: _biometricLock,
                  recentActivity: _recentActivity,
                ),
              ),
              const SizedBox(height: 18),
              _NeedSecurityHelpCard(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                onHelpCentre: () => context.push('/help-centre'),
                onContactSupport: () => context.push('/support'),
              ),
            ],
          ),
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
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account & Security',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Your account. Your protection.',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/help-centre'),
                icon: const Icon(LucideIcons.circleHelp, size: 16),
                label: const Text('Security Help'),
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
                if (_authCancelledBanner) ...[
                  _AuthCancelledBanner(isDark: isDark, subtleText: subtleText),
                  const SizedBox(height: 14),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 320,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SecurityHeroCard(
                            emailVerified: patient.isEmailVerified,
                            isGoogleSignIn: _isGoogleSignIn,
                            biometricLock: _biometricLock,
                            isDark: isDark,
                          ),
                          const SizedBox(height: 16),
                          _AccountInfoSection(
                            patient: patient,
                            initials: _initials(patient),
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            textTheme: textTheme,
                            onVerifyEmail: () => context.push(
                              '/verify-email?email=${Uri.encodeComponent(patient.email)}',
                            ),
                          ),
                          const SizedBox(height: 16),
                          _KeepProtectedCard(
                            isDark: isDark,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            onLearnMore: () => showRecentSecurityActivitySheet(
                              context,
                              patient: patient,
                              isGoogleSignIn: _isGoogleSignIn,
                              biometricLockEnabled: _biometricLock,
                              recentActivity: _recentActivity,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _NeedSecurityHelpCard(
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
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
  }) {
    return [
      Text(
        'Login Credentials',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SecurityTile(
            icon: LucideIcons.mail,
            title: 'Email Address',
            subtitle: patient.email,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => _handleChangeEmail(patient),
          ),
          Divider(height: 1, color: borderColor),
          _SecurityTile(
            icon: LucideIcons.lock,
            title: _isGoogleSignIn ? 'Password' : 'Change Password',
            subtitle: _isGoogleSignIn
                ? 'You currently sign in using Google.'
                : 'Update your account password.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            showChevron: !_isGoogleSignIn,
            onTap: _isGoogleSignIn ? null : () => _handleChangePassword(patient),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        'Sign-In Methods',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SecurityTile(
            icon: LucideIcons.keyRound,
            title: 'Email & Password',
            subtitle: 'Sign in using your email and password.',
            badge: !_isGoogleSignIn ? 'Connected' : 'Not Connected',
            badgeActive: !_isGoogleSignIn,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            showChevron: false,
          ),
          Divider(height: 1, color: borderColor),
          _SecurityTile(
            icon: LucideIcons.shieldCheck,
            title: 'Google',
            subtitle: 'Sign in using your Google account.',
            badge: _isGoogleSignIn ? 'Connected' : 'Not Connected',
            badgeActive: _isGoogleSignIn,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            showChevron: false,
          ),
        ],
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'At least one active sign-in method is required so you never lose access to your account.',
          style: TextStyle(fontSize: 11.5, color: primaryColor, height: 1.35),
        ),
      ),
      const SizedBox(height: 18),
      Text(
        'Account Protection',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SecurityTile(
            icon: LucideIcons.shieldAlert,
            title: 'Two-Step Verification',
            subtitle: 'Add another layer of protection.',
            badge: 'Coming Soon',
            badgeActive: false,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            showChevron: false,
            onTap: () => setState(() => _showTotpNotice = !_showTotpNotice),
          ),
          if (_showTotpNotice)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E2C29)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Authenticator-based Two-Step Verification (TOTP) will be available in a future update.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: primaryColor,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          Divider(height: 1, color: borderColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _biometricLock
                        ? (isDark
                            ? const Color(0xFF0E3330)
                            : const Color(0xFFE6F7F4))
                        : (isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    LucideIcons.fingerprint,
                    size: 18,
                    color: _biometricLock ? primaryColor : subtleText,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Biometric App Lock',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Protect access to Healora on this device.',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                    ],
                  ),
                ),
                AppSwitch(
                  switchKey: const Key('securityBiometricSwitch'),
                  value: _biometricLock,
                  onChanged: _toggleBiometricLock,
                ),
              ],
            ),
          ),
          if (_biometricLock) ...[
            Divider(height: 1, color: borderColor),
            _SecurityTile(
              icon: LucideIcons.clock,
              title: 'Automatically Lock',
              subtitle: _autoLockTiming.label,
              isDark: isDark,
              primaryColor: primaryColor,
              subtleText: subtleText,
              onTap: _pickAutoLockTiming,
            ),
            Divider(height: 1, color: borderColor),
            _SecurityTile(
              icon: LucideIcons.lock,
              title: 'Preview Lock Screen',
              subtitle: 'Test device authentication prompt now.',
              isDark: isDark,
              primaryColor: primaryColor,
              subtleText: subtleText,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HealoraAppLockPreviewScreen(
                    onSignOut: () => showLogoutConfirmationSheet(
                      context,
                      isFromAppLock: true,
                      onPerformSignOut: () =>
                          ref.read(authControllerProvider.notifier).signOut(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      if (_biometricLock) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'App Lock protects local application access on this device and does not replace account authentication.',
            style: TextStyle(fontSize: 11.5, color: primaryColor, height: 1.35),
          ),
        ),
      ],
      const SizedBox(height: 18),
      Text(
        'Account Sessions',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SecurityTile(
            icon: LucideIcons.smartphone,
            title: 'This Device',
            subtitle: _platformLabel(),
            badge: 'Current session',
            badgeActive: true,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            showChevron: false,
          ),
          Divider(height: 1, color: borderColor),
          _SecurityTile(
            icon: LucideIcons.monitor,
            title: 'Manage Sessions',
            subtitle: 'Review devices signed in to your account.',
            badge: 'Coming Soon',
            badgeActive: false,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            showChevron: false,
          ),
          Divider(height: 1, color: borderColor),
          _SecurityTile(
            icon: LucideIcons.logOut,
            title: 'Sign Out Other Sessions',
            subtitle: 'End supported authentication sessions on your other devices.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: _handleSignOutOtherSessions,
          ),
          Divider(height: 1, color: borderColor),
          _SecurityTile(
            icon: LucideIcons.power,
            title: 'Sign Out Everywhere',
            subtitle:
                'End all authentication sessions associated with your account, including this device.',
            destructive: true,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: _handleSignOutEverywhere,
          ),
        ],
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.error.withValues(alpha: 0.38),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.logOut,
                  size: 16,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Log out of this device',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              'Ends your active session on this phone. Your health records remain safely stored.',
              style: TextStyle(fontSize: 12, color: subtleText),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                final patient = ref.read(authControllerProvider).value;
                showLogoutConfirmationSheet(
                  context,
                  patient: patient,
                  onPerformSignOut: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                minimumSize: const Size(0, 40),
                side: BorderSide(
                  color: AppColors.error.withValues(alpha: 0.45),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Log Out',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Text(
        'Privacy & Data',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SecurityTile(
            icon: LucideIcons.shieldCheck,
            title: 'Privacy & Data Management',
            subtitle: 'Manage your personal information.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () {
              final router = GoRouter.maybeOf(context);
              if (router != null) {
                router.push('/profile/settings/privacy-data');
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PrivacyDataScreen(),
                  ),
                );
              }
            },
          ),
          Divider(height: 1, color: borderColor),
          _SecurityTile(
            icon: LucideIcons.fileText,
            title: 'Privacy Policy',
            subtitle: 'Learn how Healora handles your information.',
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => context.push('/privacy'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        'Account Management',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SecurityTile(
            icon: LucideIcons.trash2,
            title: 'Delete Account',
            subtitle:
                'Permanently request removal of your Healora account and associated data.',
            destructive: true,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onTap: () => _handleDeleteAccount(patient),
          ),
        ],
      ),
    ];
  }
}

class _SecurityTopBar extends StatelessWidget {
  const _SecurityTopBar({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.textTheme,
    required this.onHelp,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final TextTheme textTheme;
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
            ),
            Expanded(
              child: Text(
                'Account & Security',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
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
        key: const Key('securityBackButton'),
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

class _SecurityHeroCard extends StatelessWidget {
  const _SecurityHeroCard({
    required this.emailVerified,
    required this.isGoogleSignIn,
    required this.biometricLock,
    required this.isDark,
  });

  final bool emailVerified;
  final bool isGoogleSignIn;
  final bool biometricLock;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final signInLabel = isGoogleSignIn ? 'Google' : 'Email & Password';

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
              Icon(LucideIcons.shieldCheck, size: 15, color: Colors.white70),
              SizedBox(width: 6),
              Text(
                'ACCOUNT SECURITY',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Your security matters.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Review your sign-in methods and account protection settings.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroMiniStat(
                  label: 'Email Status',
                  value: emailVerified ? 'Verified' : 'Pending',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HeroMiniStat(
                  label: 'Sign-In Methods',
                  value: signInLabel,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _HeroMiniStat(
                  label: 'Biometric App Lock',
                  value: biometricLock ? 'Enabled' : 'Off',
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _HeroMiniStat(
                  label: 'Two-Step Verification',
                  value: 'Coming Soon',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountInfoSection extends StatelessWidget {
  const _AccountInfoSection({
    required this.patient,
    required this.initials,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onVerifyEmail,
  });

  final Patient patient;
  final String initials;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final VoidCallback onVerifyEmail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Account Information',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  PatientAvatar(
                    radius: 22,
                    avatarUrl: patient.avatarUrl,
                    fallbackInitials: initials,
                    backgroundColor: isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFE6F7F4),
                    foregroundColor: primaryColor,
                    initialsStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patient.fullName,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          patient.email,
                          style: TextStyle(fontSize: 12, color: subtleText),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Patient account',
                              style: TextStyle(fontSize: 11.5, color: subtleText),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: patient.isEmailVerified
                                    ? (isDark
                                        ? const Color(0xFF0E3E3A)
                                        : const Color(0xFFE6F7F4))
                                    : (isDark
                                        ? const Color(0xFF2B2110)
                                        : const Color(0xFFFEF3C7)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    patient.isEmailVerified
                                        ? LucideIcons.circleCheck
                                        : LucideIcons.triangleAlert,
                                    size: 12,
                                    color: patient.isEmailVerified
                                        ? primaryColor
                                        : AppColors.warningText,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    patient.isEmailVerified
                                        ? 'Verified Email'
                                        : 'Email Not Verified',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: patient.isEmailVerified
                                          ? primaryColor
                                          : AppColors.warningText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!patient.isEmailVerified) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Verify your email to secure recovery actions.',
                          style: TextStyle(fontSize: 12, color: subtleText),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: onVerifyEmail,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: const Text('Verify Email'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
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

class _SecurityTile extends StatelessWidget {
  const _SecurityTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    this.badge,
    this.badgeActive = false,
    this.destructive = false,
    this.showChevron = true,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final String? badge;
  final bool badgeActive;
  final bool destructive;
  final bool showChevron;
  final VoidCallback? onTap;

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
              if (badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeActive
                        ? (isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFE6F7F4))
                        : (isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeActive ? primaryColor : subtleText,
                    ),
                  ),
                ),
              ],
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: destructive ? AppColors.error : subtleText,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _KeepProtectedCard extends StatelessWidget {
  const _KeepProtectedCard({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onLearnMore,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onLearnMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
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
          Row(
            children: [
              Icon(LucideIcons.shieldCheck, size: 17, color: primaryColor),
              const SizedBox(width: 8),
              const Text(
                'Keep your account protected.',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '• Use a strong and unique password when applicable.\n'
            '• Never share verification codes.\n'
            '• Review your sign-in methods.\n'
            '• Sign out when using shared devices.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.45),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onLearnMore,
            icon: const Icon(LucideIcons.history, size: 14),
            label: const Text('Recent Security Activity'),
            style: TextButton.styleFrom(
              foregroundColor: primaryColor,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeedSecurityHelpCard extends StatelessWidget {
  const _NeedSecurityHelpCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onHelpCentre,
    required this.onContactSupport,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onHelpCentre;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Need help securing your account?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Find answers to account access, password and security questions.',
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

class _AuthCancelledBanner extends StatelessWidget {
  const _AuthCancelledBanner({
    required this.isDark,
    required this.subtleText,
  });

  final bool isDark;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF7E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF5A4319) : const Color(0xFFF5D89A),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.triangleAlert,
            size: 16,
            color: AppColors.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Authentication cancelled',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warningText,
                  ),
                ),
                Text(
                  'Your App Lock setting was not changed.',
                  style: TextStyle(fontSize: 11.5, color: subtleText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionErrorBanner extends StatelessWidget {
  const _SessionErrorBanner({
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
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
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

class _SessionExpiredView extends StatelessWidget {
  const _SessionExpiredView({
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
                'For your privacy, cached account information has been cleared.',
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

class _SecurityLoadingSkeleton extends StatelessWidget {
  const _SecurityLoadingSkeleton({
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
          height: 160,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 82,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 128,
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
