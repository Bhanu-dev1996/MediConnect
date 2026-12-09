import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

class DoctorDetailScreen extends ConsumerWidget {
  const DoctorDetailScreen({
    super.key,
    required this.doctorId,
  });

  final String doctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final doctorAsync = ref.watch(doctorDetailProvider(doctorId));
    final relatedDoctors = (ref.watch(popularDoctorsProvider).value ?? [])
        .where((d) => d.id != doctorId)
        .take(3)
        .toList();
    final isSaved = ref.watch(savedDoctorIdsProvider).contains(doctorId);

    return Scaffold(
      body: SafeArea(
        child: AsyncValueView<Doctor?>(
          value: doctorAsync,
          onRetry: () => ref.invalidate(doctorDetailProvider(doctorId)),
          builder: (doctor) {
            if (doctor == null) {
              return EmptyStateView(
                icon: Icons.person_off_outlined,
                title: 'Doctor not found',
                message: 'This profile may no longer be available.',
                actionLabel: 'Back to Doctors',
                onAction: () => context.go('/doctors'),
              );
            }

            final nextSlot = doctor.availableSlots.isNotEmpty
                ? doctor.availableSlots.first
                : null;

            return Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/doctors');
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 18),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Doctor Profile',
                          textAlign: TextAlign.center,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('doctorProfileBookmarkButton'),
                        onTap: () {
                          final wasSaved = isSaved;
                          ref
                              .read(savedDoctorIdsProvider.notifier)
                              .toggleSaved(doctor.id);
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                wasSaved
                                    ? 'Removed from Saved Doctors'
                                    : 'Saved to Saved Doctors',
                              ),
                              action: SnackBarAction(
                                label: 'View Saved',
                                onPressed: () => context.push('/doctors/saved'),
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isSaved
                                ? (isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer)
                                : surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSaved ? primaryColor : borderColor,
                            ),
                          ),
                          child: Icon(
                            isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            size: 18,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      // Hero Doctor Card
                      Container(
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Color(doctor.accentHex)
                                      .withValues(alpha: 0.14),
                                  child: Text(
                                    doctor.initials,
                                    style: TextStyle(
                                      color: Color(doctor.accentHex),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF0E3E3A)
                                              : AppColors.primaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Featured Doctor',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: primaryColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        doctor.fullName,
                                        style: textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${doctor.specialty} • ${doctor.experienceYears} yrs exp',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: primaryColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '★ ${doctor.rating.toStringAsFixed(1)} (${doctor.reviewCount} reviews)',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _FeeBox(
                                    label: 'In-Person Fee',
                                    value: DateFormatters.currency(
                                      doctor.consultationFee,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _FeeBox(
                                    label: 'Video Fee',
                                    value: doctor.supportsTelehealth
                                        ? DateFormatters.currency(
                                            doctor.consultationFee,
                                          )
                                        : 'N/A',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Next Available Slot Strip
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3E3A)
                              : AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF1D625B)
                                : const Color(0xFFB7E8E5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.calendarCheck,
                              size: 18,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Next Available Slot',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: primaryColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    nextSlot != null
                                        ? DateFormatters.dateTime(nextSlot)
                                        : 'No upcoming slots',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              key: const Key('doctorProfileSeeAllSlotsButton'),
                              onPressed: () => context.push(
                                '/doctors/${doctor.id}/availability',
                              ),
                              child: Text(
                                'See All',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // About the Doctor
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'About the Doctor',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              doctor.bio,
                              style: textTheme.bodyMedium?.copyWith(
                                color: subtleText,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Available Facilities
                      InkWell(
                        onTap: () =>
                            context.push('/doctors/${doctor.id}/availability'),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Available Facilities',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Icon(
                                    LucideIcons.mapPin,
                                    size: 18,
                                    color: primaryColor,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          doctor.clinicName,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          doctor.clinicAddress,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: subtleText,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Areas of Expertise & Languages
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Areas of Expertise',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Chip(label: Text(doctor.specialty)),
                                for (final cred in doctor.credentials)
                                  Chip(label: Text(cred)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Languages Spoken: ${doctor.languages.join(', ')}',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Consultation Options
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Consultation Options',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => context.push(
                                      '/doctors/${doctor.id}/availability',
                                    ),
                                    child: const _ConsultOptionBox(
                                      icon: LucideIcons.building2,
                                      label: 'In-Person',
                                      caption: 'Clinic exam',
                                      enabled: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: doctor.supportsTelehealth
                                        ? () => context.push(
                                              '/doctors/${doctor.id}/availability',
                                            )
                                        : null,
                                    child: _ConsultOptionBox(
                                      icon: LucideIcons.video,
                                      label: 'Video Visit',
                                      caption: doctor.supportsTelehealth
                                          ? 'Remote room'
                                          : 'Unavailable',
                                      enabled: doctor.supportsTelehealth,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (doctor.reviews.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Patient Reviews (${doctor.reviewCount})',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (var i = 0; i < doctor.reviews.length; i++) ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        doctor.reviews[i].patientName,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 16,
                                      color: Color(0xFFD97706),
                                    ),
                                    Text(
                                      doctor.reviews[i].rating
                                          .toStringAsFixed(1),
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      doctor.reviews[i].dateLabel,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: subtleText,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  doctor.reviews[i].comment,
                                  style: textTheme.bodyMedium,
                                ),
                                if (i < doctor.reviews.length - 1)
                                  const Divider(height: 18),
                              ],
                            ],
                          ),
                        ),
                      ],

                      if (relatedDoctors.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Related Doctors',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final rel in relatedDoctors)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => context.push('/doctors/${rel.id}'),
                              child: DoctorMiniSummaryCard(
                                doctor: rel,
                                caption: '',
                                trailing: TextButton(
                                  onPressed: () =>
                                      context.push('/doctors/${rel.id}'),
                                  child: Text(
                                    'View',
                                    style: TextStyle(color: primaryColor),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),

                BookingPinnedBottomBar(
                  child: FilledButton.icon(
                    key: const Key('bookAppointmentCta'),
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                    ),
                    onPressed: doctor.availableSlots.isEmpty
                        ? null
                        : () => context.push('/doctors/${doctor.id}/book'),
                    icon: const Icon(Icons.calendar_today_rounded, size: 17),
                    label: Text(
                      doctor.availableSlots.isEmpty
                          ? 'No Slots Available'
                          : 'Book Appointment →',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FeeBox extends StatelessWidget {
  const _FeeBox({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceAlt : AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.labelSmall?.copyWith(color: subtleText)),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _ConsultOptionBox extends StatelessWidget {
  const _ConsultOptionBox({
    required this.icon,
    required this.label,
    required this.caption,
    required this.enabled,
  });

  final IconData icon;
  final String label;
  final String caption;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Opacity(
      opacity: enabled ? 1.0 : 0.5,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: enabled ? primaryColor : subtleText),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    caption,
                    style: textTheme.labelSmall?.copyWith(color: subtleText),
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
