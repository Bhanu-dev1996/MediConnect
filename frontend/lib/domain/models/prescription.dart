enum PrescriptionStatus {
  active('Active'),
  refillRequested('Refill Requested'),
  completed('Completed'),
  expired('Expired');

  const PrescriptionStatus(this.label);
  final String label;
}

class Prescription {
  const Prescription({
    required this.id,
    required this.patientId,
    required this.doctorName,
    required this.medicationName,
    required this.dosage,
    required this.frequency,
    required this.instructions,
    required this.refillsRemaining,
    required this.status,
    required this.issuedDate,
    required this.expiryDate,
  });

  final String id;
  final String patientId;
  final String doctorName;
  final String medicationName;
  final String dosage;
  final String frequency;
  final String instructions;
  final int refillsRemaining;
  final PrescriptionStatus status;
  final DateTime issuedDate;
  final DateTime expiryDate;

  bool get isCurrent =>
      status == PrescriptionStatus.active ||
      status == PrescriptionStatus.refillRequested;

  bool get canRequestRefill =>
      status == PrescriptionStatus.active && refillsRemaining > 0;

  Prescription copyWith({
    int? refillsRemaining,
    PrescriptionStatus? status,
  }) {
    return Prescription(
      id: id,
      patientId: patientId,
      doctorName: doctorName,
      medicationName: medicationName,
      dosage: dosage,
      frequency: frequency,
      instructions: instructions,
      refillsRemaining: refillsRemaining ?? this.refillsRemaining,
      status: status ?? this.status,
      issuedDate: issuedDate,
      expiryDate: expiryDate,
    );
  }
}
