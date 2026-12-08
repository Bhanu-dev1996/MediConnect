import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/medication_repository.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';

class MockMedicationRepository implements MedicationRepository {
  MockMedicationRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 120),
  });

  final MockDataStore _store;
  final Duration delay;

  @override
  Future<List<MedicationSchedule>> fetchSchedules(String patientId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return _store.medicationSchedules
        .where((s) => s.patientId == patientId)
        .toList();
  }

  @override
  Future<MedicationSchedule> toggleReminder(String scheduleId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final index =
        _store.medicationSchedules.indexWhere((s) => s.id == scheduleId);
    if (index == -1) {
      throw const AppException(
        'Medication schedule not found.',
        type: AppErrorType.notFound,
      );
    }
    final current = _store.medicationSchedules[index];
    final updated = current.copyWith(reminderEnabled: !current.reminderEnabled);
    _store.medicationSchedules[index] = updated;
    return updated;
  }

  @override
  Future<MedicationSchedule> toggleTakenToday(String scheduleId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final index =
        _store.medicationSchedules.indexWhere((s) => s.id == scheduleId);
    if (index == -1) {
      throw const AppException(
        'Medication schedule not found.',
        type: AppErrorType.notFound,
      );
    }
    final current = _store.medicationSchedules[index];
    final updated = current.copyWith(takenToday: !current.takenToday);
    _store.medicationSchedules[index] = updated;
    return updated;
  }
}
