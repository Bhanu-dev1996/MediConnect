import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/appointment_repository.dart';
import 'package:mediconnect/domain/models/appointment.dart';

class MockAppointmentRepository implements AppointmentRepository {
  MockAppointmentRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 180),
    this.shouldThrowError = false,
  });

  final MockDataStore _store;
  final Duration delay;
  bool shouldThrowError;
  int _nextId = 100;

  @override
  Future<List<Appointment>> fetchAppointments(String patientId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (shouldThrowError) {
      throw const AppException(
        'Could not load appointments. Please retry.',
        type: AppErrorType.network,
      );
    }
    final list = _store.appointments
        .where((a) => a.patientId == patientId)
        .toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  @override
  Future<Appointment> bookAppointment({
    required String patientId,
    required String doctorId,
    required DateTime scheduledAt,
    required VisitType visitType,
    required String reason,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final trimmedReason = reason.trim();
    if (trimmedReason.length < 5) {
      throw const AppException(
        'Please describe your reason for the visit (at least 5 characters).',
        type: AppErrorType.validation,
      );
    }

    final doctorIndex = _store.doctors.indexWhere((d) => d.id == doctorId);
    if (doctorIndex == -1) {
      throw const AppException('Doctor not found.', type: AppErrorType.notFound);
    }
    final doctor = _store.doctors[doctorIndex];

    if (visitType == VisitType.video && !doctor.supportsTelehealth) {
      throw const AppException(
        'This doctor only accepts in-person visits.',
        type: AppErrorType.validation,
      );
    }

    final slotTaken = _store.appointments.any(
      (a) =>
          a.doctorId == doctorId &&
          a.isUpcoming &&
          a.scheduledAt.isAtSameMomentAs(scheduledAt),
    );
    final slotAvailable =
        doctor.availableSlots.any((s) => s.isAtSameMomentAs(scheduledAt));

    if (slotTaken || !slotAvailable) {
      throw const AppException(
        'That time slot is no longer available. Please pick another time.',
        type: AppErrorType.conflict,
      );
    }

    final updatedSlots = doctor.availableSlots
        .where((s) => !s.isAtSameMomentAs(scheduledAt))
        .toList();
    _store.doctors[doctorIndex] = doctor.copyWith(availableSlots: updatedSlots);

    final created = Appointment(
      id: 'appt-${_nextId++}',
      patientId: patientId,
      doctorId: doctor.id,
      doctorName: doctor.fullName,
      doctorSpecialty: doctor.specialty,
      scheduledAt: scheduledAt,
      visitType: visitType,
      status: AppointmentStatus.confirmed,
      reason: trimmedReason,
      feeAmount: doctor.consultationFee,
    );
    _store.appointments.add(created);
    return created;
  }

  @override
  Future<Appointment> rescheduleAppointment({
    required String appointmentId,
    required DateTime newScheduledAt,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final apptIndex =
        _store.appointments.indexWhere((a) => a.id == appointmentId);
    if (apptIndex == -1) {
      throw const AppException(
        'Appointment not found.',
        type: AppErrorType.notFound,
      );
    }

    final existing = _store.appointments[apptIndex];
    if (existing.status != AppointmentStatus.confirmed) {
      throw const AppException(
        'Only confirmed appointments can be rescheduled.',
        type: AppErrorType.validation,
      );
    }

    final doctorIndex =
        _store.doctors.indexWhere((d) => d.id == existing.doctorId);
    if (doctorIndex == -1) {
      throw const AppException('Doctor not found.', type: AppErrorType.notFound);
    }

    final doctor = _store.doctors[doctorIndex];
    final hasSlot =
        doctor.availableSlots.any((s) => s.isAtSameMomentAs(newScheduledAt));
    if (!hasSlot) {
      throw const AppException(
        'Selected time slot is no longer available.',
        type: AppErrorType.conflict,
      );
    }

    // Release previous slot and claim the new slot atomically in memory.
    final updatedSlots = doctor.availableSlots
        .where((s) => !s.isAtSameMomentAs(newScheduledAt))
        .toList()
      ..add(existing.scheduledAt)
      ..sort();
    _store.doctors[doctorIndex] = doctor.copyWith(availableSlots: updatedSlots);

    final updated = existing.copyWith(scheduledAt: newScheduledAt);
    _store.appointments[apptIndex] = updated;
    return updated;
  }

  @override
  Future<Appointment> cancelAppointment(String appointmentId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final apptIndex =
        _store.appointments.indexWhere((a) => a.id == appointmentId);
    if (apptIndex == -1) {
      throw const AppException(
        'Appointment not found.',
        type: AppErrorType.notFound,
      );
    }

    final existing = _store.appointments[apptIndex];
    if (existing.status != AppointmentStatus.confirmed) {
      throw const AppException(
        'Only confirmed appointments can be cancelled.',
        type: AppErrorType.validation,
      );
    }

    final doctorIndex =
        _store.doctors.indexWhere((d) => d.id == existing.doctorId);
    if (doctorIndex != -1) {
      final doctor = _store.doctors[doctorIndex];
      final releasedSlots = [...doctor.availableSlots, existing.scheduledAt]
        ..sort();
      _store.doctors[doctorIndex] =
          doctor.copyWith(availableSlots: releasedSlots);
    }

    final cancelled = existing.copyWith(status: AppointmentStatus.cancelled);
    _store.appointments[apptIndex] = cancelled;
    return cancelled;
  }
}
