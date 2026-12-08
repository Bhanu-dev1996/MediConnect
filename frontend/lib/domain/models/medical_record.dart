enum RecordCategory {
  labResult('Lab Result'),
  visitSummary('Visit Summary'),
  imaging('Imaging'),
  vitals('Vitals');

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
}
