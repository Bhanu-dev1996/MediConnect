import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

class DoctorDetailScreen extends ConsumerWidget {
  const DoctorDetailScreen({
    super.key,
    required this.doctorId,
  });

  final String doctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctorAsync = ref.watch(doctorDetailProvider(doctorId));
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Doctor Profile')),
      body: AsyncValueView<Doctor?>(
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

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Color(doctor.accentHex)
                                      .withValues(alpha: 0.14),
                                  child: Text(
                                    doctor.initials,
                                    style: TextStyle(
                                      color: Color(doctor.accentHex),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        doctor.fullName,
                                        style: textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        doctor.specialty,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${doctor.rating} (${doctor.reviewCount} reviews) • ${doctor.experienceYears} yrs experience',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                StatusBadge(
                                  label:
                                      'Fee: ${DateFormatters.currency(doctor.consultationFee)}',
                                  tone: BadgeTone.info,
                                ),
                                StatusBadge(
                                  label: doctor.supportsTelehealth
                                      ? 'Telehealth Enabled'
                                      : 'In-Person Only',
                                  tone: doctor.supportsTelehealth
                                      ? BadgeTone.success
                                      : BadgeTone.neutral,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'About',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(doctor.bio, style: textTheme.bodyMedium),
                            const SizedBox(height: 14),
                            Text(
                              'Credentials',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final cred in doctor.credentials)
                                  Chip(label: Text(cred)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Clinic & Languages',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${doctor.clinicName}\n${doctor.clinicAddress}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Languages: ${doctor.languages.join(', ')}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Available Slots',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (doctor.availableSlots.isEmpty)
                              Text(
                                'No upcoming slots currently available.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final slot in doctor.availableSlots)
                                    Chip(
                                      avatar: const Icon(
                                        Icons.schedule_rounded,
                                        size: 16,
                                      ),
                                      label: Text(DateFormatters.dateTime(slot)),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (doctor.reviews.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Patient Reviews (${doctor.reviewCount})',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (var i = 0; i < doctor.reviews.length; i++) ...[
                                Row(
                                  children: [
                                    Text(
                                      doctor.reviews[i].patientName,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 16,
                                      color: Color(0xFFD97706),
                                    ),
                                    Text(
                                      doctor.reviews[i].rating.toStringAsFixed(1),
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      doctor.reviews[i].dateLabel,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: AppColors.textSecondary,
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
                      ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('bookAppointmentCta'),
                      onPressed: doctor.availableSlots.isEmpty
                          ? null
                          : () => context.push('/doctors/${doctor.id}/book'),
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(
                        doctor.availableSlots.isEmpty
                            ? 'No Slots Available'
                            : 'Book Appointment',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
