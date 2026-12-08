import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

final appointmentsControllerProvider =
    AsyncNotifierProvider<AppointmentsController, List<Appointment>>(
  AppointmentsController.new,
  retry: (_, _) => null,
);

class AppointmentsController extends AsyncNotifier<List<Appointment>> {
  @override
  Future<List<Appointment>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref.read(appointmentRepositoryProvider).fetchAppointments(patient.id);
  }

  Future<Appointment> bookAppointment({
    required String doctorId,
    required DateTime scheduledAt,
    required VisitType visitType,
    required String reason,
  }) async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      throw const AppException(
        'Please sign in to book an appointment.',
        type: AppErrorType.unauthorized,
      );
    }

    final created = await ref.read(appointmentRepositoryProvider).bookAppointment(
          patientId: patient.id,
          doctorId: doctorId,
          scheduledAt: scheduledAt,
          visitType: visitType,
          reason: reason,
        );

    ref.invalidate(doctorsProvider);
    ref.invalidate(doctorDetailProvider(doctorId));
    await refresh();
    return created;
  }

  Future<Appointment> rescheduleAppointment({
    required String appointmentId,
    required String doctorId,
    required DateTime newScheduledAt,
  }) async {
    final updated = await ref
        .read(appointmentRepositoryProvider)
        .rescheduleAppointment(
          appointmentId: appointmentId,
          newScheduledAt: newScheduledAt,
        );

    ref.invalidate(doctorsProvider);
    ref.invalidate(doctorDetailProvider(doctorId));
    await refresh();
    return updated;
  }

  Future<Appointment> cancelAppointment({
    required String appointmentId,
    required String doctorId,
  }) async {
    final cancelled = await ref
        .read(appointmentRepositoryProvider)
        .cancelAppointment(appointmentId);

    ref.invalidate(doctorsProvider);
    ref.invalidate(doctorDetailProvider(doctorId));
    await refresh();
    return cancelled;
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(appointmentRepositoryProvider).fetchAppointments(patient.id),
    );
  }
}
