import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/medical_record_repository.dart';
import 'package:mediconnect/domain/models/medical_record.dart';

class MockMedicalRecordRepository implements MedicalRecordRepository {
  MockMedicalRecordRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 180),
    this.shouldThrowError = false,
  });

  final MockDataStore _store;
  final Duration delay;
  bool shouldThrowError;
  int _nextId = 100;

  @override
  Future<List<MedicalRecord>> fetchRecords({
    required String patientId,
    RecordCategory? category,
    String query = '',
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (shouldThrowError) {
      throw const AppException(
        'Unable to load medical records. Please try again.',
        type: AppErrorType.network,
      );
    }

    final q = query.trim().toLowerCase();
    final filtered = _store.records.where((record) {
      if (record.patientId != patientId) return false;
      if (category != null && record.category != category) return false;
      if (q.isEmpty) return true;
      return record.title.toLowerCase().contains(q) ||
          record.category.label.toLowerCase().contains(q) ||
          record.providerName.toLowerCase().contains(q) ||
          record.facilityName.toLowerCase().contains(q) ||
          (record.attachmentLabel ?? '').toLowerCase().contains(q) ||
          record.summary.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => b.recordedDate.compareTo(a.recordedDate));

    return filtered;
  }

  @override
  Future<MedicalRecord?> getRecordById(String recordId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    for (final record in _store.records) {
      if (record.id == recordId) return record;
    }
    return null;
  }

  @override
  Future<MedicalRecord> addRecord({
    required String patientId,
    required String title,
    required RecordCategory category,
    required String providerName,
    required String facilityName,
    required DateTime recordedDate,
    required String summary,
    String? attachmentLabel,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final trimmedTitle = title.trim();
    final trimmedSummary = summary.trim();
    final trimmedProvider = providerName.trim();

    if (trimmedTitle.length < 3) {
      throw const AppException(
        'Record title must be at least 3 characters.',
        type: AppErrorType.validation,
      );
    }
    if (trimmedProvider.isEmpty) {
      throw const AppException(
        'Provider or source name is required.',
        type: AppErrorType.validation,
      );
    }
    if (trimmedSummary.length < 5) {
      throw const AppException(
        'Summary must be at least 5 characters.',
        type: AppErrorType.validation,
      );
    }

    final record = MedicalRecord(
      id: 'rec-${_nextId++}',
      patientId: patientId,
      title: trimmedTitle,
      category: category,
      providerName: trimmedProvider,
      facilityName:
          facilityName.trim().isEmpty ? 'Patient Uploaded' : facilityName.trim(),
      recordedDate: recordedDate,
      summary: trimmedSummary,
      attachmentLabel: attachmentLabel?.trim().isEmpty ?? true
          ? null
          : attachmentLabel!.trim(),
    );

    _store.records.insert(0, record);
    return record;
  }

  @override
  Future<MedicalRecord> updateRecord(MedicalRecord record) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final idx = _store.records.indexWhere((r) => r.id == record.id);
    if (idx == -1) {
      throw const AppException(
        'Medical record not found.',
        type: AppErrorType.notFound,
      );
    }
    _store.records[idx] = record;
    return record;
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    _store.records.removeWhere((r) => r.id == recordId);
  }
}
