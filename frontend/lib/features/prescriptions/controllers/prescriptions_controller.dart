import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/prescription.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

final prescriptionsControllerProvider =
    AsyncNotifierProvider<PrescriptionsController, List<Prescription>>(
  PrescriptionsController.new,
  retry: (_, _) => null,
);

class PrescriptionsController extends AsyncNotifier<List<Prescription>> {
  @override
  Future<List<Prescription>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref.read(prescriptionRepositoryProvider).fetchPrescriptions(patient.id);
  }

  Future<Prescription> requestRefill(String prescriptionId) async {
    final updated = await ref
        .read(prescriptionRepositoryProvider)
        .requestRefill(prescriptionId);
    final current = state.value ?? [];
    state = AsyncData([
      for (final item in current)
        if (item.id == updated.id) updated else item,
    ]);
    return updated;
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(prescriptionRepositoryProvider).fetchPrescriptions(patient.id),
    );
  }
}
