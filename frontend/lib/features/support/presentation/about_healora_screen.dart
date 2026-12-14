import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/support/presentation/about_healora_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full About Healora screen presenting mission, vision, core values,
/// application metadata, release notes, developer profile, tech stack,
/// connect links, legal acknowledgements, and responsive tablet layout.
class AboutHealoraScreen extends StatefulWidget {
  const AboutHealoraScreen({
    super.key,
    this.isOffline = false,
  });

  final bool isOffline;

  @override
  State<AboutHealoraScreen> createState() => _AboutHealoraScreenState();
}

class _AboutHealoraScreenState extends State<AboutHealoraScreen> {
  static const String _langPrefKey = 'healora_app_language';

  String _language = 'English';
  bool _appInfoCopied = false;
  bool _techExpanded = false;
  bool _externalLinkError = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _language = prefs.getString(_langPrefKey) ?? 'English';
    });
  }

  String _platformLabel() {
    if (kIsWeb) return 'Web / Mobile';
    return 'Android / iOS';
  }

  Future<void> _copyAppInfo() async {
    final summary = 'Application Name: Healora\n'
        'Version: 1.0.0\n'
        'Build Number: 100\n'
        'Platform: ${_platformLabel()}\n'
        'Release Channel: Portfolio Demo\n'
        'Application Language: $_language';
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    setState(() => _appInfoCopied = true);
  }

  Future<void> _openPortfolio() async {
    if (widget.isOffline) {
      setState(() => _externalLinkError = true);
      return;
    }
    setState(() => _externalLinkError = false);
    await Clipboard.setData(
      const ClipboardData(text: AboutHealoraCatalog.portfolioUrl),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Developer portfolio URL copied (${AboutHealoraCatalog.portfolioUrl}).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;
    final strings = AboutStrings.forLanguage(_language);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _AboutTopBar(
              title: strings.appBarTitle,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
            ),
            Expanded(
              child: isTablet
                  ? _buildTabletBody(
                      strings: strings,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    )
                  : _buildMobileBody(
                      strings: strings,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBody({
    required AboutStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        if (widget.isOffline) ...[
          _OfflineAboutBanner(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
          ),
          const SizedBox(height: 12),
        ],
        _BrandIntroCard(strings: strings, isDark: isDark),
        const SizedBox(height: 12),
        _AboutIntroCard(
          strings: strings,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 12),
        _MissionCard(
          strings: strings,
          isDark: isDark,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 12),
        _VisionCard(
          strings: strings,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 16),
        _FeaturesGridSection(
          title: strings.everythingTitle,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 16),
        _CoreValuesSection(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 16),
        _AppInformationSection(
          platformLabel: _platformLabel(),
          language: _language,
          copied: _appInfoCopied,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onCopy: _copyAppInfo,
        ),
        const SizedBox(height: 12),
        _WhatsNewRowCard(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const WhatsNewScreen()),
          ),
        ),
        const SizedBox(height: 16),
        _DeveloperCard(
          externalLinkError: _externalLinkError,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onViewPortfolio: _openPortfolio,
        ),
        const SizedBox(height: 12),
        _TechStackAccordion(
          expanded: _techExpanded,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          onToggle: () => setState(() => _techExpanded = !_techExpanded),
        ),
        const SizedBox(height: 14),
        _PrivacyMattersCard(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onPrivacyPolicy: () => context.push('/privacy'),
          onPrivacyDataSettings: () =>
              context.push('/profile/settings/privacy-data'),
        ),
        const SizedBox(height: 16),
        _ConnectSection(
          isOffline: widget.isOffline,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onHelpCentre: () => context.push('/help-centre'),
          onSendFeedback: () {
            if (!widget.isOffline) context.push('/feedback');
          },
          onShare: () => showShareHealoraSheet(context),
        ),
        const SizedBox(height: 16),
        _LegalSection(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onTerms: () => context.push('/terms'),
          onPrivacy: () => context.push('/privacy'),
          onLicenses: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const OpenSourceLicensesScreen(),
            ),
          ),
          onMedicalDisclaimer: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const MedicalDisclaimerScreen(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _PortfolioDemoNoticeCard(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 22),
        _BrandFooter(
          isDark: isDark,
          primaryColor: primaryColor,
          subtleText: subtleText,
          strings: strings,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required AboutStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.isOffline) ...[
                      _OfflineAboutBanner(
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 12),
                    ],
                    _BrandIntroCard(strings: strings, isDark: isDark),
                    const SizedBox(height: 12),
                    _MissionCard(
                      strings: strings,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 12),
                    _VisionCard(
                      strings: strings,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 14),
                    _DeveloperCard(
                      externalLinkError: _externalLinkError,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onViewPortfolio: _openPortfolio,
                    ),
                    const SizedBox(height: 20),
                    _BrandFooter(
                      isDark: isDark,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      strings: strings,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _AboutIntroCard(
                      strings: strings,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 16),
                    _FeaturesGridSection(
                      title: strings.everythingTitle,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 16),
                    _CoreValuesSection(
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 16),
                    _AppInformationSection(
                      platformLabel: _platformLabel(),
                      language: _language,
                      copied: _appInfoCopied,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onCopy: _copyAppInfo,
                    ),
                    const SizedBox(height: 12),
                    _WhatsNewRowCard(
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const WhatsNewScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _TechStackAccordion(
                      expanded: _techExpanded,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                      onToggle: () =>
                          setState(() => _techExpanded = !_techExpanded),
                    ),
                    const SizedBox(height: 14),
                    _PrivacyMattersCard(
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onPrivacyPolicy: () => context.push('/privacy'),
                      onPrivacyDataSettings: () =>
                          context.push('/profile/settings/privacy-data'),
                    ),
                    const SizedBox(height: 16),
                    _ConnectSection(
                      isOffline: widget.isOffline,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onHelpCentre: () => context.push('/help-centre'),
                      onSendFeedback: () {
                        if (!widget.isOffline) context.push('/feedback');
                      },
                      onShare: () => showShareHealoraSheet(context),
                    ),
                    const SizedBox(height: 16),
                    _LegalSection(
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onTerms: () => context.push('/terms'),
                      onPrivacy: () => context.push('/privacy'),
                      onLicenses: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const OpenSourceLicensesScreen(),
                        ),
                      ),
                      onMedicalDisclaimer: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MedicalDisclaimerScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _PortfolioDemoNoticeCard(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutTopBar extends StatelessWidget {
  const _AboutTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;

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
                onTap: () => Navigator.of(context).maybePop(),
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.arrow_back, size: 20),
                ),
              ),
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

class _BrandIntroCard extends StatelessWidget {
  const _BrandIntroCard({
    required this.strings,
    required this.isDark,
  });

  final AboutStrings strings;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0B554A), Color(0xFF083E37)]
              : const [Color(0xFF0A7465), Color(0xFF075C50)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              LucideIcons.shield,
              size: 22,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'healora.',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            strings.tagline,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _PillTag('Version 1.0.0'),
              _PillTag('Portfolio Demo'),
            ],
          ),
        ],
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  const _PillTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _AboutIntroCard extends StatelessWidget {
  const _AboutIntroCard({
    required this.strings,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final AboutStrings strings;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.aboutHeadline,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            strings.aboutBody,
            style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.strings,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
  });

  final AboutStrings strings;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.missionEyebrow,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.missionTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.missionBody,
                  style:
                      TextStyle(fontSize: 12, color: subtleText, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103F3B) : Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.target, size: 17, color: primaryColor),
          ),
        ],
      ),
    );
  }
}

class _VisionCard extends StatelessWidget {
  const _VisionCard({
    required this.strings,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final AboutStrings strings;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.visionEyebrow,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.visionTitle,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            strings.visionBody,
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _FeaturesGridSection extends StatelessWidget {
  const _FeaturesGridSection({
    required this.title,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final String title;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        icon: LucideIcons.stethoscope,
        title: 'Find Doctors',
        desc: 'Discover doctors and explore medical specialties.',
        comingSoon: false,
      ),
      (
        icon: LucideIcons.calendarCheck,
        title: 'Book Appointments',
        desc: 'Organize upcoming and past clinic appointments.',
        comingSoon: false,
      ),
      (
        icon: LucideIcons.folder,
        title: 'Medical Records',
        desc: 'Keep your health documents organized.',
        comingSoon: false,
      ),
      (
        icon: LucideIcons.pill,
        title: 'Medication Reminders',
        desc: 'Manage medication schedules and reminders.',
        comingSoon: false,
      ),
      (
        icon: LucideIcons.video,
        title: 'Online Consultations',
        desc: 'Explore a simulated virtual consultation experience.',
        comingSoon: true,
      ),
      (
        icon: LucideIcons.trendingUp,
        title: 'Health Overview',
        desc: 'Track your self-reported health readings.',
        comingSoon: true,
      ),
    ];

    Widget card(({
      IconData icon,
      String title,
      String desc,
      bool comingSoon,
    }) item) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.icon, size: 15, color: primaryColor),
              ),
              const SizedBox(height: 8),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.desc,
                style: TextStyle(fontSize: 11, color: subtleText, height: 1.3),
              ),
              if (item.comingSoon) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFDFF7F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Coming Soon',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < items.length; i += 2) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                card(items[i]),
                const SizedBox(width: 10),
                card(items[i + 1]),
              ],
            ),
          ),
          if (i + 2 < items.length) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _CoreValuesSection extends StatelessWidget {
  const _CoreValuesSection({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    const values = [
      (
        icon: LucideIcons.heart,
        title: 'Patient First',
        desc: 'Design every experience around the needs of the individual.',
      ),
      (
        icon: LucideIcons.shield,
        title: 'Privacy by Design',
        desc:
            'Make thoughtful choices about personal information, permissions and data access.',
      ),
      (
        icon: LucideIcons.gitBranch,
        title: 'Simplicity',
        desc:
            'Make complex healthcare workflows easier to understand and navigate.',
      ),
      (
        icon: LucideIcons.accessibility,
        title: 'Accessibility',
        desc:
            'Create experiences that accommodate different languages, abilities and preferences.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'What we believe in.',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < values.length; i++) ...[
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(values[i].icon, size: 16, color: primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        values[i].title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        values[i].desc,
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
          if (i < values.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _AppInformationSection extends StatelessWidget {
  const _AppInformationSection({
    required this.platformLabel,
    required this.language,
    required this.copied,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onCopy,
  });

  final String platformLabel;
  final String language;
  final bool copied;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Application Name', 'Healora'),
      ('Version', '1.0.0'),
      ('Build Number', '100'),
      ('Platform', platformLabel),
      ('Release Channel', 'Portfolio Demo'),
      ('Application Language', language),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'App Information',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
              for (var i = 0; i < rows.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Text(
                        rows[i].$1,
                        style: TextStyle(fontSize: 12.5, color: subtleText),
                      ),
                      const Spacer(),
                      Text(
                        rows[i].$2,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < rows.length - 1) Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
        if (copied) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.circleCheck, size: 15, color: primaryColor),
                const SizedBox(width: 8),
                const Text(
                  'App information copied to clipboard.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: onCopy,
          style: FilledButton.styleFrom(
            backgroundColor:
                isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD5F5EE),
            foregroundColor: primaryColor,
            minimumSize: const Size(0, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(LucideIcons.copy, size: 16),
          label: const Text(
            'Copy App Information',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _WhatsNewRowCard extends StatelessWidget {
  const _WhatsNewRowCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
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
                child: Icon(LucideIcons.sparkles, size: 17, color: primaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "What's New",
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Explore recent improvements and updates.',
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeveloperCard extends StatelessWidget {
  const _DeveloperCard({
    required this.externalLinkError,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onViewPortfolio,
  });

  final bool externalLinkError;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onViewPortfolio;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Behind Healora',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFDFF7F2),
                    child: Text(
                      'BM',
                      style: TextStyle(
                        fontSize: 13,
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
                        const Text(
                          'Bhanu Shankar Mandala',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Full-Stack Developer\nIndependent Portfolio Project',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: subtleText,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Healora is an independent software portfolio project created to demonstrate thoughtful healthcare UI/UX design, mobile application development and full-stack engineering.',
                style:
                    TextStyle(fontSize: 12, color: subtleText, height: 1.4),
              ),
              if (externalLinkError) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF2D161A)
                        : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Text(
                    'Unable to open external link. Please try again later.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.error),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onViewPortfolio,
                style: FilledButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD5F5EE),
                  foregroundColor: primaryColor,
                  minimumSize: const Size(0, 42),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(LucideIcons.externalLink, size: 15),
                label: const Text(
                  'View Developer Portfolio',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TechStackAccordion extends StatelessWidget {
  const _TechStackAccordion({
    required this.expanded,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onToggle,
  });

  final bool expanded;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Built with modern technology.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: borderColor),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tech in AboutHealoraCatalog.techStack)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        tech,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PrivacyMattersCard extends StatelessWidget {
  const _PrivacyMattersCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onPrivacyPolicy,
    required this.onPrivacyDataSettings,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onPrivacyPolicy;
  final VoidCallback onPrivacyDataSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.shieldCheck, size: 17, color: primaryColor),
              const SizedBox(width: 8),
              const Text(
                'Your privacy matters.',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Healora is designed with privacy-conscious workflows, account protection and controlled access to personal information.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onPrivacyPolicy,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: surfaceColor,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Privacy Policy',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onPrivacyDataSettings,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: surfaceColor,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Privacy & Data Settings',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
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

class _ConnectSection extends StatelessWidget {
  const _ConnectSection({
    required this.isOffline,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onHelpCentre,
    required this.onSendFeedback,
    required this.onShare,
  });

  final bool isOffline;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onHelpCentre;
  final VoidCallback onSendFeedback;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    Widget navRow(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap, {
      bool disabled = false,
    }) {
      return Material(
        color: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: disabled ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11.5, color: subtleText),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Connect with Healora.',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        navRow(
          LucideIcons.headphones,
          'Help Centre',
          'Find answers and application guides.',
          onHelpCentre,
        ),
        const SizedBox(height: 8),
        navRow(
          LucideIcons.messageSquare,
          'Send Feedback',
          isOffline
              ? 'Share suggestions and improvements. (Requires internet)'
              : 'Share suggestions and improvements.',
          onSendFeedback,
          disabled: isOffline,
        ),
        const SizedBox(height: 8),
        navRow(
          LucideIcons.share2,
          'Share Healora',
          'Introduce Healora to someone else.',
          onShare,
        ),
      ],
    );
  }
}

class _LegalSection extends StatelessWidget {
  const _LegalSection({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTerms,
    required this.onPrivacy,
    required this.onLicenses,
    required this.onMedicalDisclaimer,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final VoidCallback onLicenses;
  final VoidCallback onMedicalDisclaimer;

  @override
  Widget build(BuildContext context) {
    Widget item(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) {
      return Material(
        color: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11.5, color: subtleText),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Legal',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        item(
          LucideIcons.fileText,
          'Terms & Conditions',
          'Review application terms of use.',
          onTerms,
        ),
        const SizedBox(height: 8),
        item(
          LucideIcons.shield,
          'Privacy Policy',
          'Learn how your information is handled.',
          onPrivacy,
        ),
        const SizedBox(height: 8),
        item(
          LucideIcons.codeXml,
          'Open Source Licenses',
          'Third-party libraries and acknowledgements.',
          onLicenses,
        ),
        const SizedBox(height: 8),
        item(
          LucideIcons.shieldCheck,
          'Medical Disclaimer',
          'Important portfolio demonstration notice.',
          onMedicalDisclaimer,
        ),
      ],
    );
  }
}

class _PortfolioDemoNoticeCard extends StatelessWidget {
  const _PortfolioDemoNoticeCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(LucideIcons.info, size: 16, color: subtleText),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'A healthcare technology demonstration.',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Healora is an independent portfolio project. Healthcare providers, appointments and other clinical experiences shown in the application are for demonstration purposes.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: subtleText,
                    height: 1.4,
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

class _OfflineAboutBanner extends StatelessWidget {
  const _OfflineAboutBanner({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.wifiOff, size: 17, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "You're offline. External links and updates aren't available.",
              style: TextStyle(fontSize: 12, color: subtleText),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandFooter extends StatelessWidget {
  const _BrandFooter({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.strings,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final AboutStrings strings;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2),
            shape: BoxShape.circle,
          ),
          child: Icon(LucideIcons.heart, size: 16, color: primaryColor),
        ),
        const SizedBox(height: 8),
        const Text(
          'healora.',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        Text(
          strings.tagline,
          style: TextStyle(fontSize: 11.5, color: subtleText),
        ),
        const SizedBox(height: 4),
        Text(
          'Designed and developed by Bhanu Shankar Mandala',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: subtleText),
        ),
        Text(
          'Version 1.0.0 · © 2026',
          style: TextStyle(fontSize: 10.5, color: subtleText),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.heart, size: 11, color: primaryColor),
            const SizedBox(width: 4),
            Text(
              'Built with care.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: subtleText,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
