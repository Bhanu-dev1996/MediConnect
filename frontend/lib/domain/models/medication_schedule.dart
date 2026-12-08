enum DoseTimeSlot {
  morning('Morning'),
  afternoon('Afternoon'),
  evening('Evening'),
  bedtime('Bedtime');

  const DoseTimeSlot(this.label);
  final String label;
}

class MedicationSchedule {
  const MedicationSchedule({
    required this.id,
    required this.patientId,
    required this.medicationName,
    required this.dosage,
    required this.timeSlot,
    required this.scheduledTimeLabel,
    required this.reminderEnabled,
    required this.takenToday,
  });

  final String id;
  final String patientId;
  final String medicationName;
  final String dosage;
  final DoseTimeSlot timeSlot;
  final String scheduledTimeLabel;
  final bool reminderEnabled;
  final bool takenToday;

  MedicationSchedule copyWith({
    bool? reminderEnabled,
    bool? takenToday,
  }) {
    return MedicationSchedule(
      id: id,
      patientId: patientId,
      medicationName: medicationName,
      dosage: dosage,
      timeSlot: timeSlot,
      scheduledTimeLabel: scheduledTimeLabel,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      takenToday: takenToday ?? this.takenToday,
    );
  }
}
