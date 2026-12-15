import 'dart:typed_data';

enum RecordCategory {
  prescription('Prescriptions'),
  labResult('Lab Reports'),
  imaging('Radiology'),
  dischargeSummary('Discharge Summaries'),
  visitSummary('Consultation Notes'),
  vaccination('Vaccinations'),
  healthCheckup('Health Checkups'),
  vitals('Vitals'),
  medicalCertificate('Medical Certificates'),
  other('Other Documents');

  const RecordCategory(this.label);
  final String label;
}

class RecordFinding {
  const RecordFinding({
    required this.label,
    required this.value,
    this.unit,
    this.referenceRange,
    this.isAbnormal = false,
  });

  final String label;
  final String value;
  final String? unit;
  final String? referenceRange;
  final bool isAbnormal;
}

class RecordAttachment {
  const RecordAttachment({
    required this.id,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSizeBytes,
    this.sortOrder = 0,
  });

  final String id;
  final String originalFilename;
  final String mimeType;
  final int fileSizeBytes;
  final int sortOrder;

  bool get isPdf =>
      mimeType.toLowerCase() == 'application/pdf' ||
      originalFilename.toLowerCase().endsWith('.pdf');

  String get extensionLabel {
    final dot = originalFilename.lastIndexOf('.');
    if (dot != -1 && dot < originalFilename.length - 1) {
      return originalFilename.substring(dot + 1).toUpperCase();
    }
    return isPdf ? 'PDF' : 'JPG';
  }

  double get sizeMb => fileSizeBytes / 1000000.0;

  String get sizeLabel {
    if (fileSizeBytes < 1000000) {
      final kb = (fileSizeBytes / 1000.0).round().clamp(1, 999);
      return '$kb KB';
    }
    return '${sizeMb.toStringAsFixed(1)} MB';
  }
}

class MedicalRecord {
  const MedicalRecord({
    required this.id,
    required this.patientId,
    required this.title,
    required this.category,
    required this.providerName,
    required this.facilityName,
    required this.recordedDate,
    required this.summary,
    this.findings = const [],
    this.attachmentLabel,
    this.notes = '',
    this.tags = const [],
    this.version = 1,
    this.totalSizeBytes = 0,
    this.attachments = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String patientId;
  final String title;
  final RecordCategory category;
  final String providerName;
  final String facilityName;
  final DateTime recordedDate;
  final String summary;
  final List<RecordFinding> findings;
  final String? attachmentLabel;
  final String notes;
  final List<String> tags;
  final int version;
  final int totalSizeBytes;
  final List<RecordAttachment> attachments;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  MedicalRecord copyWith({
    String? title,
    RecordCategory? category,
    String? providerName,
    String? facilityName,
    DateTime? recordedDate,
    String? summary,
    List<RecordFinding>? findings,
    String? attachmentLabel,
    String? notes,
    List<String>? tags,
    int? version,
    int? totalSizeBytes,
    List<RecordAttachment>? attachments,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MedicalRecord(
      id: id,
      patientId: patientId,
      title: title ?? this.title,
      category: category ?? this.category,
      providerName: providerName ?? this.providerName,
      facilityName: facilityName ?? this.facilityName,
      recordedDate: recordedDate ?? this.recordedDate,
      summary: summary ?? this.summary,
      findings: findings ?? this.findings,
      attachmentLabel: attachmentLabel ?? this.attachmentLabel,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      version: version ?? this.version,
      totalSizeBytes: totalSizeBytes ?? this.totalSizeBytes,
      attachments: attachments ?? this.attachments,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class Phase6StorageSummary {
  const Phase6StorageSummary({
    required this.quotaBytes,
    required this.usedBytes,
    required this.activeDocumentBytes,
    required this.pendingCleanupBytes,
    required this.stagedUploadBytes,
    required this.reservedBytes,
    required this.allocatedBytes,
    required this.availableBytes,
    required this.usagePercentage,
    required this.allocatedPercentage,
    required this.storageStatus,
    required this.activeRecordCount,
    required this.activeAttachmentCount,
    required this.pendingDeletionCount,
    required this.incompleteUploadCount,
  });

  final int quotaBytes;
  final int usedBytes;
  final int activeDocumentBytes;
  final int pendingCleanupBytes;
  final int stagedUploadBytes;
  final int reservedBytes;
  final int allocatedBytes;
  final int availableBytes;
  final double usagePercentage;
  final double allocatedPercentage;
  final String storageStatus;
  final int activeRecordCount;
  final int activeAttachmentCount;
  final int pendingDeletionCount;
  final int incompleteUploadCount;
}

class StorageBreakdownItem {
  const StorageBreakdownItem({
    required this.key,
    required this.label,
    required this.bytesUsed,
    required this.percentage,
    required this.documentCount,
  });

  final String key;
  final String label;
  final int bytesUsed;
  final double percentage;
  final int documentCount;
}

class DeletionRequestStatus {
  const DeletionRequestStatus({
    required this.requestId,
    required this.recordId,
    required this.recordTitle,
    required this.status,
    required this.stagedDocuments,
    required this.deletedDocuments,
    required this.remainingDocuments,
    required this.stagedBytes,
    required this.releasedBytes,
    required this.remainingBytes,
    required this.requestedAt,
    this.completedAt,
  });

  final String requestId;
  final String recordId;
  final String recordTitle;
  final String status;
  final int stagedDocuments;
  final int deletedDocuments;
  final int remainingDocuments;
  final int stagedBytes;
  final int releasedBytes;
  final int remainingBytes;
  final DateTime requestedAt;
  final DateTime? completedAt;
}

class IncompleteUploadFile {
  const IncompleteUploadFile({
    required this.id,
    required this.clientAttachmentId,
    required this.fileName,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.displayOrder,
    required this.status,
  });

  final String id;
  final String clientAttachmentId;
  final String fileName;
  final String mimeType;
  final int fileSizeBytes;
  final int displayOrder;
  final String status;
}

class IncompleteUploadSession {
  const IncompleteUploadSession({
    required this.id,
    required this.clientSubmissionId,
    required this.expectedAttachmentCount,
    required this.status,
    required this.reservedBytes,
    required this.expiresAt,
    required this.createdAt,
    this.files = const [],
  });

  final String id;
  final String clientSubmissionId;
  final int expectedAttachmentCount;
  final String status;
  final int reservedBytes;
  final DateTime expiresAt;
  final DateTime createdAt;
  final List<IncompleteUploadFile> files;
}

class AttachmentAccessInfo {
  const AttachmentAccessInfo({
    required this.attachmentId,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.accessUrl,
    required this.expiresIn,
    required this.expiresAt,
  });

  final String attachmentId;
  final String originalFilename;
  final String mimeType;
  final int fileSizeBytes;
  final String accessUrl;
  final int expiresIn;
  final DateTime expiresAt;
}

class UploadAttachmentPayload {
  const UploadAttachmentPayload({
    required this.clientAttachmentId,
    required this.fileName,
    required this.mimeType,
    required this.bytes,
    required this.displayOrder,
  });

  final String clientAttachmentId;
  final String fileName;
  final String mimeType;
  final Uint8List bytes;
  final int displayOrder;
}
