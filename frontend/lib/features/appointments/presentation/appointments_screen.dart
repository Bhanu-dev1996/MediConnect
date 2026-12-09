import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

enum _AppointmentTab { upcoming, completed, cancelled }

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  _AppointmentTab _selectedTab = _AppointmentTab.upcoming;

  Future<void> _confirmCancel(Appointment appt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Appointment?'),
        content: Text(
          'Cancel your ${appt.visitType.label.toLowerCase()} with ${appt.doctorName} on ${DateFormatters.dateTime(appt.scheduledAt)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel Visit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(appointmentsControllerProvider.notifier).cancelAppointment(
            appointmentId: appt.id,
            doctorId: appt.doctorId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Appointment cancelled.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _showRescheduleSheet(Appointment appt) async {
    final doctor =
        await ref.read(doctorDetailProvider(appt.doctorId).future);
    if (!mounted) return;

    if (doctor == null || doctor.availableSlots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No other slots available right now.')),
      );
      return;
    }

    final chosenSlot = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reschedule with ${appt.doctorName}',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final slot in doctor.availableSlots)
                  ActionChip(
                    avatar: const Icon(Icons.schedule_rounded, size: 16),
                    label: Text(DateFormatters.dateTime(slot)),
                    onPressed: () => Navigator.of(ctx).pop(slot),
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    if (chosenSlot == null || !mounted) return;
    try {
      await ref
          .read(appointmentsControllerProvider.notifier)
          .rescheduleAppointment(
            appointmentId: appt.id,
            doctorId: appt.doctorId,
            newScheduledAt: chosenSlot,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Rescheduled to ${DateFormatters.dateTime(chosenSlot)}',
            ),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showCheckInQrSheet(Appointment appt) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Clinic Check-In Pass',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              '${appt.doctorName} • ${DateFormatters.dateTime(appt.scheduledAt)}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: 'mediconnect://checkin/${appt.id}',
                size: 168,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Ref: ${appt.id}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apptsAsync = ref.watch(appointmentsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_AppointmentTab>(
                segments: const [
                  ButtonSegment(
                    value: _AppointmentTab.upcoming,
                    label: Text('Upcoming'),
                  ),
                  ButtonSegment(
                    value: _AppointmentTab.completed,
                    label: Text('Completed'),
                  ),
                  ButtonSegment(
                    value: _AppointmentTab.cancelled,
                    label: Text('Cancelled'),
                  ),
                ],
                selected: {_selectedTab},
                onSelectionChanged: (sel) {
                  setState(() => _selectedTab = sel.first);
                },
              ),
            ),
          ),
          Expanded(
            child: AsyncValueView<List<Appointment>>(
              value: apptsAsync,
              loadingLabel: 'Loading appointments...',
              onRetry: () =>
                  ref.read(appointmentsControllerProvider.notifier).refresh(),
              builder: (appointments) {
                final filtered = appointments.where((a) {
                  return switch (_selectedTab) {
                    _AppointmentTab.upcoming => a.isUpcoming,
                    _AppointmentTab.completed =>
                      a.status == AppointmentStatus.completed,
                    _AppointmentTab.cancelled =>
                      a.status == AppointmentStatus.cancelled,
                  };
                }).toList();

                if (filtered.isEmpty) {
                  final title = switch (_selectedTab) {
                    _AppointmentTab.upcoming => 'No upcoming appointments',
                    _AppointmentTab.completed => 'No completed appointments',
                    _AppointmentTab.cancelled => 'No cancelled appointments',
                  };
                  return EmptyStateView(
                    icon: Icons.calendar_today_outlined,
                    title: title,
                    message: _selectedTab == _AppointmentTab.upcoming
                        ? 'Search for a specialist to schedule your next consultation.'
                        : 'Appointments in this status will appear here.',
                    actionLabel: _selectedTab == _AppointmentTab.upcoming
                        ? 'Find a Doctor'
                        : null,
                    onAction: _selectedTab == _AppointmentTab.upcoming
                        ? () => context.go('/doctors')
                        : null,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final appt = filtered[index];
                    return _AppointmentCard(
                      appointment: appt,
                      onJoinCall: () => context.push(
                        '/video-consultation?view=setup&appointmentId=${appt.id}',
                      ),
                      onShowQr: () => _showCheckInQrSheet(appt),
                      onReschedule: () => _showRescheduleSheet(appt),
                      onCancel: () => _confirmCancel(appt),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.onJoinCall,
    required this.onShowQr,
    required this.onReschedule,
    required this.onCancel,
  });

  final Appointment appointment;
  final VoidCallback onJoinCall;
  final VoidCallback onShowQr;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tone = switch (appointment.status) {
      AppointmentStatus.confirmed => BadgeTone.success,
      AppointmentStatus.inProgress => BadgeTone.info,
      AppointmentStatus.completed => BadgeTone.neutral,
      AppointmentStatus.cancelled => BadgeTone.error,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.doctorName,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        appointment.doctorSpecialty,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(label: appointment.status.label, tone: tone),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  appointment.visitType == VisitType.video
                      ? Icons.videocam_outlined
                      : Icons.local_hospital_outlined,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${appointment.visitType.label} • ${DateFormatters.dateTime(appointment.scheduledAt)}',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Reason: ${appointment.reason}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (appointment.status == AppointmentStatus.confirmed) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (appointment.canJoinConsultation)
                    FilledButton.icon(
                      onPressed: onJoinCall,
                      icon: const Icon(Icons.video_call_rounded, size: 18),
                      label: const Text('Join Call'),
                    ),
                  OutlinedButton.icon(
                    key: Key('qrPassButton_${appointment.id}'),
                    onPressed: onShowQr,
                    icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                    label: const Text('Check-In QR'),
                  ),
                  OutlinedButton(
                    onPressed: onReschedule,
                    child: const Text('Reschedule'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    onPressed: onCancel,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
