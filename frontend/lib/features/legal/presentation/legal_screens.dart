import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';

class _GlanceItem {
  const _GlanceItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;
}

class _LegalSection {
  const _LegalSection({
    required this.number,
    required this.title,
    required this.paragraphs,
    this.bullets = const [],
    this.controlCards = const [],
    this.warningTitle,
    this.warningBody,
    this.actionLabel,
    this.actionRoute,
  });

  final String number;
  final String title;
  final List<String> paragraphs;
  final List<String> bullets;
  final List<_GlanceItem> controlCards;
  final String? warningTitle;
  final String? warningBody;
  final String? actionLabel;
  final String? actionRoute;
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const List<_LegalSection> _sections = [
    _LegalSection(
      number: '01',
      title: 'Introduction & Acceptance',
      paragraphs: [
        'Welcome to Healora (MediConnect). By accessing or using our mobile application, appointment scheduling tools, or digital health record features, you agree to be bound by these Terms & Conditions.',
        'Portfolio & Demo Disclaimer: Healora is a demonstration application using fictional patient and clinician data. It does not provide live medical advice, diagnosis, treatment, or emergency care.',
      ],
    ),
    _LegalSection(
      number: '02',
      title: 'Eligibility & Account Registration',
      paragraphs: [
        'To create an account and access personalized health tools, you must meet the following requirements:',
      ],
      bullets: [
        'Be at least 18 years old or have verified guardian consent.',
        'Provide accurate demo registration details without submitting real PHI.',
        'Maintain the confidentiality of your login credentials and session.',
      ],
    ),
    _LegalSection(
      number: '03',
      title: 'Healthcare Services',
      paragraphs: [
        'Healora helps connect patients with clinicians for appointment scheduling, telehealth visits, prescription tracking, and medical history organization.',
        'In demonstration mode, clinician availability, video consultations, invoices, and notifications are simulated locally for workflow testing.',
      ],
    ),
    _LegalSection(
      number: '04',
      title: 'Appointments & Cancellations',
      paragraphs: [
        'Booked consultations reserve a simulated clinician time slot. You may reschedule or cancel upcoming appointments directly from the Bookings tab.',
      ],
    ),
    _LegalSection(
      number: '05',
      title: 'Digital Health Records',
      paragraphs: [
        'Records, prescriptions, lab summaries, and vital metrics shown in the app are local sample records designed to illustrate personal health record management.',
      ],
    ),
    _LegalSection(
      number: '06',
      title: 'Medical Disclaimer',
      paragraphs: [
        'Content inside Healora is for informational and product demonstration purposes only and is never a substitute for professional medical evaluation.',
      ],
      warningTitle: 'Medical Emergency Notice',
      warningBody:
          'Do NOT use Healora for medical emergencies. If you experience chest pain, difficulty breathing, or any urgent symptom, call emergency services or go to the nearest emergency department immediately.',
    ),
    _LegalSection(
      number: '07',
      title: 'User Responsibilities',
      paragraphs: [
        'When interacting with Healora, you agree to use the platform responsibly:',
      ],
      bullets: [
        'Do not enter real Protected Health Information (PHI) or real payment cards.',
        'Keep account credentials confidential and sign out on shared devices.',
        'Use scheduling and consultation features respectfully and lawfully.',
      ],
    ),
    _LegalSection(
      number: '08',
      title: 'Privacy & Personal Information',
      paragraphs: [
        'Your privacy matters to us. Our Privacy Policy explains how local demo storage, secure session tokens, and production safeguards are handled.',
      ],
      actionLabel: 'Review Privacy Policy',
      actionRoute: '/privacy',
    ),
    _LegalSection(
      number: '09',
      title: 'Third-Party Services',
      paragraphs: [
        'External sign-in or inbox actions displayed in the interface represent standard integration touchpoints and run safely in simulated mode here.',
      ],
    ),
    _LegalSection(
      number: '10',
      title: 'Prohibited Uses',
      paragraphs: [
        'You may not misuse Healora in any way that compromises security or availability:',
      ],
      bullets: [
        'Attempting unauthorized access to accounts, records, or APIs.',
        'Uploading malicious code, automated scraping, or abusive payloads.',
        'Impersonating clinicians, patients, or healthcare organizations.',
      ],
    ),
    _LegalSection(
      number: '11',
      title: 'Account Suspension & Termination',
      paragraphs: [
        'Access may be suspended or cleared if account activity violates these terms or security policies. You can sign out at any time from your Profile.',
      ],
    ),
    _LegalSection(
      number: '12',
      title: 'Limitation of Liability',
      paragraphs: [
        'To the maximum extent permitted by law, Healora is provided on an "as-is" demonstration basis without warranties of uninterrupted clinical availability.',
      ],
    ),
    _LegalSection(
      number: '13',
      title: 'Changes to These Terms',
      paragraphs: [
        'We may revise these Terms & Conditions periodically to reflect platform improvements. Updated versions include a revised effective date above.',
      ],
    ),
    _LegalSection(
      number: '14',
      title: 'Contact & Support',
      paragraphs: [
        'Questions about these Terms & Conditions can be directed to our product support team at support@healora.health.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScaffold(
      headerTitle: 'Terms & Conditions',
      kicker: 'LEGAL INFORMATION',
      documentTitle: 'Terms & Conditions',
      lastUpdated: 'December 8, 2026',
      version: 'Version 1.0',
      readTime: '~4 min read',
      summaryTitle: 'Important Summary',
      summaryBody:
          'Healora is a demonstration healthcare platform using fictional clinical profiles. By continuing, you agree to these terms governing usage, demo data boundaries, and safety.',
      heroIcon: LucideIcons.fileText,
      sections: _sections,
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const List<_GlanceItem> _glanceItems = [
    _GlanceItem(
      icon: LucideIcons.database,
      title: 'What we collect',
      subtitle: 'Profile & health care details',
    ),
    _GlanceItem(
      icon: LucideIcons.heartPulse,
      title: 'Why we use it',
      subtitle: 'Appointments, records & care',
    ),
    _GlanceItem(
      icon: LucideIcons.lock,
      title: 'Who sees it',
      subtitle: 'Only you & selected clinicians',
    ),
    _GlanceItem(
      icon: LucideIcons.slidersHorizontal,
      title: 'Your controls',
      subtitle: 'Edit, review or clear anytime',
    ),
  ];

  static const List<_LegalSection> _sections = [
    _LegalSection(
      number: '01',
      title: 'Demo Data Handling',
      paragraphs: [
        'MediConnect stores mock demonstration data locally in memory and non-sensitive UI preferences (onboarding state, theme mode) in SharedPreferences. Session tokens use Flutter Secure Storage.',
      ],
    ),
    _LegalSection(
      number: '02',
      title: 'Information We Collect',
      paragraphs: [
        'When exploring registration, profile setup, or appointments, inputs are processed locally within the simulated data store.',
      ],
      bullets: [
        'Profile preferences, blood group, and allergy tags.',
        'Simulated appointment requests, prescriptions, and care messages.',
        'Local notification and display theme preferences.',
      ],
    ),
    _LegalSection(
      number: '03',
      title: 'Health Records & Sensitive Data',
      paragraphs: [
        'Medical history timelines, lab summaries, prescriptions, and consultation notes are structured cleanly for demonstration workflows.',
      ],
      warningTitle: 'Sensitive Health Information',
      warningBody:
          'Do not enter real Protected Health Information (PHI), government identifiers, or real clinical data while using demonstration mode.',
    ),
    _LegalSection(
      number: '04',
      title: 'How We Use Your Information',
      paragraphs: [
        'Information entered in Healora powers personalized scheduling, prescription tracking, and notification workflows inside the app:',
      ],
      bullets: [
        'Confirming simulated doctor bookings and generating visit passes.',
        'Surfacing upcoming medication reminders and follow-ups.',
        'Maintaining your demo family member profiles.',
      ],
    ),
    _LegalSection(
      number: '05',
      title: 'Production Architecture',
      paragraphs: [
        'In production deployments, user authentication is managed via Supabase Auth, application APIs run over TLS 1.3 via Python FastAPI, and records reside in encrypted PostgreSQL with Row-Level Security.',
      ],
    ),
    _LegalSection(
      number: '06',
      title: 'Information Sharing',
      paragraphs: [
        'We never sell your personal or health information. Simulated data stays local to your session on device.',
      ],
    ),
    _LegalSection(
      number: '07',
      title: 'Data Storage & Security',
      paragraphs: [
        'Authentication tokens are isolated inside platform-backed Flutter Secure Storage, separate from general SharedPreferences flags.',
      ],
    ),
    _LegalSection(
      number: '08',
      title: 'Your Privacy Rights & Choices',
      paragraphs: [
        'Users may view, update, or clear their profile and family entries within the app at any time or sign out to clear local session tokens:',
      ],
      controlCards: [
        _GlanceItem(
          icon: LucideIcons.eye,
          title: 'Access',
          subtitle: 'Inspect your profile, medical records & family members.',
        ),
        _GlanceItem(
          icon: LucideIcons.pencil,
          title: 'Correction',
          subtitle: 'Update personal, emergency & allergy details anytime.',
        ),
        _GlanceItem(
          icon: LucideIcons.download,
          title: 'Portability',
          subtitle: 'View downloadable QR visit passes & invoice summaries.',
        ),
        _GlanceItem(
          icon: LucideIcons.trash2,
          title: 'Deletion',
          subtitle: 'Remove family entries or sign out to clear session tokens.',
        ),
      ],
    ),
    _LegalSection(
      number: '09',
      title: 'Telehealth & Terms',
      paragraphs: [
        'Simulated consultations and scheduling operate subject to our Terms & Conditions.',
      ],
      actionLabel: 'View Terms & Conditions',
      actionRoute: '/terms',
    ),
    _LegalSection(
      number: '10',
      title: 'Retention & Deletion',
      paragraphs: [
        'In demonstration mode, mock changes persist only during app execution or until signing out.',
      ],
    ),
    _LegalSection(
      number: '11',
      title: 'Changes to This Policy',
      paragraphs: [
        'We may update this Privacy Policy as Healora evolves. Material updates are reflected by the effective date above.',
      ],
    ),
    _LegalSection(
      number: '12',
      title: 'Contact & Privacy Support',
      paragraphs: [
        'Questions or privacy inquiries can be directed to privacy@healora.health.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return const _LegalDocumentScaffold(
      headerTitle: 'Privacy Policy',
      kicker: 'YOUR PRIVACY MATTERS',
      documentTitle: 'Privacy Policy',
      lastUpdated: 'December 8, 2026',
      version: 'Version 1.0',
      readTime: '~5 min read',
      summaryTitle: 'Your health data, your control',
      summaryBody:
          'All health profiles and consultations shown in Healora run locally with mock data. We never sell your personal or health information.',
      heroIcon: LucideIcons.shieldCheck,
      glanceItems: _glanceItems,
      sections: _sections,
    );
  }
}

class _LegalDocumentScaffold extends StatefulWidget {
  const _LegalDocumentScaffold({
    required this.headerTitle,
    required this.kicker,
    required this.documentTitle,
    required this.lastUpdated,
    required this.version,
    required this.readTime,
    required this.summaryTitle,
    required this.summaryBody,
    required this.heroIcon,
    this.glanceItems = const [],
    required this.sections,
  });

  final String headerTitle;
  final String kicker;
  final String documentTitle;
  final String lastUpdated;
  final String version;
  final String readTime;
  final String summaryTitle;
  final String summaryBody;
  final IconData heroIcon;
  final List<_GlanceItem> glanceItems;
  final List<_LegalSection> sections;

  @override
  State<_LegalDocumentScaffold> createState() => _LegalDocumentScaffoldState();
}

class _LegalDocumentScaffoldState extends State<_LegalDocumentScaffold> {
  final ScrollController _scrollController = ScrollController();
  late final List<GlobalKey> _sectionKeys;
  double _scrollProgress = 0;
  int _selectedSectionIndex = 0;

  @override
  void initState() {
    super.initState();
    _sectionKeys = List.generate(widget.sections.length, (_) => GlobalKey());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final next = max <= 0 ? 1.0 : (_scrollController.offset / max).clamp(0.0, 1.0);
    if ((next - _scrollProgress).abs() > 0.01) {
      setState(() => _scrollProgress = next);
    }
  }

  Future<void> _jumpToSection(int index) async {
    setState(() => _selectedSectionIndex = index);
    final ctx = _sectionKeys[index].currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.04,
      );
    }
  }

  Future<void> _openSectionPicker() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: widget.sections.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final section = widget.sections[index];
              final isSelected = index == _selectedSectionIndex;
              return ListTile(
                dense: true,
                leading: Text(
                  section.number,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(sheetCtx).colorScheme.primary,
                  ),
                ),
                title: Text(
                  section.title,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                trailing: isSelected
                    ? Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: Theme.of(sheetCtx).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(index),
              );
            },
          ),
        );
      },
    );

    if (picked != null && mounted) {
      await _jumpToSection(picked);
    }
  }

  void _handleClose() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final currentSection = widget.sections[_selectedSectionIndex];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              color: surfaceColor,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                        child: Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _handleClose,
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: surfaceColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                widget.headerTitle,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 40,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: HealoraEmblem(
                                  size: 22,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  LinearProgressIndicator(
                    value: _scrollProgress,
                    minHeight: 2.5,
                    backgroundColor: borderColor.withValues(alpha: 0.4),
                    valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              widget.heroIcon,
                              size: 22,
                              color: primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.kicker,
                          style: textTheme.labelMedium?.copyWith(
                            color: primaryColor,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.documentTitle,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.calendar,
                                  size: 14,
                                  color: subtleText,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Last updated: ${widget.lastUpdated}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall
                                        ?.copyWith(color: subtleText),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '• ${widget.version}',
                              style: textTheme.bodySmall
                                  ?.copyWith(color: subtleText),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.readTime,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3E3A)
                                : AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: primaryColor.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                LucideIcons.info,
                                size: 18,
                                color: primaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.summaryTitle,
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: primaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.summaryBody,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.textSecondary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (widget.glanceItems.isNotEmpty) ...[
                          Text(
                            'Privacy at a Glance',
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          GridView.count(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            childAspectRatio: 1.38,
                            children: [
                              for (final item in widget.glanceItems)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF0E3E3A)
                                              : AppColors.primaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Icon(
                                          item.icon,
                                          size: 15,
                                          color: primaryColor,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.subtitle,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: 11,
                                          color: subtleText,
                                          height: 1.25,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],
                        InkWell(
                          key: const Key('jumpToSectionButton'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: _openSectionPicker,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.list,
                                  size: 16,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Jump to section',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: subtleText,
                                        ),
                                      ),
                                      Text(
                                        '${currentSection.number}. ${currentSection.title}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: subtleText,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        for (var i = 0; i < widget.sections.length; i++) ...[
                          _SectionCard(
                            sectionKey: _sectionKeys[i],
                            section: widget.sections[i],
                            isDark: isDark,
                            primaryColor: primaryColor,
                            borderColor: borderColor,
                            subtleText: subtleText,
                          ),
                          if (i < widget.sections.length - 1)
                            Divider(height: 28, color: borderColor),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const Key('legalDoneButton'),
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor:
                              isDark ? AppColors.darkBackground : Colors.white,
                        ),
                        onPressed: _handleClose,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Done',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.check_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.sectionKey,
    required this.section,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.subtleText,
  });

  final GlobalKey sectionKey;
  final _LegalSection section;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: sectionKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${section.number}.',
                style: textTheme.titleMedium?.copyWith(
                  color: primaryColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  section.title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < section.paragraphs.length; i++) ...[
            Text(
              section.paragraphs[i],
              style: textTheme.bodyMedium?.copyWith(
                color: subtleText,
                height: 1.5,
              ),
            ),
            if (i < section.paragraphs.length - 1) const SizedBox(height: 8),
          ],
          if (section.bullets.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final bullet in section.bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: primaryColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        bullet,
                        style: textTheme.bodyMedium?.copyWith(
                          color: subtleText,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (section.controlCards.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final card in section.controlCards)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(card.icon, size: 15, color: primaryColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.title,
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            card.subtitle,
                            style: textTheme.bodySmall?.copyWith(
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
              ),
          ],
          if (section.warningTitle != null && section.warningBody != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF3A280A) : AppColors.warningBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: isDark ? AppColors.warning : AppColors.warningText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.warningTitle!,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.warning
                                : AppColors.warningText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          section.warningBody!,
                          style: textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? const Color(0xFFFDE68A)
                                : AppColors.warningText,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (section.actionLabel != null && section.actionRoute != null) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                final router = GoRouter.maybeOf(context);
                if (router != null) {
                  router.push(section.actionRoute!);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      section.actionLabel!,
                      style: textTheme.labelLarge?.copyWith(
                        color: primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: primaryColor,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
