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
}
