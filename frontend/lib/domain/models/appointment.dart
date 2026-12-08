enum VisitType {
  video('Video Consultation'),
  inPerson('In-Person');

  const VisitType(this.label);
  final String label;
}

enum AppointmentStatus {
  confirmed('Confirmed'),
  inProgress('In Progress'),
  completed('Completed'),
  cancelled('Cancelled');

  const AppointmentStatus(this.label);
  final String label;
}

class Appointment {
  const Appointment({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.scheduledAt,
    required this.visitType,
    required this.status,
    required this.reason,
    required this.feeAmount,
  });

  final String id;
  final String patientId;
  final String doctorId;
  final String doctorName;
  final String doctorSpecialty;
  final DateTime scheduledAt;
  final VisitType visitType;
  final AppointmentStatus status;
  final String reason;
  final double feeAmount;

  bool get isUpcoming =>
      status == AppointmentStatus.confirmed ||
      status == AppointmentStatus.inProgress;

  bool get canJoinConsultation =>
      visitType == VisitType.video && isUpcoming;

  Appointment copyWith({
    DateTime? scheduledAt,
    VisitType? visitType,
    AppointmentStatus? status,
    String? reason,
  }) {
    return Appointment(
      id: id,
      patientId: patientId,
      doctorId: doctorId,
      doctorName: doctorName,
      doctorSpecialty: doctorSpecialty,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      visitType: visitType ?? this.visitType,
      status: status ?? this.status,
      reason: reason ?? this.reason,
      feeAmount: feeAmount,
    );
  }
}
