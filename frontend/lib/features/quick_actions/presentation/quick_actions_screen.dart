import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class QuickActionItem {
  const QuickActionItem({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.group,
    this.requiresOnline = false,
  });

  final String id;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String group;
  final bool requiresOnline;
}

class RecentQuickActionsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => const ['book_appointment', 'medical_records', 'health_reading'];

  void recordUse(String actionId) {
    final next = [
      actionId,
      for (final existing in state)
        if (existing != actionId) existing,
    ];
    state = next.take(3).toList();
  }
}

final recentQuickActionsProvider =
    NotifierProvider<RecentQuickActionsNotifier, List<String>>(
  RecentQuickActionsNotifier.new,
);

class QuickActionsScreen extends ConsumerWidget {
  const QuickActionsScreen({super.key});

  static const List<QuickActionItem> allShortcuts = [
    QuickActionItem(
      id: 'book_appointment',
      label: 'Book appointment',
      subtitle: 'Schedule a visit',
      icon: LucideIcons.calendarPlus,
      accent: Color(0xFF087F72),
      group: 'Healthcare Services',
      requiresOnline: true,
    ),
    QuickActionItem(
      id: 'video_consultation',
      label: 'Video consultation',
      subtitle: 'Join telehealth',
      icon: LucideIcons.video,
      accent: Color(0xFF0284C7),
      group: 'Healthcare Services',
      requiresOnline: true,
    ),
    QuickActionItem(
      id: 'find_doctors',
      label: 'Find doctors',
      subtitle: 'Verified directory',
      icon: LucideIcons.stethoscope,
      accent: Color(0xFF4F46E5),
      group: 'Healthcare Services',
    ),
    QuickActionItem(
      id: 'medical_records',
      label: 'Medical records',
      subtitle: 'Reports & vitals',
      icon: LucideIcons.fileText,
      accent: Color(0xFF7C3AED),
      group: 'My Health',
    ),
    QuickActionItem(
      id: 'medications',
      label: 'Medications',
      subtitle: 'Daily schedule',
      icon: LucideIcons.pill,
      accent: Color(0xFFD97706),
      group: 'My Health',
    ),
    QuickActionItem(
      id: 'health_reading',
      label: 'Add health reading',
      subtitle: 'Log vitals',
      icon: LucideIcons.activity,
      accent: Color(0xFFE11D48),
      group: 'My Health',
    ),
    QuickActionItem(
      id: 'find_facilities',
      label: 'Find facilities',
      subtitle: 'Clinics & labs',
      icon: LucideIcons.building2,
      accent: Color(0xFF0891B2),
      group: 'Discovery & Support',
    ),
    QuickActionItem(
      id: 'health_articles',
      label: 'Health articles',
      subtitle: 'Wellness guides',
      icon: LucideIcons.bookOpen,
      accent: Color(0xFF16A34A),
      group: 'Discovery & Support',
    ),
    QuickActionItem(
      id: 'help_support',
      label: 'Help & support',
      subtitle: 'FAQs & tickets',
      icon: LucideIcons.lifeBuoy,
      accent: Color(0xFFDB2777),
      group: 'Discovery & Support',
    ),
  ];

  void _handleActionTap(
    BuildContext context,
    WidgetRef ref,
    QuickActionItem item,
    bool isOffline,
  ) {
    ref.read(recentQuickActionsProvider.notifier).recordUse(item.id);

    if (isOffline && item.requiresOnline) {
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetCtx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 30,
                    color: AppColors.warning,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "You're offline",
                    textAlign: TextAlign.center,
                    style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'This scheduling action requires an internet connection. Offline discovery shortcuts remain available.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: const Text('Got it'),
                  ),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    final router = GoRouter.maybeOf(context);
    switch (item.id) {
      case 'book_appointment':
      case 'find_doctors':
        router?.go('/doctors');
      case 'video_consultation':
        final upcoming = (ref.read(appointmentsControllerProvider).value ?? [])
            .where((a) => a.isUpcoming && a.canJoinConsultation)
            .toList();
        if (upcoming.isNotEmpty) {
          router?.push('/consultation/${upcoming.first.id}');
        } else {
          router?.go('/appointments');
        }
      case 'medical_records':
        router?.go('/records');
      case 'medications':
        router?.push('/medications');
      case 'health_reading':
        router?.push('/health-overview');
      case 'find_facilities':
        router?.push('/facilities');
      case 'health_articles':
        router?.push('/articles');
      case 'help_support':
        router?.push('/support');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final isOffline = ref.watch(dashboardOfflineProvider);
    final recentIds = ref.watch(recentQuickActionsProvider);
    final recentItems = recentIds
        .map(
          (id) => allShortcuts.where((e) => e.id == id).firstOrNull,
        )
        .whereType<QuickActionItem>()
        .toList();

    final groups = [
      'Healthcare Services',
      'My Health',
      'Discovery & Support',
    ];

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Quick Actions',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A280A)
                          : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "You're offline. Some scheduling shortcuts require connection.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isTablet = constraints.maxWidth >= 720;

                      final introBlock = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ALL YOUR CARE SHORTCUTS',
                            style: textTheme.labelMedium?.copyWith(
                              color: primaryColor,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'What can we help you with?',
                            style: textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Jump directly to booking, records, facilities, and health tracking.',
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                              height: 1.4,
                            ),
                          ),
                        ],
                      );

                      final heroBanner = Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? const [
                                    Color(0xFF0E4D47),
                                    Color(0xFF0A3330),
                                  ]
                                : const [
                                    AppColors.primary,
                                    Color(0xFF0F6B60),
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PRIMARY CARE ACTION',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Book your next appointment',
                              style: textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Browse verified doctors by specialty, fees, and telehealth.',
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.primary,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => _handleActionTap(
                                context,
                                ref,
                                allShortcuts.first,
                                isOffline,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Book Appointment',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(Icons.arrow_forward_rounded, size: 17),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );

                      return ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                        children: [
                          if (isTablet)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: introBlock),
                                const SizedBox(width: 18),
                                Expanded(child: heroBanner),
                              ],
                            )
                          else ...[
                            introBlock,
                            const SizedBox(height: 16),
                            heroBanner,
                          ],
                          if (recentItems.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            Text(
                              'Recently used',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                for (var i = 0; i < recentItems.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 10),
                                  Expanded(
                                    child: _QuickActionCard(
                                      item: recentItems[i],
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      subtleText: subtleText,
                                      onTap: () => _handleActionTap(
                                        context,
                                        ref,
                                        recentItems[i],
                                        isOffline,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                          for (final group in groups) ...[
                            const SizedBox(height: 22),
                            Text(
                              group,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Builder(
                              builder: (_) {
                                final groupItems = allShortcuts
                                    .where((e) => e.group == group)
                                    .toList();
                                return Row(
                                  children: [
                                    for (var i = 0;
                                        i < groupItems.length;
                                        i++) ...[
                                      if (i > 0) const SizedBox(width: 10),
                                      Expanded(
                                        child: _QuickActionCard(
                                          key: Key('quickAction_${groupItems[i].id}'),
                                          item: groupItems[i],
                                          surfaceColor: surfaceColor,
                                          borderColor: borderColor,
                                          subtleText: subtleText,
                                          onTap: () => _handleActionTap(
                                            context,
                                            ref,
                                            groupItems[i],
                                            isOffline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: primaryColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.compass,
                                  size: 20,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'New to Healora?',
                                        style: textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: primaryColor,
                                        ),
                                      ),
                                      Text(
                                        'Explore all 15 healthcare specialties to find care.',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () =>
                                      context.push('/specialties'),
                                  child: Text(
                                    'Explore',
                                    style: TextStyle(
                                      color: primaryColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    super.key,
    required this.item,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTap,
  });

  final QuickActionItem item;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: item.accent.withValues(alpha: 0.14),
              child: Icon(item.icon, size: 19, color: item.accent),
            ),
            const SizedBox(height: 10),
            Text(
              item.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 10.5,
                color: subtleText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
