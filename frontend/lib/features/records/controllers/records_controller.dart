import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

enum RecordsTimeframe {
  all('All Time'),
  thisMonth('This Month');

  const RecordsTimeframe(this.label);
  final String label;
}

class RecordsFilter {
  const RecordsFilter({
    this.query = '',
    this.category,
    this.timeframe = RecordsTimeframe.all,
    this.hasAttachmentOnly = false,
  });

  final String query;
  final RecordCategory? category;
  final RecordsTimeframe timeframe;
  final bool hasAttachmentOnly;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      category != null ||
      timeframe != RecordsTimeframe.all ||
      hasAttachmentOnly;

  RecordsFilter copyWith({
    String? query,
    RecordCategory? category,
    bool clearCategory = false,
    RecordsTimeframe? timeframe,
    bool? hasAttachmentOnly,
  }) {
    return RecordsFilter(
      query: query ?? this.query,
      category: clearCategory ? null : (category ?? this.category),
      timeframe: timeframe ?? this.timeframe,
      hasAttachmentOnly: hasAttachmentOnly ?? this.hasAttachmentOnly,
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

  void setTimeframe(RecordsTimeframe timeframe) {
    state = state.copyWith(timeframe: timeframe);
  }

  void setHasAttachmentOnly(bool value) {
    state = state.copyWith(hasAttachmentOnly: value);
  }

  void reset() {
    state = const RecordsFilter();
  }
}

enum RecordUploadBannerStatus { idle, uploading, failed, succeeded }

class RecordUploadBannerState {
  const RecordUploadBannerState({
    this.status = RecordUploadBannerStatus.idle,
    this.title = '',
    this.progress = 0.0,
    this.sizeSummary = '',
    this.recordId,
    this.errorMessage,
  });

  final RecordUploadBannerStatus status;
  final String title;
  final double progress;
  final String sizeSummary;
  final String? recordId;
  final String? errorMessage;
}

final recordUploadBannerProvider =
    NotifierProvider<RecordUploadBannerController, RecordUploadBannerState>(
  RecordUploadBannerController.new,
);

class RecordUploadBannerController extends Notifier<RecordUploadBannerState> {
  @override
  RecordUploadBannerState build() => const RecordUploadBannerState();

  void setUploading({
    required String title,
    required double progress,
    required String sizeSummary,
  }) {
    state = RecordUploadBannerState(
      status: RecordUploadBannerStatus.uploading,
      title: title,
      progress: progress.clamp(0.0, 1.0),
      sizeSummary: sizeSummary,
    );
  }

  void setFailed({
    required String title,
    String? errorMessage,
  }) {
    state = RecordUploadBannerState(
      status: RecordUploadBannerStatus.failed,
      title: title,
      errorMessage: errorMessage,
    );
  }

  void setSucceeded({
    required String title,
    required String recordId,
  }) {
    state = RecordUploadBannerState(
      status: RecordUploadBannerStatus.succeeded,
      title: title,
      progress: 1.0,
      recordId: recordId,
    );
  }

  void dismiss() {
    state = const RecordUploadBannerState();
  }
}

final recordsPartialRefreshErrorProvider =
    NotifierProvider<_PartialRefreshErrorNotifier, String?>(
  _PartialRefreshErrorNotifier.new,
);

class _PartialRefreshErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setError(String? message) => state = message;
}

/// Unfiltered list of all medical records belonging to the signed-in patient.
/// Used for locker stats, category counts, and document storage calculations.
final allPatientRecordsProvider =
    AsyncNotifierProvider<AllPatientRecordsController, List<MedicalRecord>>(
  AllPatientRecordsController.new,
  retry: (_, _) => null,
);

class AllPatientRecordsController extends AsyncNotifier<List<MedicalRecord>> {
  @override
  Future<List<MedicalRecord>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref
        .read(medicalRecordRepositoryProvider)
        .fetchRecords(patientId: patient.id);
  }

  Future<void> refresh({bool preserveOnError = false}) async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      ref.read(recordsPartialRefreshErrorProvider.notifier).setError(null);
      state = const AsyncData([]);
      return;
    }

    final previous = state.value;
    if (!preserveOnError || previous == null) {
      state = const AsyncLoading();
    }

    try {
      final fetched = await ref
          .read(medicalRecordRepositoryProvider)
          .fetchRecords(patientId: patient.id);
      ref.read(recordsPartialRefreshErrorProvider.notifier).setError(null);
      state = AsyncData(fetched);
    } catch (e, st) {
      if (preserveOnError && previous != null) {
        ref
            .read(recordsPartialRefreshErrorProvider.notifier)
            .setError(e is AppException ? e.message : 'Unable to refresh.');
        state = AsyncData(previous);
      } else {
        state = AsyncError(e, st);
      }
    }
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
    final allRecords = await ref.watch(allPatientRecordsProvider.future);
    final filter = ref.watch(recordsFilterProvider);
    final now = DateTime.now();
    final q = filter.query.trim().toLowerCase();

    return allRecords.where((record) {
      if (filter.category != null && record.category != filter.category) {
        return false;
      }
      if (filter.timeframe == RecordsTimeframe.thisMonth &&
          (record.recordedDate.year != now.year ||
              record.recordedDate.month != now.month)) {
        return false;
      }
      if (filter.hasAttachmentOnly &&
          (record.attachmentLabel == null ||
              record.attachmentLabel!.trim().isEmpty)) {
        return false;
      }
      if (q.isEmpty) return true;
      return record.title.toLowerCase().contains(q) ||
          record.category.label.toLowerCase().contains(q) ||
          record.providerName.toLowerCase().contains(q) ||
          record.facilityName.toLowerCase().contains(q) ||
          (record.attachmentLabel ?? '').toLowerCase().contains(q) ||
          record.summary.toLowerCase().contains(q);
    }).toList();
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

    await ref.read(allPatientRecordsProvider.notifier).refresh();
    return created;
  }

  Future<MedicalRecord> updateRecord(MedicalRecord record) async {
    final updated =
        await ref.read(medicalRecordRepositoryProvider).updateRecord(record);
    ref.invalidate(recordDetailProvider(record.id));
    ref.invalidate(storageSummaryProvider);
    await ref.read(allPatientRecordsProvider.notifier).refresh();
    return updated;
  }

  Future<MedicalRecord> uploadAndFinalizeRecord({
    required String clientSubmissionId,
    required String title,
    required RecordCategory category,
    required DateTime recordDate,
    required String doctorName,
    required String facilityName,
    required String notes,
    required List<String> tags,
    required List<UploadAttachmentPayload> attachments,
    void Function(int fileIndex, int totalFiles, double progress)? onProgress,
  }) async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      throw const AppException(
        'Please sign in to add a medical record.',
        type: AppErrorType.unauthorized,
      );
    }
    final created =
        await ref.read(medicalRecordRepositoryProvider).uploadAndCreateRecord(
              patientId: patient.id,
              clientSubmissionId: clientSubmissionId,
              title: title,
              category: category,
              recordDate: recordDate,
              doctorName: doctorName,
              facilityName: facilityName,
              notes: notes,
              tags: tags,
              attachments: attachments,
              onProgress: onProgress,
            );
    ref.invalidate(storageSummaryProvider);
    ref.invalidate(incompleteUploadSessionsProvider);
    await ref.read(allPatientRecordsProvider.notifier).refresh();
    return created;
  }

  Future<MedicalRecord> patchRecordMetadata({
    required String recordId,
    required int expectedVersion,
    required String title,
    required RecordCategory category,
    required DateTime recordDate,
    required String doctorName,
    required String facilityName,
    required String notes,
    required List<String> tags,
    List<String>? attachmentOrderIds,
    List<String> removedAttachmentIds = const [],
    List<UploadAttachmentPayload> newAttachments = const [],
    String? clientSubmissionId,
    void Function(int fileIndex, int totalFiles, double progress)?
        onUploadProgress,
  }) async {
    final updated =
        await ref.read(medicalRecordRepositoryProvider).patchRecordMetadata(
              recordId: recordId,
              expectedVersion: expectedVersion,
              title: title,
              category: category,
              recordDate: recordDate,
              doctorName: doctorName,
              facilityName: facilityName,
              notes: notes,
              tags: tags,
              attachmentOrderIds: attachmentOrderIds,
              removedAttachmentIds: removedAttachmentIds,
              newAttachments: newAttachments,
              clientSubmissionId: clientSubmissionId,
              onUploadProgress: onUploadProgress,
            );
    ref.invalidate(recordDetailProvider(recordId));
    ref.invalidate(storageSummaryProvider);
    await ref.read(allPatientRecordsProvider.notifier).refresh();
    return updated;
  }

  Future<void> deleteRecord(String recordId) async {
    await ref.read(medicalRecordRepositoryProvider).deleteRecord(recordId);
    ref.invalidate(recordDetailProvider(recordId));
    ref.invalidate(storageSummaryProvider);
    ref.invalidate(pendingCleanupProvider);
    await ref.read(allPatientRecordsProvider.notifier).refresh();
  }

  Future<DeletionRequestStatus> deleteRecordAsync(String recordId) async {
    final res = await ref
        .read(medicalRecordRepositoryProvider)
        .deleteRecordAsync(recordId);
    ref.invalidate(recordDetailProvider(recordId));
    ref.invalidate(storageSummaryProvider);
    ref.invalidate(pendingCleanupProvider);
    await ref.read(allPatientRecordsProvider.notifier).refresh();
    return res;
  }

  Future<DeletionRequestStatus> reconcileDeletionRequest(
    String requestId,
  ) async {
    final res = await ref
        .read(medicalRecordRepositoryProvider)
        .reconcileDeletionRequest(requestId);
    ref.invalidate(storageSummaryProvider);
    ref.invalidate(pendingCleanupProvider);
    return res;
  }

  Future<void> cancelUploadSession(String sessionId) async {
    await ref
        .read(medicalRecordRepositoryProvider)
        .cancelUploadSession(sessionId);
    ref.invalidate(storageSummaryProvider);
    ref.invalidate(incompleteUploadSessionsProvider);
  }

  Future<Uint8List> downloadAttachmentBytes({
    required String recordId,
    required String attachmentId,
    String purpose = 'download',
  }) async {
    final repo = ref.read(medicalRecordRepositoryProvider);
    final access = await repo.requestAttachmentAccess(
      recordId: recordId,
      attachmentId: attachmentId,
      purpose: purpose,
    );
    return repo.downloadAttachmentBytes(access.accessUrl);
  }

  Future<Uint8List> exportRecordZip({
    required String recordId,
    required List<String> attachmentIds,
    bool includeSummary = false,
    bool includeProvider = false,
    bool includeNotes = false,
    bool includeTags = false,
    String fileName = 'healora-export',
  }) {
    return ref.read(medicalRecordRepositoryProvider).exportRecordZip(
          recordId: recordId,
          attachmentIds: attachmentIds,
          includeSummary: includeSummary,
          includeProvider: includeProvider,
          includeNotes: includeNotes,
          includeTags: includeTags,
          fileName: fileName,
        );
  }

  Future<void> refresh({bool preserveOnError = false}) async {
    ref.invalidate(storageSummaryProvider);
    ref.invalidate(pendingCleanupProvider);
    ref.invalidate(incompleteUploadSessionsProvider);
    await ref
        .read(allPatientRecordsProvider.notifier)
        .refresh(preserveOnError: preserveOnError);
  }
}

final recordDetailProvider = FutureProvider.family<MedicalRecord?, String>(
  (ref, recordId) =>
      ref.read(medicalRecordRepositoryProvider).getRecordById(recordId),
  retry: (_, _) => null,
);

final storageSummaryProvider =
    FutureProvider.autoDispose<Phase6StorageSummary>(
  (ref) => ref.read(medicalRecordRepositoryProvider).fetchStorageSummary(),
);

final storageBreakdownProvider =
    FutureProvider.autoDispose.family<List<StorageBreakdownItem>, String>(
  (ref, groupBy) =>
      ref.read(medicalRecordRepositoryProvider).fetchStorageBreakdown(groupBy),
);

final pendingCleanupProvider =
    FutureProvider.autoDispose<List<DeletionRequestStatus>>(
  (ref) => ref.read(medicalRecordRepositoryProvider).fetchPendingCleanup(),
);

final incompleteUploadSessionsProvider =
    FutureProvider.autoDispose<List<IncompleteUploadSession>>(
  (ref) =>
      ref.read(medicalRecordRepositoryProvider).fetchIncompleteUploadSessions(),
);

class RecordStorageSummary {
  const RecordStorageSummary({
    required this.usedMb,
    required this.limitMb,
    required this.byCategoryMb,
  });

  final double usedMb;
  final double limitMb;
  final Map<RecordCategory, double> byCategoryMb;

  double get fraction => limitMb <= 0 ? 0 : (usedMb / limitMb).clamp(0.0, 1.0);
  int get percent => (fraction * 100).round();
  bool get isWarning => percent >= 80 && usedMb < limitMb;
  bool get isLimitReached => usedMb >= limitMb;

  String get usedLabel => usedMb == usedMb.roundToDouble()
      ? '${usedMb.toInt()} MB'
      : '${usedMb.toStringAsFixed(1)} MB';

  String get limitLabel => '${limitMb.toInt()} MB';
}

double estimateRecordSizeMb(MedicalRecord record) {
  if (record.totalSizeBytes > 0) {
    return record.totalSizeBytes / 1000000.0;
  }
  final attachment = (record.attachmentLabel ?? '').trim().toLowerCase();
  if (attachment.isEmpty) return 0.4;
  if (attachment.endsWith('.jpg') ||
      attachment.endsWith('.jpeg') ||
      attachment.endsWith('.png')) {
    return 1.6;
  }
  return 2.0;
}

RecordStorageSummary computeRecordStorage(List<MedicalRecord> records) {
  const double limitMb = 250.0;
  final byCategory = <RecordCategory, double>{};
  var used = 0.0;
  for (final record in records) {
    final size = estimateRecordSizeMb(record);
    used += size;
    byCategory[record.category] = (byCategory[record.category] ?? 0) + size;
  }
  return RecordStorageSummary(
    usedMb: used,
    limitMb: limitMb,
    byCategoryMb: byCategory,
  );
}
