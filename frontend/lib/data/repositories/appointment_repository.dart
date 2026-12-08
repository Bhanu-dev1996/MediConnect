import 'package:mediconnect/domain/models/appointment.dart';

/// Contract for booking, listing, rescheduling, and cancelling appointments.
abstract class AppointmentRepository {
  Future<List<Appointment>> fetchAppointments(String patientId);

  Future<Appointment> bookAppointment({
    required String patientId,
    required String doctorId,
    required DateTime scheduledAt,
    required VisitType visitType,
    required String reason,
  });

  Future<Appointment> rescheduleAppointment({
    required String appointmentId,
    required DateTime newScheduledAt,
  });

  Future<Appointment> cancelAppointment(String appointmentId);
}
