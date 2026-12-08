import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

final medicationsControllerProvider =
    AsyncNotifierProvider<MedicationsController, List<MedicationSchedule>>(
  MedicationsController.new,
  retry: (_, _) => null,
);

class MedicationsController extends AsyncNotifier<List<MedicationSchedule>> {
  @override
  Future<List<MedicationSchedule>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref.read(medicationRepositoryProvider).fetchSchedules(patient.id);
  }

  Future<void> toggleReminder(String scheduleId) async {
    final updated = await ref
        .read(medicationRepositoryProvider)
        .toggleReminder(scheduleId);
    final current = state.value ?? [];
    state = AsyncData([
      for (final item in current)
        if (item.id == updated.id) updated else item,
    ]);
  }

  Future<void> toggleTakenToday(String scheduleId) async {
    final updated = await ref
        .read(medicationRepositoryProvider)
        .toggleTakenToday(scheduleId);
    final current = state.value ?? [];
    state = AsyncData([
      for (final item in current)
        if (item.id == updated.id) updated else item,
    ]);
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(medicationRepositoryProvider).fetchSchedules(patient.id),
    );
  }
}
