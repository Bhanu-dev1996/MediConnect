import 'dart:typed_data';

import 'package:mediconnect/domain/models/medical_record.dart';

/// Contract for reading and adding patient medical records.
///
/// Production compliance note: Real PHI records must be encrypted at rest
/// (e.g., SQLCipher + OS Keystore) and transmitted solely over TLS 1.3 with
/// immutable server-side audit logging.
abstract class MedicalRecordRepository {
  Future<List<MedicalRecord>> fetchRecords({
    required String patientId,
    RecordCategory? category,
    String query = '',
  });

  Future<MedicalRecord?> getRecordById(String recordId);

  Future<MedicalRecord> addRecord({
    required String patientId,
    required String title,
    required RecordCategory category,
    required String providerName,
    required String facilityName,
    required DateTime recordedDate,
    required String summary,
    String? attachmentLabel,
  });

  Future<MedicalRecord> updateRecord(MedicalRecord record);

  Future<void> deleteRecord(String recordId);

  // Phase 6 durable upload, optimistic edit, async delete, storage, & attachment access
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
  });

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
  });

  Future<DeletionRequestStatus> deleteRecordAsync(String recordId);

  Future<Phase6StorageSummary> fetchStorageSummary();

  Future<List<StorageBreakdownItem>> fetchStorageBreakdown(String groupBy);

  Future<List<DeletionRequestStatus>> fetchPendingCleanup();

  Future<DeletionRequestStatus> reconcileDeletionRequest(String requestId);

  Future<List<IncompleteUploadSession>> fetchIncompleteUploadSessions();

  Future<void> cancelUploadSession(String sessionId);

  Future<AttachmentAccessInfo> requestAttachmentAccess({
    required String recordId,
    required String attachmentId,
    String purpose = 'view',
  });

  Future<Uint8List> downloadAttachmentBytes(String accessUrl);

  Future<Uint8List> exportRecordZip({
    required String recordId,
    required List<String> attachmentIds,
    bool includeSummary = false,
    bool includeProvider = false,
    bool includeNotes = false,
    bool includeTags = false,
    String fileName = 'healora-export',
  });
}
