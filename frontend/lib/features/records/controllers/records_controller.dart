import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

class RecordsFilter {
  const RecordsFilter({
    this.query = '',
    this.category,
  });

  final String query;
  final RecordCategory? category;

  RecordsFilter copyWith({
    String? query,
    RecordCategory? category,
    bool clearCategory = false,
  }) {
    return RecordsFilter(
      query: query ?? this.query,
      category: clearCategory ? null : (category ?? this.category),
    );
  }
}

final recordsFilterProvider =
    NotifierProvider<RecordsFilterController, RecordsFilter>(
  RecordsFilterController.new,
);

class RecordsFilterController extends Notifier<RecordsFilter> {
  @override
  RecordsFilter build() => const RecordsFilter();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setCategory(RecordCategory? category) {
    if (category == null) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(category: category);
    }
  }

  void reset() {
    state = const RecordsFilter();
  }
}

final recordsControllerProvider =
    AsyncNotifierProvider<RecordsController, List<MedicalRecord>>(
  RecordsController.new,
  retry: (_, _) => null,
);

class RecordsController extends AsyncNotifier<List<MedicalRecord>> {
  @override
  Future<List<MedicalRecord>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    final filter = ref.watch(recordsFilterProvider);
    return ref.read(medicalRecordRepositoryProvider).fetchRecords(
          patientId: patient.id,
          category: filter.category,
          query: filter.query,
        );
  }

  Future<MedicalRecord> addRecord({
    required String title,
    required RecordCategory category,
    required String providerName,
    required String facilityName,
    required DateTime recordedDate,
    required String summary,
    String? attachmentLabel,
  }) async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      throw const AppException(
        'Please sign in to add a medical record.',
        type: AppErrorType.unauthorized,
      );
    }

    final created = await ref.read(medicalRecordRepositoryProvider).addRecord(
          patientId: patient.id,
          title: title,
          category: category,
          providerName: providerName,
          facilityName: facilityName,
          recordedDate: recordedDate,
          summary: summary,
          attachmentLabel: attachmentLabel,
        );

    await refresh();
    return created;
  }

  Future<MedicalRecord> updateRecord(MedicalRecord record) async {
    final updated =
        await ref.read(medicalRecordRepositoryProvider).updateRecord(record);
    ref.invalidate(recordDetailProvider(record.id));
    await refresh();
    return updated;
  }

  Future<void> deleteRecord(String recordId) async {
    await ref.read(medicalRecordRepositoryProvider).deleteRecord(recordId);
    ref.invalidate(recordDetailProvider(recordId));
    await refresh();
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    final filter = ref.read(recordsFilterProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(medicalRecordRepositoryProvider).fetchRecords(
            patientId: patient.id,
            category: filter.category,
            query: filter.query,
          ),
    );
  }
}

final recordDetailProvider = FutureProvider.family<MedicalRecord?, String>(
  (ref, recordId) =>
      ref.read(medicalRecordRepositoryProvider).getRecordById(recordId),
  retry: (_, _) => null,
);
