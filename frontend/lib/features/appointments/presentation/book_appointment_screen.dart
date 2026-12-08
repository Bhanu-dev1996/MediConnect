import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/payments/controllers/payments_controller.dart';

class BookAppointmentScreen extends ConsumerStatefulWidget {
  const BookAppointmentScreen({
    super.key,
    required this.doctorId,
  });

  final String doctorId;

  @override
  ConsumerState<BookAppointmentScreen> createState() =>
      _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends ConsumerState<BookAppointmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  VisitType _visitType = VisitType.video;
  PaymentMethod _paymentMethod = PaymentMethod.card;
  DateTime? _selectedSlot;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submitBooking(Doctor doctor) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final slot = _selectedSlot ??
        (doctor.availableSlots.isNotEmpty ? doctor.availableSlots.first : null);
    if (slot == null) return;

    final effectiveVisitType =
        doctor.supportsTelehealth ? _visitType : VisitType.inPerson;

    setState(() => _isSubmitting = true);
    try {
      final created = await ref
          .read(appointmentsControllerProvider.notifier)
          .bookAppointment(
            doctorId: doctor.id,
            scheduledAt: slot,
            visitType: effectiveVisitType,
            reason: _reasonController.text,
          );
      await ref.read(paymentsControllerProvider.notifier).processCheckout(
            appointmentId: created.id,
            title: '${doctor.specialty} (${effectiveVisitType.label})',
            doctorName: doctor.fullName,
            amount: doctor.consultationFee,
            method: _paymentMethod,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Booked ${doctor.fullName} for ${DateFormatters.dateTime(slot)} (Invoice issued)',
          ),
        ),
      );
      context.go('/appointments');
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctorAsync = ref.watch(doctorDetailProvider(widget.doctorId));
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Book Appointment')),
      body: SafeArea(
        top: false,
        child: AsyncValueView<Doctor?>(
        value: doctorAsync,
        onRetry: () => ref.invalidate(doctorDetailProvider(widget.doctorId)),
        builder: (doctor) {
          if (doctor == null) {
            return EmptyStateView(
              icon: Icons.person_off_outlined,
              title: 'Doctor not found',
              message: 'Cannot create a booking for this profile.',
              actionLabel: 'Back to Doctors',
              onAction: () => context.go('/doctors'),
            );
          }

          if (doctor.availableSlots.isEmpty) {
            return EmptyStateView(
              icon: Icons.event_busy_outlined,
              title: 'No open slots',
              message:
                  '${doctor.fullName} currently has no available times. Please pick another doctor.',
              actionLabel: 'Browse Doctors',
              onAction: () => context.go('/doctors'),
            );
          }

          final effectiveVisitType =
              doctor.supportsTelehealth ? _visitType : VisitType.inPerson;
          final effectiveSlot = _selectedSlot != null &&
                  doctor.availableSlots
                      .any((s) => s.isAtSameMomentAs(_selectedSlot!))
              ? _selectedSlot!
              : doctor.availableSlots.first;

          return Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                Color(doctor.accentHex).withValues(alpha: 0.14),
                            child: Text(
                              doctor.initials,
                              style: TextStyle(
                                color: Color(doctor.accentHex),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  doctor.fullName,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${doctor.specialty} • ${doctor.clinicName}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            DateFormatters.currency(doctor.consultationFee),
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Visit Type',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<VisitType>(
                    segments: [
                      ButtonSegment(
                        value: VisitType.video,
                        enabled: doctor.supportsTelehealth,
                        icon: const Icon(Icons.videocam_outlined),
                        label: const Text('Video'),
                      ),
                      const ButtonSegment(
                        value: VisitType.inPerson,
                        icon: Icon(Icons.local_hospital_outlined),
                        label: Text('In-Person'),
                      ),
                    ],
                    selected: {effectiveVisitType},
                    onSelectionChanged: (selected) {
                      setState(() => _visitType = selected.first);
                    },
                  ),
                  if (!doctor.supportsTelehealth) ...[
                    const SizedBox(height: 6),
                    Text(
                      'This specialist only offers in-person appointments.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'Select Time Slot',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slot in doctor.availableSlots)
                        ChoiceChip(
                          label: Text(DateFormatters.dateTime(slot)),
                          selected: slot.isAtSameMomentAs(effectiveSlot),
                          onSelected: (_) =>
                              setState(() => _selectedSlot = slot),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    key: const Key('bookingReasonField'),
                    controller: _reasonController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Reason for visit',
                      hintText: 'Briefly describe your symptoms or question...',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) {
                      if ((value?.trim().length ?? 0) < 5) {
                        return 'Please enter at least 5 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Simulated Payment Method',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final method in PaymentMethod.values)
                        ChoiceChip(
                          label: Text(method.label),
                          selected: _paymentMethod == method,
                          onSelected: (_) =>
                              setState(() => _paymentMethod = method),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Consultation Fee'),
                              Text(
                                DateFormatters.currency(doctor.consultationFee),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Simulated checkout (${_paymentMethod.label}) — no real charge is made.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('confirmBookingButton'),
                    onPressed:
                        _isSubmitting ? null : () => _submitBooking(doctor),
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Confirm & Pay ${DateFormatters.currency(doctor.consultationFee)}',
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      ),
    );
  }
}
