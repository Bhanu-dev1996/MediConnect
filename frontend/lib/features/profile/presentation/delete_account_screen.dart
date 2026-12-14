import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_models.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _DeleteStage { review, verifyIdentity, submitting, completed, failed }

/// Guided permanent account deletion flow: review disclosures & optional data
/// export -> identity verification -> final confirmation -> deletion status.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  static const String _authProviderKey = 'healora_auth_provider';

  static const List<String> _feedbackReasons = [
    'I no longer need Healora.',
    'I have privacy concerns.',
    'I am using another application.',
    'I experienced technical issues.',
    'I am not satisfied with the experience.',
    'Other.',
    'Prefer not to say.',
  ];

  final TextEditingController _feedbackController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoadingPrefs = true;
  bool _isGoogleSignIn = false;
  int _upcomingAppointmentsCount = 0;
  bool _hasRecentExport = false;

  String? _selectedReason;
  bool _acknowledged = false;
  bool _obscurePassword = true;
  bool _isOffline = false;
  String? _verifyErrorText;
  String? _lastVerifiedPassword;
  late final String _requestRef;

  _DeleteStage _stage = _DeleteStage.review;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().millisecondsSinceEpoch;
    _requestRef = 'DEL-${now.toString().substring(now.toString().length - 6)}';
    _loadContextData();
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadContextData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final exports = await loadDataExports();
      var upcoming = 0;
      var hasRecentExport = exports.isNotEmpty;
      var isGoogle = prefs.getString(_authProviderKey) == 'google';

      if (!kUseMockData) {
        try {
          final summary = await ref
              .read(phase3ApiServiceProvider)
              .fetchAccountDeletionSummary();
          upcoming =
              (summary['upcoming_appointments_count'] as int?) ?? upcoming;
          hasRecentExport =
              (summary['has_recent_export'] as bool?) ?? hasRecentExport;
          isGoogle = (summary['is_google_account'] as bool?) ?? isGoogle;
        } catch (_) {
          try {
            final patient = ref.read(authControllerProvider).value;
            if (patient != null) {
              final appts = await ref
                  .read(appointmentRepositoryProvider)
                  .fetchAppointments(patient.id);
              upcoming = appts.where((a) => a.isUpcoming).length;
            }
          } catch (_) {}
        }
      } else {
        try {
          final patient = ref.read(authControllerProvider).value;
          if (patient != null) {
            final appts = await ref
                .read(appointmentRepositoryProvider)
                .fetchAppointments(patient.id);
            upcoming = appts.where((a) => a.isUpcoming).length;
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _isGoogleSignIn = isGoogle;
        _hasRecentExport = hasRecentExport;
        _upcomingAppointmentsCount = upcoming;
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

  Future<void> _showFinalConfirmAndSubmit(Patient patient) async {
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
              Center(
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF2B1518)
                        : const Color(0xFFFEE2E2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.trash2,
                    size: 22,
                    color: AppColors.error,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Permanently delete your account?',
                textAlign: TextAlign.center,
                style: Theme.of(sheetCtx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'This will start permanent deletion of your Healora account and associated information according to the deletion policy.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text(
                      'Account',
                      style: TextStyle(fontSize: 12, color: subtleText),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        patient.email,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Once irreversible deletion begins, this action cannot be undone.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(sheetCtx).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Delete My Account'),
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

    if (confirmed != true || !mounted) return;
    await _submitDeletion(patient);
  }

  Future<void> _submitDeletion(Patient patient) async {
    setState(() {
      _stage = _DeleteStage.submitting;
      _verifyErrorText = null;
      _isOffline = false;
    });

    try {
      await ref.read(authControllerProvider.notifier).deleteAccount(
            currentPassword: _isGoogleSignIn ? null : _lastVerifiedPassword,
            reason: _selectedReason,
            feedback: _selectedReason == 'Other.'
                ? _feedbackController.text.trim()
                : null,
          );
      if (!mounted) return;
      setState(() => _stage = _DeleteStage.completed);
    } on AppException catch (e) {
      if (!mounted) return;
      final lower = e.message.toLowerCase();
      if (lower.contains('password') || lower.contains('incorrect')) {
        setState(() {
          _stage = _DeleteStage.verifyIdentity;
          _verifyErrorText = e.message;
        });
      } else if (e.type == AppErrorType.network) {
        setState(() {
          _isOffline = true;
          _stage = _DeleteStage.failed;
        });
      } else {
        setState(() => _stage = _DeleteStage.failed);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _stage = _DeleteStage.failed);
    }
  }

  Future<void> _handleVerifyStepSubmit(Patient patient) async {
    setState(() => _verifyErrorText = null);
    if (!_isGoogleSignIn) {
      final pw = _passwordController.text;
      if (pw.trim().isEmpty) {
        setState(() {
          _verifyErrorText =
              'The password you entered is incorrect. Please try again.';
        });
        return;
      }
      if (!kUseMockData) {
        try {
          await ref
              .read(phase3ApiServiceProvider)
              .authorizeAccountDeletion(currentPassword: pw);
        } on AppException catch (e) {
          if (!mounted) return;
          setState(() => _verifyErrorText = e.message);
          return;
        }
      }
      _lastVerifiedPassword = pw;
    } else {
      _lastVerifiedPassword = null;
    }
    await _showFinalConfirmAndSubmit(patient);
  }

  void _finishAndGoWelcome() {
    ref.read(authControllerProvider.notifier).finalizeDeletedAccountSignOut();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/welcome');
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;

    if (_isLoadingPrefs) {
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    if (patient == null && _stage != _DeleteStage.completed) {
      return Scaffold(
        body: SafeArea(
          child: _ExpiredSessionView(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onSignInAgain: () => context.go('/sign-in'),
          ),
        ),
      );
    }

    if (_stage == _DeleteStage.submitting) {
      return Scaffold(
        body: SafeArea(
          child: _SubmittingDeletionView(
            email: patient?.email ?? '',
            requestRef: _requestRef,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
          ),
        ),
      );
    }

    if (_stage == _DeleteStage.completed) {
      return Scaffold(
        body: SafeArea(
          child: _AccountDeletedSuccessView(
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onBackToWelcome: _finishAndGoWelcome,
          ),
        ),
      );
    }

    if (_stage == _DeleteStage.failed) {
      return Scaffold(
        body: SafeArea(
          child: _DeletionFailedView(
            isDark: isDark,
            subtleText: subtleText,
            onTryAgain: () => patient != null
                ? _submitDeletion(patient)
                : setState(() => _stage = _DeleteStage.review),
            onReturnToPrivacy: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }

    if (_stage == _DeleteStage.verifyIdentity && patient != null) {
      return Scaffold(
        body: SafeArea(
          child: _VerifyDeleteIdentityView(
            patient: patient,
            isGoogleSignIn: _isGoogleSignIn,
            passwordController: _passwordController,
            obscurePassword: _obscurePassword,
            errorText: _verifyErrorText,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onToggleObscure: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            onBackOrCancel: () =>
                setState(() => _stage = _DeleteStage.review),
            onForgotPassword: () => context.push('/forgot-password'),
            onVerify: () => _handleVerifyStepSubmit(patient),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: isTablet
            ? _buildTabletReview(
                context: context,
                patient: patient!,
                isDark: isDark,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
              )
            : _buildMobileReview(
                context: context,
                patient: patient!,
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

  Widget _buildMobileReview({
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
        _DeleteTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onBack: () => Navigator.of(context).maybePop(),
          onHelp: () => context.push('/help-centre'),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              if (_isOffline) ...[
                _OfflineDeleteBanner(isDark: isDark, subtleText: subtleText),
                const SizedBox(height: 12),
              ],
              _DeleteHeroIntro(isDark: isDark, subtleText: subtleText),
              const SizedBox(height: 16),
              _DeletePatientCard(
                patient: patient,
                initials: _initials(patient),
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 14),
              _PermanentWarningCard(isDark: isDark, subtleText: subtleText),
              const SizedBox(height: 18),
              _WhatWillBeDeletedCard(
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
              ),
              const SizedBox(height: 16),
              _RetainedInfoCard(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onReadPolicy: () => context.push('/privacy'),
              ),
              if (_upcomingAppointmentsCount > 0 || _hasRecentExport) ...[
                const SizedBox(height: 16),
                _BeforeDeletingSection(
                  upcomingCount: _upcomingAppointmentsCount,
                  hasRecentExport: _hasRecentExport,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onViewAppointments: () => context.go('/appointments'),
                  onCheckExport: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DataExportHistoryScreen(),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _KeepCopyCard(
                isDark: isDark,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onDownloadData: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DownloadMyDataScreen(
                      userEmail: patient.email,
                      isGoogleSignIn: _isGoogleSignIn,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _FeedbackReasonSection(
                reasons: _feedbackReasons,
                selectedReason: _selectedReason,
                feedbackController: _feedbackController,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                onSelectReason: (r) => setState(() => _selectedReason = r),
              ),
              const SizedBox(height: 14),
              _AcknowledgementCard(
                acknowledged: _acknowledged,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                onToggle: () =>
                    setState(() => _acknowledged = !_acknowledged),
              ),
            ],
          ),
        ),
        _DeleteBottomBar(
          acknowledged: _acknowledged && !_isOffline,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onContinue: () => setState(() {
            _stage = _DeleteStage.verifyIdentity;
            _verifyErrorText = null;
          }),
          onKeepAccount: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  Widget _buildTabletReview({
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
        _DeleteTopBar(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onBack: () => Navigator.of(context).maybePop(),
          onHelp: () => context.push('/help-centre'),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _DeleteHeroIntro(isDark: isDark, subtleText: subtleText),
                      const SizedBox(height: 16),
                      _DeletePatientCard(
                        patient: patient,
                        initials: _initials(patient),
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 14),
                      _PermanentWarningCard(
                        isDark: isDark,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 14),
                      _KeepCopyCard(
                        isDark: isDark,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onDownloadData: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DownloadMyDataScreen(
                              userEmail: patient.email,
                              isGoogleSignIn: _isGoogleSignIn,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _WhatWillBeDeletedCard(
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        textTheme: textTheme,
                      ),
                      const SizedBox(height: 16),
                      _RetainedInfoCard(
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onReadPolicy: () => context.push('/privacy'),
                      ),
                      const SizedBox(height: 16),
                      _FeedbackReasonSection(
                        reasons: _feedbackReasons,
                        selectedReason: _selectedReason,
                        feedbackController: _feedbackController,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        textTheme: textTheme,
                        onSelectReason: (r) =>
                            setState(() => _selectedReason = r),
                      ),
                      const SizedBox(height: 14),
                      _AcknowledgementCard(
                        acknowledged: _acknowledged,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                        onToggle: () =>
                            setState(() => _acknowledged = !_acknowledged),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('deleteAccountContinueButton'),
                        onPressed: _acknowledged && !_isOffline
                            ? () => setState(() {
                                  _stage = _DeleteStage.verifyIdentity;
                                  _verifyErrorText = null;
                                })
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text('Continue to Delete Account'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: const Text('Keep My Account'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DeleteTopBar extends StatelessWidget {
  const _DeleteTopBar({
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
            Material(
              color: surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onBack,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.arrow_back_rounded, size: 20),
                ),
              ),
            ),
            Expanded(
              child: Text(
                'Delete Account',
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

class _DeleteHeroIntro extends StatelessWidget {
  const _DeleteHeroIntro({
    required this.isDark,
    required this.subtleText,
  });

  final bool isDark;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFEE2E2),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            LucideIcons.userMinus,
            size: 25,
            color: AppColors.error,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Delete your Healora account',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'You can permanently delete your account and associated information. Please review what this means before continuing.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
        ),
      ],
    );
  }
}

class _DeletePatientCard extends StatelessWidget {
  const _DeletePatientCard({
    required this.patient,
    required this.initials,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final Patient patient;
  final String initials;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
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
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      patient.fullName,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Patient Account',
                      style: TextStyle(fontSize: 11, color: subtleText),
                    ),
                  ],
                ),
                Text(
                  patient.email,
                  style: TextStyle(fontSize: 12, color: subtleText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermanentWarningCard extends StatelessWidget {
  const _PermanentWarningCard({
    required this.isDark,
    required this.subtleText,
  });

  final bool isDark;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.triangleAlert,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This action is permanent.',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Once permanent deletion begins, your account and deleted information cannot be restored. Submitting a request initiates the deletion process.',
                  style: TextStyle(
                    fontSize: 12,
                    color: subtleText,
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

class _WhatWillBeDeletedCard extends StatelessWidget {
  const _WhatWillBeDeletedCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        icon: LucideIcons.user,
        title: 'Personal Information',
        desc:
            'Profile details, profile picture, saved addresses, and emergency contacts.',
      ),
      (
        icon: LucideIcons.heartPulse,
        title: 'Health Information',
        desc: 'Health profile, allergies and medical history, and health readings.',
      ),
      (
        icon: LucideIcons.fileText,
        title: 'Medical Records',
        desc:
            'Uploaded documents, patient-created medical records, and associated private storage files.',
      ),
      (
        icon: LucideIcons.calendarCheck,
        title: 'Appointments and Consultations',
        desc:
            'Appointment information, consultation history, and associated patient-created information.',
      ),
      (
        icon: LucideIcons.pill,
        title: 'Medications and Reminders',
        desc:
            'Medication schedules, medication history, and scheduled reminders.',
      ),
      (
        icon: LucideIcons.slidersHorizontal,
        title: 'Preferences and Activity',
        desc:
            'Saved doctors, article bookmarks, account preferences, notifications, and supported activity information.',
      ),
      (
        icon: LucideIcons.lifeBuoy,
        title: 'Support Information',
        desc:
            'Feedback, support tickets, and associated attachments, subject to the applicable retention policy.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'What will be deleted?',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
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
                        child: Icon(
                          items[i].icon,
                          size: 16,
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
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[i].desc,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: subtleText,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (i != items.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RetainedInfoCard extends StatelessWidget {
  const _RetainedInfoCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onReadPolicy,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onReadPolicy;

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
          Row(
            children: [
              Icon(LucideIcons.info, size: 16, color: subtleText),
              const SizedBox(width: 8),
              const Text(
                'Information that may be retained',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Some information may need to be retained for legitimate security, transaction, dispute or legal requirements, where applicable. Audit logs and billing records may be kept for up to 90 days in accordance with our policy. Previously exported copies or encrypted backups may persist until their scheduled rotation.',
            style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.4),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onReadPolicy,
            child: Text(
              'Read our Privacy Policy ->',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BeforeDeletingSection extends StatelessWidget {
  const _BeforeDeletingSection({
    required this.upcomingCount,
    required this.hasRecentExport,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onViewAppointments,
    required this.onCheckExport,
  });

  final int upcomingCount;
  final bool hasRecentExport;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onViewAppointments;
  final VoidCallback onCheckExport;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Before deleting your account',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (upcomingCount > 0) ...[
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
                Text(
                  'Upcoming Appointment ($upcomingCount)',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Deleting your account will automatically cancel upcoming appointments and notify the clinic.',
                  style: TextStyle(fontSize: 12, color: subtleText),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: onViewAppointments,
                  child: Text(
                    'View Appointments ->',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hasRecentExport) const SizedBox(height: 10),
        ],
        if (hasRecentExport)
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
                const Text(
                  'Recent Data Export Available',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Proceeding with account deletion will remove server-hosted export archives.',
                  style: TextStyle(fontSize: 12, color: subtleText),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: onCheckExport,
                  child: Text(
                    'Check Export Status ->',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _KeepCopyCard extends StatelessWidget {
  const _KeepCopyCard({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onDownloadData,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onDownloadData;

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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.download, size: 17, color: primaryColor),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Keep a copy of your information.',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'You can request a copy of your account information before deleting your account. This step is optional.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onDownloadData,
            style: OutlinedButton.styleFrom(
              backgroundColor:
                  isDark ? AppColors.darkSurface : Colors.white,
            ),
            icon: const Icon(LucideIcons.download, size: 16),
            label: const Text('Download My Data'),
          ),
        ],
      ),
    );
  }
}

class _FeedbackReasonSection extends StatelessWidget {
  const _FeedbackReasonSection({
    required this.reasons,
    required this.selectedReason,
    required this.feedbackController,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onSelectReason,
  });

  final List<String> reasons;
  final String? selectedReason;
  final TextEditingController feedbackController;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final ValueChanged<String> onSelectReason;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Would you like to tell us why?',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Your feedback is optional and helps us understand your experience.',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              for (var i = 0; i < reasons.length; i++) ...[
                InkWell(
                  onTap: () => onSelectReason(reasons[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            reasons[i],
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: selectedReason == reasons[i]
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        Icon(
                          selectedReason == reasons[i]
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 19,
                          color: selectedReason == reasons[i]
                              ? primaryColor
                              : borderColor,
                        ),
                      ],
                    ),
                  ),
                ),
                if (i != reasons.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
        if (selectedReason == 'Other.') ...[
          const SizedBox(height: 10),
          TextField(
            controller: feedbackController,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Additional feedback',
              hintText: 'Tell us more, if you would like.',
              helperText:
                  'Please do not include passwords or private medical information.',
            ),
          ),
        ],
      ],
    );
  }
}

class _AcknowledgementCard extends StatelessWidget {
  const _AcknowledgementCard({
    required this.acknowledged,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onToggle,
  });

  final bool acknowledged;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: acknowledged ? AppColors.error : borderColor,
          width: acknowledged ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        key: const Key('deleteAccountAcknowledgeCheckbox'),
        borderRadius: BorderRadius.circular(16),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                acknowledged
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 22,
                color: acknowledged ? AppColors.error : subtleText,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'I understand that permanently deleting my account will remove my access to Healora and that deleted information cannot be recovered.',
                  style: TextStyle(fontSize: 12.5, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteBottomBar extends StatelessWidget {
  const _DeleteBottomBar({
    required this.acknowledged,
    required this.surfaceColor,
    required this.borderColor,
    required this.onContinue,
    required this.onKeepAccount,
  });

  final bool acknowledged;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onContinue;
  final VoidCallback onKeepAccount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const Key('deleteAccountContinueButton'),
            onPressed: acknowledged ? onContinue : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Continue to Delete Account'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: onKeepAccount,
            child: const Text('Keep My Account'),
          ),
        ],
      ),
    );
  }
}

class _VerifyDeleteIdentityView extends StatelessWidget {
  const _VerifyDeleteIdentityView({
    required this.patient,
    required this.isGoogleSignIn,
    required this.passwordController,
    required this.obscurePassword,
    required this.errorText,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onToggleObscure,
    required this.onBackOrCancel,
    required this.onForgotPassword,
    required this.onVerify,
  });

  final Patient patient;
  final bool isGoogleSignIn;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final String? errorText;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onToggleObscure;
  final VoidCallback onBackOrCancel;
  final VoidCallback onForgotPassword;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                Material(
                  color: surfaceColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: borderColor),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onBackOrCancel,
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(Icons.arrow_back_rounded, size: 20),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Verify Your Identity',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isGoogleSignIn ? LucideIcons.shieldCheck : LucideIcons.lock,
                    size: 26,
                    color: primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isGoogleSignIn ? 'Verify with Google' : "Confirm it's you.",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isGoogleSignIn
                    ? 'You signed in using Google. Confirm your identity with the same Google account to continue.'
                    : 'For your security, verify your identity before permanently deleting your account.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: subtleText, height: 1.4),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isGoogleSignIn
                          ? 'Authenticated Google account'
                          : 'Authenticated account',
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patient.email,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isGoogleSignIn)
                Text(
                  'Deleting your Healora account does not delete your Google account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: subtleText),
                )
              else ...[
                const Text(
                  'Current password',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('deleteAccountPasswordField'),
                  controller: passwordController,
                  obscureText: obscurePassword,
                  decoration: InputDecoration(
                    hintText: 'Enter your current password',
                    prefixIcon: const Icon(LucideIcons.lock, size: 17),
                    errorText: errorText,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 18,
                      ),
                      onPressed: onToggleObscure,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: onForgotPassword,
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('deleteAccountVerifyButton'),
                onPressed: onVerify,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  isGoogleSignIn ? 'Verify with Google' : 'Verify Identity',
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: onBackOrCancel,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubmittingDeletionView extends StatelessWidget {
  const _SubmittingDeletionView({
    required this.email,
    required this.requestRef,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final String email;
  final String requestRef;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3330)
                    : const Color(0xFFE6F7F4),
                shape: BoxShape.circle,
              ),
              child: Icon(LucideIcons.refreshCw, size: 24, color: primaryColor),
            ),
            const SizedBox(height: 16),
            const Text(
              'Submitting your request',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Please wait while we securely submit your account deletion request.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: const LinearProgressIndicator(minHeight: 5),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        'Account',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                      const Spacer(),
                      Text(
                        email,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Request Reference',
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                      const Spacer(),
                      Text(
                        requestRef,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountDeletedSuccessView extends StatelessWidget {
  const _AccountDeletedSuccessView({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onBackToWelcome,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onBackToWelcome;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 12),
          const Text(
            'Account Deleted',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle_outline_rounded,
              size: 32,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Your account has been deleted.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Your Healora account has been permanently deleted according to our deletion policy. Thank you for using Healora.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subtleText, height: 1.45),
          ),
          const Spacer(),
          FilledButton(
            onPressed: onBackToWelcome,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: const Text('Back to Welcome'),
          ),
        ],
      ),
    );
  }
}

class _DeletionFailedView extends StatelessWidget {
  const _DeletionFailedView({
    required this.isDark,
    required this.subtleText,
    required this.onTryAgain,
    required this.onReturnToPrivacy,
  });

  final bool isDark;
  final Color subtleText;
  final VoidCallback onTryAgain;
  final VoidCallback onReturnToPrivacy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFEE2E2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.circleAlert,
              size: 28,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "We couldn't submit your request.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Your account deletion request could not be submitted. Please try again. Your acknowledgement and feedback have been preserved.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: subtleText, height: 1.4),
          ),
          const Spacer(),
          FilledButton(
            onPressed: onTryAgain,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Try Again'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: onReturnToPrivacy,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            child: const Text('Return to Privacy & Data'),
          ),
        ],
      ),
    );
  }
}

class _OfflineDeleteBanner extends StatelessWidget {
  const _OfflineDeleteBanner({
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.wifiOff,
            size: 16,
            color: AppColors.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'You are offline.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warningText,
                  ),
                ),
                Text(
                  'Connect to the internet to verify your identity and submit an account deletion request.',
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

class _ExpiredSessionView extends StatelessWidget {
  const _ExpiredSessionView({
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
                'Your session has expired',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'For your security, sensitive verification details have been cleared. Please sign in again to continue.',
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
