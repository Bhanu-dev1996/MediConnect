import 'package:mediconnect/domain/models/medication_schedule.dart';

/// Contract for daily medication schedules, dose adherence, and reminder toggles.
abstract class MedicationRepository {
  Future<List<MedicationSchedule>> fetchSchedules(String patientId);
  Future<MedicationSchedule> toggleReminder(String scheduleId);
  Future<MedicationSchedule> toggleTakenToday(String scheduleId);
}
