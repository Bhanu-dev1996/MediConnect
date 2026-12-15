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

  MedicalRecord copyWith({
    String? title,
    RecordCategory? category,
    String? providerName,
    String? facilityName,
    DateTime? recordedDate,
    String? summary,
    List<RecordFinding>? findings,
    String? attachmentLabel,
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
    );
  }
}
