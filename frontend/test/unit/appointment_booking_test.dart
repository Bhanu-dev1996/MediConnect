import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/mock_appointment_repository.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<ProviderContainer> makeSignedInContainer(MockDataStore store) async {
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        doctorRepositoryProvider.overrideWithValue(
          MockDoctorRepository(store, delay: Duration.zero),
        ),
        appointmentRepositoryProvider.overrideWithValue(
          MockAppointmentRepository(store, delay: Duration.zero),
        ),
      ],
    );
    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();
    await container.read(appointmentsControllerProvider.future);
    return container;
  }

  test('booking consumes slot and prevents double booking', () async {
    final store = MockDataStore.seeded();
    final container = await makeSignedInContainer(store);
    addTearDown(container.dispose);

    final doctor = store.doctors.first;
    final slot = doctor.availableSlots.first;
    final initialApptCount = store.appointments.length;

    final controller =
        container.read(appointmentsControllerProvider.notifier);

    final created = await controller.bookAppointment(
      doctorId: doctor.id,
      scheduledAt: slot,
      visitType: VisitType.video,
      reason: 'Follow-up blood pressure check',
    );

    expect(created.status, AppointmentStatus.confirmed);
    expect(store.appointments.length, initialApptCount + 1);
    expect(
      store.doctors.first.availableSlots.any((s) => s.isAtSameMomentAs(slot)),
      isFalse,
    );

    await expectLater(
      controller.bookAppointment(
        doctorId: doctor.id,
        scheduledAt: slot,
        visitType: VisitType.video,
        reason: 'Duplicate slot attempt',
      ),
      throwsA(
        isA<AppException>().having((e) => e.type, 'type', AppErrorType.conflict),
      ),
    );
  });

  test('reschedule swaps slots and cancel releases slot', () async {
    final store = MockDataStore.seeded();
    final container = await makeSignedInContainer(store);
    addTearDown(container.dispose);

    final appt = store.appointments.firstWhere((a) => a.isUpcoming);
    final doctor = store.doctors.firstWhere((d) => d.id == appt.doctorId);
    final newSlot = doctor.availableSlots.first;
    final originalSlot = appt.scheduledAt;

    final controller =
        container.read(appointmentsControllerProvider.notifier);

    final rescheduled = await controller.rescheduleAppointment(
      appointmentId: appt.id,
      doctorId: appt.doctorId,
      newScheduledAt: newSlot,
    );
    expect(rescheduled.scheduledAt, newSlot);

    final updatedDoctorAfterReschedule =
        store.doctors.firstWhere((d) => d.id == appt.doctorId);
    expect(
      updatedDoctorAfterReschedule.availableSlots
          .any((s) => s.isAtSameMomentAs(originalSlot)),
      isTrue,
    );

    final cancelled = await controller.cancelAppointment(
      appointmentId: appt.id,
      doctorId: appt.doctorId,
    );
    expect(cancelled.status, AppointmentStatus.cancelled);

    final updatedDoctorAfterCancel =
        store.doctors.firstWhere((d) => d.id == appt.doctorId);
    expect(
      updatedDoctorAfterCancel.availableSlots
          .any((s) => s.isAtSameMomentAs(newSlot)),
      isTrue,
    );
  });
}
