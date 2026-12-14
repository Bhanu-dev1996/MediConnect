import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _LogoutSheetPhase {
  confirm,
  signingOut,
  remoteFailed,
  retrying,
  localConfirm,
  localFinishing,
}

class _LogoutStrings {
  const _LogoutStrings({
    required this.title,
    required this.subtitle,
    required this.reassurance,
    required this.logOutCta,
    required this.stayLoggedInCta,
    required this.loggingOutTitle,
    required this.loggingOutSubtitle,
    required this.loggedOutToast,
  });

  final String title;
  final String subtitle;
  final String reassurance;
  final String logOutCta;
  final String stayLoggedInCta;
  final String loggingOutTitle;
  final String loggingOutSubtitle;
  final String loggedOutToast;

  static _LogoutStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const _LogoutStrings(
        title: 'Healora నుండి లాగ్ అవుట్ చేయాలా?',
        subtitle:
            'భాగస్వామ్య పరికరాలలో మీ ఆరోగ్య గోప్యతను రక్షించడానికి సైన్ అవుట్ సహాయపడుతుంది.',
        reassurance:
            'మీరు మళ్ళీ సైన్ ఇన్ చేసినప్పుడు మీ సేవ్ చేసిన ఖాతా సమాచారం అందుబాటులో ఉంటుంది.',
        logOutCta: 'లాగ్ అవుట్',
        stayLoggedInCta: 'లాగిన్‌లో కొనసాగండి',
        loggingOutTitle: 'లాగ్ అవుట్ అవుతోంది...',
        loggingOutSubtitle: 'మీ సెషన్ సురక్షితంగా ముగించబడుతోంది.',
        loggedOutToast: 'మీరు లాగ్ అవుట్ చేయబడ్డారు.',
      );
    }
    if (lang == 'Hindi') {
      return const _LogoutStrings(
        title: 'Healora से लॉग आउट करें?',
        subtitle:
            'साझा किए गए डिवाइस पर आपकी स्वास्थ्य गोपनीयता की सुरक्षा के लिए साइन आउट उपयोगी है।',
        reassurance:
            'जब आप फिर से साइन इन करेंगे तो आपकी सहेजी गई खाता जानकारी उपलब्ध रहेगी।',
        logOutCta: 'लॉग आउट',
        stayLoggedInCta: 'लॉग इन रहें',
        loggingOutTitle: 'लॉग आउट हो रहा है...',
        loggingOutSubtitle: 'आपका सत्र सुरक्षित रूप से समाप्त किया जा रहा है।',
        loggedOutToast: 'आप सफलतापूर्वक लॉग आउट हो गए हैं।',
      );
    }
    return const _LogoutStrings(
      title: 'Log out of Healora?',
      subtitle:
          'Signing out protects your health privacy on shared or unattended devices.',
      reassurance:
          'Your saved account information will remain available when you sign back in.',
      logOutCta: 'Log Out',
      stayLoggedInCta: 'Stay Logged In',
      loggingOutTitle: 'Logging out...',
      loggingOutSubtitle: 'Securely ending your session.',
      loggedOutToast: "You've been logged out.",
    );
  }
}

String _maskEmail(String email) {
  final at = email.indexOf('@');
  if (at <= 1) return email;
  final first = email.substring(0, 1);
  final domain = email.substring(at);
  return '$first***$domain';
}

String _initialsOf(String fullName) {
  final parts = fullName.trim().split(RegExp(r'\s+'));
  if (parts.length >= 2) {
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
  return fullName.isNotEmpty ? fullName.substring(0, 1).toUpperCase() : 'P';
}

/// Shows the Healora Logout Confirmation sheet (bottom sheet on mobile,
/// centered modal dialog on tablet `width >= 760`).
///
/// When [onPerformSignOut] is provided, tapping Log Out drives the full
/// signing-out progress, remote error retry, and local-device cleanup fallback
/// state machine before returning `true`.
Future<bool> showLogoutConfirmationSheet(
  BuildContext context, {
  Patient? patient,
  Future<void> Function()? onPerformSignOut,
  Future<void> Function()? onLocalSignOutFallback,
  bool hasUnsavedChanges = false,
  bool isOffline = false,
  bool isFromAppLock = false,
}) async {
  String language = 'English';
  try {
    final prefs = await SharedPreferences.getInstance();
    language = prefs.getString('healora_app_language') ?? 'English';
  } catch (_) {}
  if (!context.mounted) return false;

  final isTablet = MediaQuery.sizeOf(context).width >= 760;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final strings = _LogoutStrings.forLanguage(language);

  final Widget content = _LogoutFlowCard(
    patient: patient,
    strings: strings,
    isTablet: isTablet,
    hasUnsavedChanges: hasUnsavedChanges,
    isOffline: isOffline,
    isFromAppLock: isFromAppLock,
    onPerformSignOut: onPerformSignOut,
    onLocalSignOutFallback: onLocalSignOutFallback,
  );

  bool? confirmed;
  if (isTablet) {
    confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: content,
        ),
      ),
    );
  } else {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(top: false, child: content),
    );
  }

  if (confirmed == true && onPerformSignOut != null) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(strings.loggedOutToast),
        action: SnackBarAction(
          label: 'Dismiss',
          onPressed: () => messenger.hideCurrentSnackBar(),
        ),
      ),
    );
  }
  return confirmed == true;
}

class _LogoutFlowCard extends StatefulWidget {
  const _LogoutFlowCard({
    required this.patient,
    required this.strings,
    required this.isTablet,
    required this.hasUnsavedChanges,
    required this.isOffline,
    required this.isFromAppLock,
    this.onPerformSignOut,
    this.onLocalSignOutFallback,
  });

  final Patient? patient;
  final _LogoutStrings strings;
  final bool isTablet;
  final bool hasUnsavedChanges;
  final bool isOffline;
  final bool isFromAppLock;
  final Future<void> Function()? onPerformSignOut;
  final Future<void> Function()? onLocalSignOutFallback;

  @override
  State<_LogoutFlowCard> createState() => _LogoutFlowCardState();
}

class _LogoutFlowCardState extends State<_LogoutFlowCard> {
  _LogoutSheetPhase _phase = _LogoutSheetPhase.confirm;

  Future<void> _handleConfirmTap({bool retry = false}) async {
    if (widget.onPerformSignOut == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _phase = retry
          ? _LogoutSheetPhase.retrying
          : _LogoutSheetPhase.signingOut;
    });
    try {
      await widget.onPerformSignOut!();
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _phase = _LogoutSheetPhase.remoteFailed);
      }
    }
  }

  Future<void> _handleLocalSignOut() async {
    setState(() => _phase = _LogoutSheetPhase.localFinishing);
    try {
      if (widget.onLocalSignOutFallback != null) {
        await widget.onLocalSignOutFallback!();
      } else if (widget.onPerformSignOut != null) {
        await widget.onPerformSignOut!();
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final surfaceAlt =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC);

    final bool busy = _phase == _LogoutSheetPhase.signingOut ||
        _phase == _LogoutSheetPhase.retrying ||
        _phase == _LogoutSheetPhase.localFinishing;

    return PopScope(
      canPop: !busy,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.isTablet) ...[
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF4C1418)
                    : const Color(0xFFFEE2E2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.logOut,
                color: AppColors.error,
                size: 21,
              ),
            ),
            const SizedBox(height: 14),
            ...switch (_phase) {
              _LogoutSheetPhase.confirm => _buildConfirmBody(
                  isDark: isDark,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  surfaceAlt: surfaceAlt,
                ),
              _LogoutSheetPhase.signingOut => _buildProgressBody(
                  title: widget.strings.loggingOutTitle,
                  subtitle: widget.strings.loggingOutSubtitle,
                  buttonLabel: 'Logging out...',
                  isDark: isDark,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  surfaceAlt: surfaceAlt,
                  showAccountCard: true,
                ),
              _LogoutSheetPhase.retrying => _buildProgressBody(
                  title: 'Retrying sign-out...',
                  subtitle: 'Attempting to end your remote session again.',
                  buttonLabel: 'Retrying...',
                  isDark: isDark,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  surfaceAlt: surfaceAlt,
                  showAccountCard: true,
                  secondaryLocalOption: true,
                ),
              _LogoutSheetPhase.remoteFailed => _buildRemoteFailedBody(
                  isDark: isDark,
                  borderColor: borderColor,
                  subtleText: subtleText,
                ),
              _LogoutSheetPhase.localConfirm => _buildLocalConfirmBody(
                  isDark: isDark,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  surfaceAlt: surfaceAlt,
                ),
              _LogoutSheetPhase.localFinishing => _buildProgressBody(
                  title: 'Finishing sign-out.',
                  subtitle:
                      'Clearing cached health data and session credentials from this device.',
                  buttonLabel: 'Clearing local session...',
                  footnote: 'This usually takes less than a second.',
                  isDark: isDark,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  surfaceAlt: surfaceAlt,
                  showAccountCard: false,
                ),
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _buildConfirmBody({
    required bool isDark,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
    required Color surfaceAlt,
  }) {
    final s = widget.strings;
    final subtitleText = widget.isFromAppLock
        ? 'You are currently on the App Lock screen. Account details are hidden to protect your privacy.'
        : s.subtitle;

    final primaryCtaLabel = widget.isOffline
        ? 'Sign Out on This Device'
        : s.logOutCta;
    final secondaryCtaLabel = widget.isFromAppLock
        ? 'Return to App Lock'
        : s.stayLoggedInCta;

    return [
      Text(
        s.title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        subtitleText,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
      ),
      if (widget.patient != null && !widget.isFromAppLock) ...[
        const SizedBox(height: 14),
        _LogoutAccountSummaryCard(
          patient: widget.patient!,
          isDark: isDark,
          surfaceAlt: surfaceAlt,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
      ],
      if (widget.hasUnsavedChanges) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B2416) : const Color(0xFFFFF8EC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.triangleAlert,
                size: 15,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'You have unsaved changes.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Any unsaved edits on this screen will be discarded if you log out now.',
                      style: TextStyle(fontSize: 11, color: subtleText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      if (widget.isOffline) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.wifiOff,
                size: 15,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "You're currently offline.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'You can still sign out on this device. Your remote session will end automatically when you reconnect.',
                      style: TextStyle(fontSize: 11, color: subtleText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 14,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              widget.isFromAppLock
                  ? 'You will need to sign in again with your email and password to access your health records.'
                  : s.reassurance,
              style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.35),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      if (widget.isTablet)
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('cancelLogoutButton'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  side: BorderSide(color: borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(secondaryCtaLabel),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                key: const Key('confirmLogoutButton'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => _handleConfirmTap(),
                icon: const Icon(LucideIcons.logOut, size: 16),
                label: Text(primaryCtaLabel),
              ),
            ),
          ],
        )
      else ...[
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('confirmLogoutButton'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => _handleConfirmTap(),
            icon: const Icon(LucideIcons.logOut, size: 16),
            label: Text(primaryCtaLabel),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            key: const Key('cancelLogoutButton'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              side: BorderSide(color: borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(secondaryCtaLabel),
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildProgressBody({
    required String title,
    required String subtitle,
    required String buttonLabel,
    String? footnote,
    required bool isDark,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
    required Color surfaceAlt,
    required bool showAccountCard,
    bool secondaryLocalOption = false,
  }) {
    return [
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      Text(
        subtitle,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, color: subtleText),
      ),
      if (showAccountCard && widget.patient != null && !widget.isFromAppLock) ...[
        const SizedBox(height: 14),
        _LogoutAccountSummaryCard(
          patient: widget.patient!,
          isDark: isDark,
          surfaceAlt: surfaceAlt,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
      ],
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            disabledBackgroundColor: AppColors.error.withValues(alpha: 0.72),
            disabledForegroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          ),
          label: Text(buttonLabel),
        ),
      ),
      if (secondaryLocalOption) ...[
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () =>
                setState(() => _phase = _LogoutSheetPhase.localConfirm),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              side: BorderSide(color: borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Sign Out on This Device'),
          ),
        ),
      ],
      if (footnote != null) ...[
        const SizedBox(height: 10),
        Text(
          footnote,
          style: TextStyle(fontSize: 11, color: subtleText),
        ),
      ],
    ];
  }

  List<Widget> _buildRemoteFailedBody({
    required bool isDark,
    required Color borderColor,
    required Color subtleText,
  }) {
    return [
      const Text(
        "Couldn't complete online sign-out.",
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        "We couldn't reach Healora servers to end your remote session.",
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2D161A) : const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.error.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              LucideIcons.wifiOff,
              size: 16,
              color: AppColors.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Connection interrupted',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Retry to end your session everywhere, or sign out on this device only.',
                    style: TextStyle(fontSize: 11.5, color: subtleText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => _handleConfirmTap(retry: true),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('Try Again'),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: () =>
              setState(() => _phase = _LogoutSheetPhase.localConfirm),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            side: BorderSide(color: borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('Sign Out on This Device'),
        ),
      ),
    ];
  }

  List<Widget> _buildLocalConfirmBody({
    required bool isDark,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
    required Color surfaceAlt,
  }) {
    return [
      const Text(
        'Sign out on this device?',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'Your local session and cached health data on this phone will be cleared immediately.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
      ),
      if (widget.patient != null) ...[
        const SizedBox(height: 14),
        _LogoutAccountSummaryCard(
          patient: widget.patient!,
          isDark: isDark,
          surfaceAlt: surfaceAlt,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
      ],
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldCheck, size: 14, color: primaryColor),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              'Your remote session will expire automatically. Saved account data remains secure in Healora.',
              style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.35),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _handleLocalSignOut,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(LucideIcons.logOut, size: 16),
          label: const Text('Sign Out on This Device'),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            side: BorderSide(color: borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(widget.strings.stayLoggedInCta),
        ),
      ),
    ];
  }
}

class _LogoutAccountSummaryCard extends StatelessWidget {
  const _LogoutAccountSummaryCard({
    required this.patient,
    required this.isDark,
    required this.surfaceAlt,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final Patient patient;
  final bool isDark;
  final Color surfaceAlt;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: isDark
                ? const Color(0xFF0E3E3A)
                : const Color(0xFFDFF7F2),
            child: Text(
              _initialsOf(patient.fullName),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: primaryColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  patient.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${_maskEmail(patient.email)}\nPatient account',
                  style: TextStyle(
                    fontSize: 11,
                    color: subtleText,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : const Color(0xFFDFF7F2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Active',
              style: TextStyle(
                fontSize: 10.5,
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
