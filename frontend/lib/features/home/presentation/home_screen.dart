import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/home/presentation/home_sheets.dart';
import 'package:mediconnect/features/medications/controllers/medications_controller.dart';
import 'package:mediconnect/features/notifications/controllers/notifications_controller.dart';

String dashboardGreeting(DateTime now) {
  final hour = now.hour;
  if (hour >= 5 && hour <= 11) return 'Good morning';
  if (hour >= 12 && hour <= 16) return 'Good afternoon';
  if (hour >= 17 && hour <= 20) return 'Good evening';
  return 'Hello';
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final patient = ref.watch(authControllerProvider).value;
    final isOffline = ref.watch(dashboardOfflineProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final appointmentsAsync = ref.watch(appointmentsControllerProvider);
    final medsAsync = ref.watch(medicationsControllerProvider);
    final specialtiesAsync = ref.watch(specialtiesProvider);
    final doctorsAsync = ref.watch(popularDoctorsProvider);
    final readingsAsync = ref.watch(healthReadingsControllerProvider);
    final facilitiesAsync = ref.watch(facilitiesProvider);
    final articlesAsync = ref.watch(healthArticlesControllerProvider);

    final upcomingAppointments = (appointmentsAsync.value ?? [])
        .where((a) => a.isUpcoming)
        .toList();
    final nextAppointment =
        upcomingAppointments.isNotEmpty ? upcomingAppointments.first : null;

    final initials = _initialsFor(patient?.fullName ?? 'Alex Morgan');
    final greeting = dashboardGreeting(DateTime.now());

    Future<void> refreshAll() async {
      await Future.wait([
        ref.read(appointmentsControllerProvider.notifier).refresh(),
        ref.read(medicationsControllerProvider.notifier).refresh(),
        ref.read(notificationsControllerProvider.notifier).refresh(),
        ref.read(healthReadingsControllerProvider.notifier).refresh(),
        ref.read(healthArticlesControllerProvider.notifier).refresh(),
      ]);
      ref.invalidate(popularDoctorsProvider);
      ref.invalidate(specialtiesProvider);
      ref.invalidate(facilitiesProvider);
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refreshAll,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isTablet = constraints.maxWidth >= 720;
              final hPadding = isTablet ? 28.0 : 20.0;

              final upcomingSection = _buildUpcomingSection(
                context,
                ref,
                appointmentsAsync: appointmentsAsync,
                nextAppointment: nextAppointment,
                isDark: isDark,
                primaryColor: primaryColor,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                subtleText: subtleText,
              );

              final healthOverviewSection = _buildHealthOverviewSection(
                context,
                ref,
                readingsAsync: readingsAsync,
                isDark: isDark,
                primaryColor: primaryColor,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                subtleText: subtleText,
              );

              return ListView(
                padding: EdgeInsets.fromLTRB(hPadding, 14, hPadding, 32),
                children: [
                  _DashboardHeader(
                    initials: initials,
                    avatarUrl: patient?.avatarUrl,
                    greeting: greeting,
                    fullName: patient?.fullName ?? 'Alex Morgan',
                    unreadCount: unreadCount,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onProfileTap: () => context.go('/profile'),
                    onNotificationsTap: () => context.push('/notifications'),
                  ),
                  if (isOffline) ...[
                    const SizedBox(height: 12),
                    _OfflineBanner(isDark: isDark),
                  ],
                  const SizedBox(height: 16),
                  _HeroBanner(
                    isDark: isDark,
                    isTablet: isTablet,
                    onBookTap: () => context.push('/book-appointment'),
                  ),
                  const SizedBox(height: 14),
                  _GlobalSearchBar(
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    subtleText: subtleText,
                    onTap: () => context.push('/search'),
                  ),
                  const SizedBox(height: 22),
                  _SectionHeader(
                    title: 'Quick Actions',
                    actionLabel: 'View All',
                    primaryColor: primaryColor,
                    onActionTap: () => context.push('/quick-actions'),
                  ),
                  const SizedBox(height: 10),
                  _QuickActionsRow(
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    onBookVisit: () => context.push('/book-appointment'),
                    onConsult: () => context.push('/video-consultation'),
                    onRecords: () => context.go('/records'),
                    onMeds: () => context.push('/medications'),
                  ),
                  const SizedBox(height: 24),
                  if (isTablet)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: upcomingSection),
                        const SizedBox(width: 18),
                        Expanded(child: healthOverviewSection),
                      ],
                    )
                  else ...[
                    upcomingSection,
                    const SizedBox(height: 24),
                  ],
                  _SectionHeader(
                    title: 'Specialties',
                    actionLabel: 'See All',
                    primaryColor: primaryColor,
                    onActionTap: () => context.push('/specialties'),
                  ),
                  const SizedBox(height: 10),
                  _SpecialtiesStrip(
                    specialtiesAsync: specialtiesAsync,
                    doctorsAsync: doctorsAsync,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onSelectSpecialty: (specialty) {
                      ref
                          .read(doctorFilterProvider.notifier)
                          .setSpecialty(specialty);
                      context.go('/doctors');
                    },
                    onRetry: () => ref.invalidate(specialtiesProvider),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader(
                    title: 'Recommended Doctors',
                    actionLabel: 'See All',
                    primaryColor: primaryColor,
                    onActionTap: () {
                      ref.read(doctorFilterProvider.notifier).reset();
                      context.go('/doctors');
                    },
                  ),
                  const SizedBox(height: 10),
                  _RecommendedDoctorsStrip(
                    doctorsAsync: doctorsAsync,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onDoctorTap: (doc) => context.push('/doctors/${doc.id}'),
                    onRetry: () => ref.invalidate(popularDoctorsProvider),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader(
                    title: 'Medication Reminders',
                    actionLabel: 'View All',
                    primaryColor: primaryColor,
                    onActionTap: () => context.push('/medications'),
                  ),
                  const SizedBox(height: 10),
                  _MedicationRemindersSection(
                    medsAsync: medsAsync,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onToggleTaken: (id) => ref
                        .read(medicationsControllerProvider.notifier)
                        .toggleTakenToday(id),
                    onViewAll: () => context.push('/medications'),
                    onRetry: () => ref
                        .read(medicationsControllerProvider.notifier)
                        .refresh(),
                  ),
                  if (!isTablet) ...[
                    const SizedBox(height: 24),
                    healthOverviewSection,
                  ],
                  const SizedBox(height: 24),
                  _SectionHeader(
                    title: 'Nearby Facilities',
                    actionLabel: 'See All',
                    primaryColor: primaryColor,
                    onActionTap: () => context.push('/facilities'),
                  ),
                  const SizedBox(height: 10),
                  _FacilitiesStrip(
                    facilitiesAsync: facilitiesAsync,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onTap: (facility) =>
                        context.push('/facilities/${facility.id}'),
                    onRetry: () => ref.invalidate(facilitiesProvider),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader(
                    title: 'Health Tips',
                    actionLabel: 'See All',
                    primaryColor: primaryColor,
                    onActionTap: () => context.push('/articles'),
                  ),
                  const SizedBox(height: 10),
                  _ArticlesList(
                    articlesAsync: articlesAsync,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    surfaceColor: surfaceColor,
                    subtleText: subtleText,
                    onArticleTap: (article) =>
                        context.push('/articles/${article.id}'),
                    onBookmarkTap: (id) => ref
                        .read(healthArticlesControllerProvider.notifier)
                        .toggleBookmark(id),
                    onRetry: () => ref
                        .read(healthArticlesControllerProvider.notifier)
                        .refresh(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Simulated portfolio wellness & healthcare dashboard • No real clinical services',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: subtleText,
                      fontSize: 11,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingSection(
    BuildContext context,
    WidgetRef ref, {
    required AsyncValue<List<Appointment>> appointmentsAsync,
    required Appointment? nextAppointment,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Upcoming Appointment',
          actionLabel: 'View All',
          primaryColor: primaryColor,
          onActionTap: () => context.go('/appointments'),
        ),
        const SizedBox(height: 10),
        appointmentsAsync.when(
          data: (_) => _UpcomingAppointmentCard(
            appointment: nextAppointment,
            isDark: isDark,
            primaryColor: primaryColor,
            borderColor: borderColor,
            surfaceColor: surfaceColor,
            subtleText: subtleText,
            onBookVisit: () => context.push('/book-appointment'),
            onManage: () => context.go('/appointments'),
            onJoinCall: (appt) => context.push(
              '/video-consultation?view=setup&appointmentId=${appt.id}',
            ),
          ),
          loading: () => _SkeletonBox(
            height: 132,
            isDark: isDark,
            borderColor: borderColor,
          ),
          error: (_, _) => _SectionErrorCard(
            message: 'Unable to load appointments.',
            borderColor: borderColor,
            surfaceColor: surfaceColor,
            onRetry: () =>
                ref.read(appointmentsControllerProvider.notifier).refresh(),
          ),
        ),
      ],
    );
  }

  Widget _buildHealthOverviewSection(
    BuildContext context,
    WidgetRef ref, {
    required AsyncValue<List<HealthReading>> readingsAsync,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Health Overview',
          actionLabel: 'View Details',
          primaryColor: primaryColor,
          onActionTap: () => context.push('/health-overview'),
        ),
        const SizedBox(height: 10),
        readingsAsync.when(
          data: (readings) {
            if (readings.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Icon(LucideIcons.activity, size: 28, color: primaryColor),
                    const SizedBox(height: 8),
                    Text(
                      'No health readings yet',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Log your self-reported vitals to track daily wellness patterns.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: subtleText),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => showAddHealthReadingSheet(context, ref),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Health Reading'),
                    ),
                  ],
                ),
              );
            }

            final metrics = <HealthMetricType>[
              HealthMetricType.heartRate,
              HealthMetricType.bloodPressure,
              HealthMetricType.weight,
              HealthMetricType.glucose,
            ];
            final latest = <HealthMetricType, HealthReading>{};
            for (final r in readings) {
              latest.putIfAbsent(r.metricType, () => r);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _HealthMetricTile(
                        type: metrics[0],
                        reading: latest[metrics[0]],
                        isDark: isDark,
                        primaryColor: primaryColor,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        subtleText: subtleText,
                        onTap: () => showAddHealthReadingSheet(
                          context,
                          ref,
                          initialType: metrics[0],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _HealthMetricTile(
                        type: metrics[1],
                        reading: latest[metrics[1]],
                        isDark: isDark,
                        primaryColor: primaryColor,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        subtleText: subtleText,
                        onTap: () => showAddHealthReadingSheet(
                          context,
                          ref,
                          initialType: metrics[1],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _HealthMetricTile(
                        type: metrics[2],
                        reading: latest[metrics[2]],
                        isDark: isDark,
                        primaryColor: primaryColor,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        subtleText: subtleText,
                        onTap: () => showAddHealthReadingSheet(
                          context,
                          ref,
                          initialType: metrics[2],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _HealthMetricTile(
                        type: metrics[3],
                        reading: latest[metrics[3]],
                        isDark: isDark,
                        primaryColor: primaryColor,
                        borderColor: borderColor,
                        surfaceColor: surfaceColor,
                        subtleText: subtleText,
                        onTap: () => showAddHealthReadingSheet(
                          context,
                          ref,
                          initialType: metrics[3],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
          loading: () => _SkeletonBox(
            height: 150,
            isDark: isDark,
            borderColor: borderColor,
          ),
          error: (_, _) => _SectionErrorCard(
            message: 'Unable to load health readings.',
            borderColor: borderColor,
            surfaceColor: surfaceColor,
            onRetry: () =>
                ref.read(healthReadingsControllerProvider.notifier).refresh(),
          ),
        ),
      ],
    );
  }

  static String _initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.initials,
    this.avatarUrl,
    required this.greeting,
    required this.fullName,
    required this.unreadCount,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onProfileTap,
    required this.onNotificationsTap,
  });

  final String initials;
  final String? avatarUrl;
  final String greeting;
  final String fullName;
  final int unreadCount;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        InkWell(
          key: const Key('homeProfileButton'),
          borderRadius: BorderRadius.circular(24),
          onTap: onProfileTap,
          child: PatientAvatar(
            radius: 21,
            avatarUrl: avatarUrl,
            fallbackInitials: initials,
            backgroundColor:
                isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
            foregroundColor: primaryColor,
            initialsStyle: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                key: const Key('homeGreetingText'),
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              Text(
                fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        InkWell(
          key: const Key('homeNotificationsButton'),
          borderRadius: BorderRadius.circular(14),
          onTap: onNotificationsTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text('$unreadCount'),
                child: const Icon(LucideIcons.bell, size: 20),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3A280A) : AppColors.warningBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            size: 16,
            color: isDark ? AppColors.warning : AppColors.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "You're offline. Showing cached dashboard data.",
              style: TextStyle(
                color: isDark ? AppColors.warning : AppColors.warningText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.isDark,
    required this.isTablet,
    required this.onBookTap,
  });

  final bool isDark;
  final bool isTablet;
  final VoidCallback onBookTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0E4D47), Color(0xFF0A3330)]
              : const [AppColors.primary, Color(0xFF0F6B60)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'HEALTHCARE CLOSER TO YOU',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your health, cared for.',
                  style: textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Book trusted specialists, consult online, and manage your health records.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: onBookTap,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Book Appointment',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.arrow_forward_rounded, size: 17),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isTablet) ...[
            const SizedBox(width: 16),
            Container(
              width: 132,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                children: [
                  Icon(LucideIcons.heartPulse, size: 36, color: Colors.white),
                  SizedBox(height: 8),
                  Text(
                    '24/7 Care Access',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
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

class _GlobalSearchBar extends StatelessWidget {
  const _GlobalSearchBar({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTap,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('homeSearchBar'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.search, size: 18, color: subtleText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Search doctors, specialties, facilities...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: subtleText),
              ),
            ),
            Icon(LucideIcons.slidersHorizontal, size: 17, color: subtleText),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.primaryColor,
    required this.onActionTap,
  });

  final String title;
  final String actionLabel;
  final Color primaryColor;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        TextButton(
          onPressed: onActionTap,
          child: Text(
            actionLabel,
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.onBookVisit,
    required this.onConsult,
    required this.onRecords,
    required this.onMeds,
  });

  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final VoidCallback onBookVisit;
  final VoidCallback onConsult;
  final VoidCallback onRecords;
  final VoidCallback onMeds;

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('Book Visit', LucideIcons.calendarPlus, onBookVisit),
      ('Consult', LucideIcons.video, onConsult),
      ('Records', LucideIcons.fileText, onRecords),
      ('Meds', LucideIcons.pill, onMeds),
    ];

    return Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: actions[i].$3,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: isDark
                          ? const Color(0xFF0E3E3A)
                          : AppColors.primaryContainer,
                      child: Icon(
                        actions[i].$2,
                        size: 18,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      actions[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _UpcomingAppointmentCard extends StatelessWidget {
  const _UpcomingAppointmentCard({
    required this.appointment,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onBookVisit,
    required this.onManage,
    required this.onJoinCall,
  });

  final Appointment? appointment;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onBookVisit;
  final VoidCallback onManage;
  final ValueChanged<Appointment> onJoinCall;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (appointment == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Icon(LucideIcons.calendar, size: 28, color: primaryColor),
            const SizedBox(height: 8),
            Text(
              'No upcoming appointments',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Find the right specialist and schedule your next visit.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onBookVisit,
                child: const Text('Book Appointment'),
              ),
            ),
          ],
        ),
      );
    }

    final appt = appointment!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: isDark
                    ? const Color(0xFF0E3E3A)
                    : AppColors.primaryContainer,
                child: Icon(
                  LucideIcons.stethoscope,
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
                      appt.doctorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      appt.doctorSpecialty,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  appt.visitType.label,
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBackground : AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.clock, size: 15, color: primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    DateFormatters.dateTime(appt.scheduledAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (appt.canJoinConsultation) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => onJoinCall(appt),
                    icon: const Icon(LucideIcons.video, size: 16),
                    label: const Text(
                      'Join Video',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: onManage,
                  child: const Text(
                    'Manage',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _SpecialtiesStrip extends StatelessWidget {
  const _SpecialtiesStrip({
    required this.specialtiesAsync,
    required this.doctorsAsync,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onSelectSpecialty,
    required this.onRetry,
  });

  final AsyncValue<List<String>> specialtiesAsync;
  final AsyncValue<List<Doctor>> doctorsAsync;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final ValueChanged<String> onSelectSpecialty;
  final VoidCallback onRetry;

  IconData _iconFor(String specialty) {
    return switch (specialty) {
      'Cardiology' => LucideIcons.heartPulse,
      'Dermatology' => LucideIcons.sparkles,
      'Neurology' => LucideIcons.brain,
      'Pediatrics' => LucideIcons.baby,
      'Orthopedics' => LucideIcons.bone,
      _ => LucideIcons.stethoscope,
    };
  }

  @override
  Widget build(BuildContext context) {
    return specialtiesAsync.when(
      data: (specialties) {
        final items = specialties.where((s) => s != 'All').toList();
        final docs = doctorsAsync.value ?? [];
        return SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final specialty = items[index];
              final count =
                  docs.where((d) => d.specialty == specialty).length;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onSelectSpecialty(specialty),
                child: Container(
                  width: 122,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                        child: Icon(
                          _iconFor(specialty),
                          size: 16,
                          color: primaryColor,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        specialty,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '$count ${count == 1 ? 'doctor' : 'doctors'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 11, color: subtleText),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => _SkeletonBox(
        height: 112,
        isDark: isDark,
        borderColor: borderColor,
      ),
      error: (_, _) => _SectionErrorCard(
        message: 'Unable to load specialties.',
        borderColor: borderColor,
        surfaceColor: surfaceColor,
        onRetry: onRetry,
      ),
    );
  }
}

class _RecommendedDoctorsStrip extends StatelessWidget {
  const _RecommendedDoctorsStrip({
    required this.doctorsAsync,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onDoctorTap,
    required this.onRetry,
  });

  final AsyncValue<List<Doctor>> doctorsAsync;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final ValueChanged<Doctor> onDoctorTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return doctorsAsync.when(
      data: (doctors) {
        if (doctors.isEmpty) {
          return _SectionEmptyBox(
            message: 'No recommended doctors available right now.',
            borderColor: borderColor,
            surfaceColor: surfaceColor,
          );
        }
        return SizedBox(
          height: 174,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: doctors.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final doc = doctors[index];
              return SizedBox(
                width: 224,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onDoctorTap(doc),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor:
                                  Color(doc.accentHex).withValues(alpha: 0.14),
                              child: Text(
                                doc.initials,
                                style: TextStyle(
                                  color: Color(doc.accentHex),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              doc.rating.toStringAsFixed(1),
                              style: textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          doc.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${doc.specialty} • ${doc.experienceYears} yrs exp',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormatters.currency(doc.consultationFee),
                              style: textTheme.labelLarge?.copyWith(
                                color: primaryColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF143524)
                                    : AppColors.successBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                doc.availableSlots.isNotEmpty
                                    ? 'Available'
                                    : 'Waitlist',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.success
                                      : AppColors.successText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => _SkeletonBox(
        height: 174,
        isDark: isDark,
        borderColor: borderColor,
      ),
      error: (_, _) => _SectionErrorCard(
        message: 'Unable to load recommended doctors.',
        borderColor: borderColor,
        surfaceColor: surfaceColor,
        onRetry: onRetry,
      ),
    );
  }
}

class _MedicationRemindersSection extends StatelessWidget {
  const _MedicationRemindersSection({
    required this.medsAsync,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onToggleTaken,
    required this.onViewAll,
    required this.onRetry,
  });

  final AsyncValue<List<MedicationSchedule>> medsAsync;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final ValueChanged<String> onToggleTaken;
  final VoidCallback onViewAll;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return medsAsync.when(
      data: (meds) {
        if (meds.isEmpty) {
          return _SectionEmptyBox(
            message: 'No medication reminders scheduled.',
            borderColor: borderColor,
            surfaceColor: surfaceColor,
          );
        }
        final top = meds.take(2).toList();
        return Column(
          children: [
            for (var i = 0; i < top.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: isDark
                          ? const Color(0xFF0E3E3A)
                          : AppColors.primaryContainer,
                      child: Icon(
                        LucideIcons.pill,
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
                            '${top[i].medicationName} (${top[i].dosage})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${top[i].timeSlot.label} • ${top[i].scheduledTimeLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => onToggleTaken(top[i].id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: top[i].takenToday
                              ? (isDark
                                  ? const Color(0xFF143524)
                                  : AppColors.successBg)
                              : (isDark
                                  ? const Color(0xFF3A280A)
                                  : AppColors.warningBg),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          top[i].takenToday ? 'Taken' : 'Due',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: top[i].takenToday
                                ? (isDark
                                    ? AppColors.success
                                    : AppColors.successText)
                                : (isDark
                                    ? AppColors.warning
                                    : AppColors.warningText),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
      loading: () => _SkeletonBox(
        height: 110,
        isDark: isDark,
        borderColor: borderColor,
      ),
      error: (_, _) => _SectionErrorCard(
        message: 'Unable to load medication reminders.',
        borderColor: borderColor,
        surfaceColor: surfaceColor,
        onRetry: onRetry,
      ),
    );
  }
}

class _HealthMetricTile extends StatelessWidget {
  const _HealthMetricTile({
    required this.type,
    required this.reading,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onTap,
  });

  final HealthMetricType type;
  final HealthReading? reading;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onTap;

  IconData get _icon => switch (type) {
        HealthMetricType.heartRate => LucideIcons.heartPulse,
        HealthMetricType.bloodPressure => LucideIcons.activity,
        HealthMetricType.weight => LucideIcons.scale,
        HealthMetricType.glucose => LucideIcons.droplets,
        HealthMetricType.bloodOxygen => LucideIcons.wind,
        HealthMetricType.temperature => LucideIcons.thermometer,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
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
                Icon(_icon, size: 17, color: primaryColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: subtleText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              reading != null
                  ? '${reading!.formattedValue} ${reading!.unit}'
                  : '-- ${type.defaultUnit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              reading != null ? 'Self-reported' : 'Tap to log',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: subtleText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilitiesStrip extends StatelessWidget {
  const _FacilitiesStrip({
    required this.facilitiesAsync,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onTap,
    required this.onRetry,
  });

  final AsyncValue<List<HealthcareFacility>> facilitiesAsync;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final ValueChanged<HealthcareFacility> onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return facilitiesAsync.when(
      data: (facilities) {
        if (facilities.isEmpty) {
          return _SectionEmptyBox(
            message: 'No facilities listed in this demo region.',
            borderColor: borderColor,
            surfaceColor: surfaceColor,
          );
        }
        return SizedBox(
          height: 146,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: facilities.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final facility = facilities[index];
              return SizedBox(
                width: 248,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onTap(facility),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0E3E3A)
                                      : AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  facility.category.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${facility.distanceKm} km',
                              style: textTheme.labelSmall?.copyWith(
                                color: subtleText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          facility.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${facility.city} • Simulated Demo',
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
                ),
              );
            },
          ),
        );
      },
      loading: () => _SkeletonBox(
        height: 146,
        isDark: isDark,
        borderColor: borderColor,
      ),
      error: (_, _) => _SectionErrorCard(
        message: 'Unable to load nearby facilities.',
        borderColor: borderColor,
        surfaceColor: surfaceColor,
        onRetry: onRetry,
      ),
    );
  }
}

class _ArticlesList extends StatelessWidget {
  const _ArticlesList({
    required this.articlesAsync,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onArticleTap,
    required this.onBookmarkTap,
    required this.onRetry,
  });

  final AsyncValue<List<HealthArticle>> articlesAsync;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final ValueChanged<HealthArticle> onArticleTap;
  final ValueChanged<String> onBookmarkTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return articlesAsync.when(
      data: (articles) {
        if (articles.isEmpty) {
          return _SectionEmptyBox(
            message: 'No health tips available right now.',
            borderColor: borderColor,
            surfaceColor: surfaceColor,
          );
        }
        return Column(
          children: [
            for (var i = 0; i < articles.length && i < 2; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onArticleTap(articles[i]),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3E3A)
                              : AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          LucideIcons.bookOpen,
                          size: 20,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${articles[i].category} • ${articles[i].readingTimeMinutes} min read',
                              style: textTheme.labelSmall?.copyWith(
                                color: primaryColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              articles[i].title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: articles[i].isBookmarked
                            ? 'Remove bookmark'
                            : 'Save article',
                        onPressed: () => onBookmarkTap(articles[i].id),
                        icon: Icon(
                          articles[i].isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: primaryColor,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
      loading: () => _SkeletonBox(
        height: 140,
        isDark: isDark,
        borderColor: borderColor,
      ),
      error: (_, _) => _SectionErrorCard(
        message: 'Unable to load health tips.',
        borderColor: borderColor,
        surfaceColor: surfaceColor,
        onRetry: onRetry,
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  const _SkeletonBox({
    required this.height,
    required this.isDark,
    required this.borderColor,
  });

  final double height;
  final bool isDark;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _SectionErrorCard extends StatelessWidget {
  const _SectionErrorCard({
    required this.message,
    required this.borderColor,
    required this.surfaceColor,
    required this.onRetry,
  });

  final String message;
  final Color borderColor;
  final Color surfaceColor;
  final VoidCallback onRetry;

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
          const Icon(Icons.error_outline_rounded, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _SectionEmptyBox extends StatelessWidget {
  const _SectionEmptyBox({
    required this.message,
    required this.borderColor,
    required this.surfaceColor,
  });

  final String message;
  final Color borderColor;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}
