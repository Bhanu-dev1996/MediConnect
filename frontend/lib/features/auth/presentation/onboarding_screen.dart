import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.eyebrow,
    required this.leadingTitle,
    required this.accentTitle,
    required this.trailingTitle,
    required this.description,
  });

  final String eyebrow;
  final String leadingTitle;
  final String accentTitle;
  final String trailingTitle;
  final String description;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  double _pageOffset = 0;
  int _currentPage = 0;

  static const _slides = [
    _OnboardingSlideData(
      eyebrow: 'EXPERT CARE',
      leadingTitle: 'Find the right ',
      accentTitle: 'doctor',
      trailingTitle: ' for you.',
      description:
          'Discover experienced specialists, explore doctor profiles and choose the care that fits your needs.',
    ),
    _OnboardingSlideData(
      eyebrow: 'EASY APPOINTMENTS',
      leadingTitle: 'Your appointment,\n',
      accentTitle: 'your schedule.',
      trailingTitle: '',
      description:
          'Book consultations with your preferred doctor at a time that works for you, without the hassle.',
    ),
    _OnboardingSlideData(
      eyebrow: 'CONNECTED HEALTH',
      leadingTitle: 'Your health, ',
      accentTitle: 'all\nin one place.',
      trailingTitle: '',
      description:
          'Organize your medical records, track appointments and stay on top of your healthcare journey.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController.addListener(() {
      if (_pageController.hasClients) {
        setState(() {
          _pageOffset = _pageController.page ?? _currentPage.toDouble();
        });
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeAndOpenWelcome() async {
    await ref.read(onboardingControllerProvider.notifier).completeOnboarding();
    if (mounted) {
      context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isFirst = _currentPage == 0;
    final isLast = _currentPage == _slides.length - 1;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [AppColors.darkBackground, const Color(0xFF0E1D26)]
                : [const Color(0xFFF5F7FF), const Color(0xFFFDFEFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const HealoraBrandHeader(),
                    TextButton(
                      key: const Key('onboardingSkipButton'),
                      onPressed: _completeAndOpenWelcome,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  key: const Key('onboardingPageView'),
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) => setState(() => _currentPage = index),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    final delta = (_pageOffset - index).clamp(-1.0, 1.0);
                    final opacity = (1.0 - delta.abs() * 0.55).clamp(0.4, 1.0);

                    final illustration = Center(
                      child: Opacity(
                        opacity: opacity,
                        child: switch (index) {
                          0 => _DoctorIllustrationCard(
                              parallaxDelta: delta,
                            ),
                          1 => _CalendarIllustrationCard(
                              parallaxDelta: delta,
                            ),
                          _ => _HealthSummaryIllustrationCard(
                              parallaxDelta: delta,
                            ),
                        },
                      ),
                    );

                    final textBlock = Opacity(
                      opacity: opacity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slide.eyebrow,
                            style: textTheme.labelMedium?.copyWith(
                              color: primaryColor,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text.rich(
                            TextSpan(
                              style: textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                              children: [
                                TextSpan(text: slide.leadingTitle),
                                TextSpan(
                                  text: slide.accentTitle,
                                  style: TextStyle(color: primaryColor),
                                ),
                                TextSpan(text: slide.trailingTitle),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            slide.description,
                            style: textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    );

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxHeight < 480) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(height: 220, child: illustration),
                                const SizedBox(height: 12),
                                textBlock,
                                const SizedBox(height: 16),
                              ],
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: illustration),
                              textBlock,
                              const SizedBox(height: 16),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _slides.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _currentPage == i ? 24 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: _currentPage == i
                                  ? primaryColor
                                  : Theme.of(context).dividerColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (!isFirst) ...[
                          TextButton.icon(
                            key: const Key('onboardingBackButton'),
                            onPressed: () {
                              _pageController.previousPage(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                              );
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              minimumSize: const Size(84, 52),
                            ),
                            icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            label: const Text('Back'),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: FilledButton(
                            key: const Key('onboardingNextButton'),
                            onPressed: isLast
                                ? _completeAndOpenWelcome
                                : () {
                                    _pageController.nextPage(
                                      duration:
                                          const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
                                    );
                                  },
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Row(
                                key: ValueKey<bool>(isLast),
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(isLast ? 'Get Started' : 'Next'),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_forward_rounded, size: 18),
                                ],
                              ),
                            ),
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
      ),
    );
  }
}

class _FloatingBadge extends StatelessWidget {
  const _FloatingBadge({
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _DoctorIllustrationCard extends StatelessWidget {
  const _DoctorIllustrationCard({required this.parallaxDelta});

  final double parallaxDelta;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 260,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primary.withValues(alpha: 0.16)
                  : const Color(0xFFD6F7EE),
              shape: BoxShape.circle,
            ),
          ),
          Transform.translate(
            offset: Offset(-parallaxDelta * 22, 0),
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(
                      color: Color(0xFFBDF2E4),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.stethoscope,
                      size: 42,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: 84,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 22,
            left: 16,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 32, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.heart, size: 13, color: AppColors.primary),
                    SizedBox(width: 4),
                    Icon(LucideIcons.heart, size: 13, color: AppColors.primary),
                    SizedBox(width: 4),
                    Icon(LucideIcons.heart, size: 13, color: AppColors.primary),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 20,
            right: 12,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 36, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle, size: 15, color: AppColors.primary),
                    SizedBox(width: 5),
                    Text(
                      'Verified',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 14,
            left: 14,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 28, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.primaryContainer,
                      child: Icon(
                        LucideIcons.briefcaseMedical,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Dr. Maya Lin',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle, size: 7, color: AppColors.success),
                            SizedBox(width: 4),
                            Text(
                              'Available today',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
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

class _CalendarIllustrationCard extends StatelessWidget {
  const _CalendarIllustrationCard({required this.parallaxDelta});

  final double parallaxDelta;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 260,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primary.withValues(alpha: 0.16)
                  : const Color(0xFFD6F7EE),
              shape: BoxShape.circle,
            ),
          ),
          Transform.translate(
            offset: Offset(-parallaxDelta * 22, 0),
            child: Container(
              width: 244,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Dec 2026',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Icon(
                        LucideIcons.calendar,
                        size: 16,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (day, num, active) in const [
                        ('M', '12', false),
                        ('T', '13', false),
                        ('W', '14', true),
                        ('T', '15', false),
                        ('F', '16', false),
                      ])
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(
                              color: active ? AppColors.primary : null,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  day,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: active
                                        ? Colors.white70
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  num,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: active ? Colors.white : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final (time, active) in const [
                        ('09:30 AM', false),
                        ('10:45 AM', true),
                        ('02:00 PM', false),
                        ('04:15 PM', false),
                      ])
                        Container(
                          width: 86,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primaryContainer
                                : (isDark
                                    ? AppColors.darkSurfaceAlt
                                    : AppColors.background),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            time,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? AppColors.primary : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 32,
            left: 16,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 30, 0),
              child: const _FloatingBadge(
                child: Icon(
                  LucideIcons.clock,
                  size: 16,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 14,
            right: 12,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 34, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: AppColors.primary,
                      child: Icon(Icons.check, size: 14, color: Colors.white),
                    ),
                    SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Confirmed',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Wed • 10:45 AM',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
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

class _HealthSummaryIllustrationCard extends StatelessWidget {
  const _HealthSummaryIllustrationCard({required this.parallaxDelta});

  final double parallaxDelta;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 260,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primary.withValues(alpha: 0.16)
                  : const Color(0xFFD6F7EE),
              shape: BoxShape.circle,
            ),
          ),
          Transform.translate(
            offset: Offset(-parallaxDelta * 22, 0),
            child: Container(
              width: 244,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Health Summary',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '72 bpm',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 36,
                    width: double.infinity,
                    child: CustomPaint(painter: _MiniWavePainter()),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Lab Results',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Up to date',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 22,
            left: 12,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 30, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.pill, size: 13, color: AppColors.primary),
                    SizedBox(width: 5),
                    Text(
                      'Rx • Vitamin D3',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 26,
            right: 12,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 34, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.shieldCheck,
                      size: 13,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Encrypted',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 14,
            right: 14,
            child: Transform.translate(
              offset: Offset(-parallaxDelta * 28, 0),
              child: const _FloatingBadge(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: AppColors.primaryContainer,
                      child: Icon(
                        LucideIcons.calendarClock,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Daily Dose',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '8:00 AM Reminder',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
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

class _MiniWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, size.height * 0.72)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.78,
        size.width * 0.25,
        size.height * 0.45,
        size.width * 0.42,
        size.height * 0.42,
      )
      ..cubicTo(
        size.width * 0.56,
        size.height * 0.40,
        size.width * 0.62,
        size.height * 0.80,
        size.width * 0.78,
        size.height * 0.48,
      )
      ..cubicTo(
        size.width * 0.88,
        size.height * 0.28,
        size.width * 0.94,
        size.height * 0.22,
        size.width,
        size.height * 0.22,
      );
    canvas.drawPath(path, paint);

    canvas.drawCircle(
      Offset(size.width, size.height * 0.22),
      3.5,
      Paint()..color = AppColors.primary,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
