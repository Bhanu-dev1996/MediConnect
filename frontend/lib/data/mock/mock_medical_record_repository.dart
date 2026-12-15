import 'dart:typed_data';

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

  final List<DeletionRequestStatus> _deletions = [];
  final List<IncompleteUploadSession> _incompleteSessions = [];

  @override
  Future<MedicalRecord> uploadAndCreateRecord({
    required String patientId,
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
    for (var i = 0; i < attachments.length; i++) {
      onProgress?.call(i + 1, attachments.length, 0.5);
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      onProgress?.call(i + 1, attachments.length, 1.0);
    }
    _nextId += 1;
    final recId = 'rec-$_nextId';
    final attModels = List.generate(attachments.length, (i) {
      final a = attachments[i];
      return RecordAttachment(
        id: 'att-$recId-$i',
        originalFilename: a.fileName,
        mimeType: a.mimeType,
        fileSizeBytes: a.bytes.length,
        sortOrder: i,
      );
    });
    final totalBytes = attachments.fold<int>(0, (s, a) => s + a.bytes.length);
    final summaryWithTags = tags.isEmpty
        ? (notes.trim().isEmpty ? 'Patient uploaded medical record.' : notes.trim())
        : '${notes.trim()} • Tags: ${tags.join(', ')}'.trim();
    final created = MedicalRecord(
      id: recId,
      patientId: patientId,
      title: title.trim(),
      category: category,
      providerName: doctorName.trim().isEmpty ? 'Self Uploaded' : doctorName.trim(),
      facilityName: facilityName.trim().isEmpty ? 'Patient Uploaded' : facilityName.trim(),
      recordedDate: recordDate,
      summary: summaryWithTags,
      attachmentLabel: attachments.map((e) => e.fileName).join(', '),
      notes: notes.trim(),
      tags: tags,
      version: 1,
      totalSizeBytes: totalBytes,
      attachments: attModels,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _store.records.insert(0, created);
    return created;
  }

  @override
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
    for (var i = 0; i < newAttachments.length; i++) {
      onUploadProgress?.call(i + 1, newAttachments.length, 0.5);
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      onUploadProgress?.call(i + 1, newAttachments.length, 1.0);
    }
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final idx = _store.records.indexWhere((r) => r.id == recordId);
    if (idx == -1) {
      throw const AppException('Medical record not found.', type: AppErrorType.notFound);
    }
    final cur = _store.records[idx];
    if (cur.version != expectedVersion) {
      throw const AppException(
        'Medical record has changed. Refresh to review the latest version.',
        type: AppErrorType.conflict,
      );
    }
    final remainingAtts = cur.attachments
        .where((a) => !removedAttachmentIds.contains(a.id))
        .toList();
    final addedAtts = List.generate(newAttachments.length, (i) {
      final na = newAttachments[i];
      return RecordAttachment(
        id: 'att-${cur.id}-edit-${DateTime.now().millisecondsSinceEpoch}-$i',
        originalFilename: na.fileName,
        mimeType: na.mimeType,
        fileSizeBytes: na.bytes.length,
        sortOrder: remainingAtts.length + i,
      );
    });
    final allAtts = [...remainingAtts, ...addedAtts];
    final summary = tags.isEmpty
        ? notes.trim()
        : (notes.trim().isEmpty
            ? '• Tags: ${tags.join(', ')}'
            : '${notes.trim()} • Tags: ${tags.join(', ')}');
    final updated = cur.copyWith(
      title: title.trim(),
      category: category,
      recordedDate: recordDate,
      providerName: doctorName.trim(),
      facilityName: facilityName.trim(),
      notes: notes.trim(),
      tags: tags,
      summary: summary,
      attachments: allAtts,
      totalSizeBytes: allAtts.fold<int>(0, (s, a) => s + a.fileSizeBytes),
      attachmentLabel: allAtts.isNotEmpty
          ? allAtts.map((e) => e.originalFilename).join(', ')
          : cur.attachmentLabel,
      version: cur.version + 1,
      updatedAt: DateTime.now(),
    );
    _store.records[idx] = updated;
    return updated;
  }

  @override
  Future<DeletionRequestStatus> deleteRecordAsync(String recordId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final idx = _store.records.indexWhere((r) => r.id == recordId);
    final rec = idx == -1 ? null : _store.records.removeAt(idx);
    final bytes = rec?.totalSizeBytes ?? 2000000;
    final req = DeletionRequestStatus(
      requestId: 'del-${DateTime.now().millisecondsSinceEpoch}',
      recordId: recordId,
      recordTitle: rec?.title ?? 'Medical Record',
      status: 'pending',
      stagedDocuments: rec?.attachments.length ?? 1,
      deletedDocuments: 0,
      remainingDocuments: rec?.attachments.length ?? 1,
      stagedBytes: bytes,
      releasedBytes: 0,
      remainingBytes: bytes,
      requestedAt: DateTime.now(),
    );
    _deletions.insert(0, req);
    return req;
  }

  @override
  Future<Phase6StorageSummary> fetchStorageSummary() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final activeBytes = _store.records.fold<int>(
      0,
      (s, r) => s + (r.totalSizeBytes > 0 ? r.totalSizeBytes : 2000000),
    );
    final pendingBytes = _deletions
        .where((d) => d.status != 'completed')
        .fold<int>(0, (s, d) => s + d.remainingBytes);
    final total = activeBytes + pendingBytes;
    const quota = 250000000;
    final pct = ((total / quota) * 100);
    return Phase6StorageSummary(
      quotaBytes: quota,
      usedBytes: total,
      activeDocumentBytes: activeBytes,
      pendingCleanupBytes: pendingBytes,
      stagedUploadBytes: 0,
      reservedBytes: 0,
      allocatedBytes: total,
      availableBytes: (quota - total).clamp(0, quota),
      usagePercentage: double.parse(pct.toStringAsFixed(1)),
      allocatedPercentage: double.parse(pct.toStringAsFixed(1)),
      storageStatus: pct >= 100
          ? 'full'
          : (pct >= 95 ? 'critical' : (pct >= 80 ? 'warning' : 'normal')),
      activeRecordCount: _store.records.length,
      activeAttachmentCount: _store.records.fold<int>(
        0,
        (s, r) => s + (r.attachments.isNotEmpty ? r.attachments.length : 1),
      ),
      pendingDeletionCount: _deletions.where((d) => d.status != 'completed').length,
      incompleteUploadCount: _incompleteSessions.length,
    );
  }

  @override
  Future<List<StorageBreakdownItem>> fetchStorageBreakdown(String groupBy) async {
    return const [];
  }

  @override
  Future<List<DeletionRequestStatus>> fetchPendingCleanup() async {
    return List.unmodifiable(_deletions);
  }

  @override
  Future<DeletionRequestStatus> reconcileDeletionRequest(String requestId) async {
    final idx = _deletions.indexWhere((d) => d.requestId == requestId);
    if (idx == -1) {
      return DeletionRequestStatus(
        requestId: requestId,
        recordId: '',
        recordTitle: 'Removed Record',
        status: 'completed',
        stagedDocuments: 1,
        deletedDocuments: 1,
        remainingDocuments: 0,
        stagedBytes: 0,
        releasedBytes: 0,
        remainingBytes: 0,
        requestedAt: DateTime.now(),
        completedAt: DateTime.now(),
      );
    }
    final old = _deletions[idx];
    final done = DeletionRequestStatus(
      requestId: old.requestId,
      recordId: old.recordId,
      recordTitle: old.recordTitle,
      status: 'completed',
      stagedDocuments: old.stagedDocuments,
      deletedDocuments: old.stagedDocuments,
      remainingDocuments: 0,
      stagedBytes: old.stagedBytes,
      releasedBytes: old.stagedBytes,
      remainingBytes: 0,
      requestedAt: old.requestedAt,
      completedAt: DateTime.now(),
    );
    _deletions[idx] = done;
    return done;
  }

  @override
  Future<List<IncompleteUploadSession>> fetchIncompleteUploadSessions() async {
    return List.unmodifiable(_incompleteSessions);
  }

  @override
  Future<void> cancelUploadSession(String sessionId) async {
    _incompleteSessions.removeWhere((s) => s.id == sessionId);
  }

  @override
  Future<AttachmentAccessInfo> requestAttachmentAccess({
    required String recordId,
    required String attachmentId,
    String purpose = 'view',
  }) async {
    return AttachmentAccessInfo(
      attachmentId: attachmentId,
      originalFilename: 'document.pdf',
      mimeType: 'application/pdf',
      fileSizeBytes: 1024,
      accessUrl: '',
      expiresIn: 300,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<Uint8List> downloadAttachmentBytes(String accessUrl) async {
    return Uint8List.fromList('%PDF-1.4\n%%EOF\n'.codeUnits);
  }

  @override
  Future<Uint8List> exportRecordZip({
    required String recordId,
    required List<String> attachmentIds,
    bool includeSummary = false,
    bool includeProvider = false,
    bool includeNotes = false,
    bool includeTags = false,
    String fileName = 'healora-export',
  }) async {
    return Uint8List.fromList(const [0x50, 0x4B, 0x05, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
  }
}
