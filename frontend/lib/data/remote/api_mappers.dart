import 'package:mediconnect/domain/models/app_notification.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/domain/models/prescription.dart';
import 'package:mediconnect/domain/models/support_ticket.dart';

const List<int> _doctorAccentPalette = [
  0xFF0F8B8D,
  0xFF2563EB,
  0xFF7C3AED,
  0xFF059669,
  0xFFD97706,
  0xFFDB2777,
];

FamilyMember familyMemberFromJson(Map<String, dynamic> json) {
  return FamilyMember(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    relationship: json['relationship'] as String,
    bloodGroup: (json['blood_group'] as String?) ?? 'O+',
    age: (json['age'] as num?)?.toInt(),
  );
}

Patient patientFromJson(Map<String, dynamic> json) {
  final rawDob = json['date_of_birth'] as String?;
  final parsedDob = rawDob != null ? DateTime.tryParse(rawDob) : null;
  final rawMembers = json['family_members'] as List<dynamic>? ?? const [];

  return Patient(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    email: json['email'] as String,
    dateOfBirth: parsedDob ?? DateTime(1992, 5, 14),
    phone: (json['phone'] as String?) ?? '',
    bloodGroup: (json['blood_group'] as String?) ?? 'O+',
    allergies: (json['allergies'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    gender: json['gender'] as String?,
    avatarUrl: json['avatar_url'] as String?,
    familyMembers: rawMembers
        .whereType<Map<String, dynamic>>()
        .map(familyMemberFromJson)
        .toList(),
    isEmailVerified: (json['is_email_verified'] as bool?) ?? false,
    isProfileCompleted: (json['is_profile_completed'] as bool?) ?? false,
  );
}

String _computeInitials(String fullName) {
  final parts = fullName
      .replaceFirst(RegExp(r'^Dr\.\s*', caseSensitive: false), '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'MD';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

Doctor doctorFromJson(Map<String, dynamic> json) {
  final fullName = json['full_name'] as String;
  final id = json['id'] as String;
  final accentHex =
      _doctorAccentPalette[id.hashCode.abs() % _doctorAccentPalette.length];
  final slots = (json['available_slots'] as List<dynamic>? ?? const [])
      .map((s) => DateTime.tryParse(s.toString()))
      .whereType<DateTime>()
      .toList();

  return Doctor(
    id: id,
    fullName: fullName,
    specialty: json['specialty'] as String,
    clinicName: json['clinic_name'] as String,
    clinicAddress: json['clinic_address'] as String,
    experienceYears: (json['experience_years'] as num).toInt(),
    rating: (json['rating'] as num).toDouble(),
    reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
    consultationFee: (json['consultation_fee'] as num).toDouble(),
    supportsTelehealth: (json['supports_telehealth'] as bool?) ?? true,
    bio: json['bio'] as String,
    credentials: (json['credentials'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    languages: (json['languages'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    availableSlots: slots,
    initials: _computeInitials(fullName),
    accentHex: accentHex,
  );
}

FacilityCategory facilityCategoryFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'hospital' => FacilityCategory.hospital,
    'clinic' => FacilityCategory.clinic,
    'diagnostic_center' => FacilityCategory.diagnosticCenter,
    'dental_clinic' => FacilityCategory.dentalClinic,
    'physiotherapy' => FacilityCategory.physiotherapy,
    _ => FacilityCategory.clinic,
  };
}

String facilityCategoryToApi(FacilityCategory category) {
  return switch (category) {
    FacilityCategory.hospital => 'hospital',
    FacilityCategory.clinic => 'clinic',
    FacilityCategory.diagnosticCenter => 'diagnostic_center',
    FacilityCategory.dentalClinic => 'dental_clinic',
    FacilityCategory.physiotherapy => 'physiotherapy',
  };
}

HealthcareFacility facilityFromJson(
  Map<String, dynamic> json, {
  List<String> doctorIds = const [],
}) {
  return HealthcareFacility(
    id: json['id'] as String,
    name: json['name'] as String,
    category: facilityCategoryFromApi((json['category'] as String?) ?? 'clinic'),
    description: json['description'] as String,
    address: json['address'] as String,
    city: json['city'] as String,
    distanceKm: (json['distance_km'] as num).toDouble(),
    rating: (json['rating'] as num).toDouble(),
    operatingHours: json['operating_hours'] as String,
    phone: json['phone'] as String,
    services: (json['services'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    specialties: (json['specialties'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    doctorIds: doctorIds,
    amenities: (json['amenities'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
  );
}

HealthMetricType healthMetricFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'heart_rate' => HealthMetricType.heartRate,
    'blood_pressure' => HealthMetricType.bloodPressure,
    'weight' => HealthMetricType.weight,
    'blood_oxygen' => HealthMetricType.bloodOxygen,
    'temperature' => HealthMetricType.temperature,
    'glucose' => HealthMetricType.glucose,
    _ => HealthMetricType.heartRate,
  };
}

String healthMetricToApi(HealthMetricType metric) {
  return switch (metric) {
    HealthMetricType.heartRate => 'heart_rate',
    HealthMetricType.bloodPressure => 'blood_pressure',
    HealthMetricType.weight => 'weight',
    HealthMetricType.bloodOxygen => 'blood_oxygen',
    HealthMetricType.temperature => 'temperature',
    HealthMetricType.glucose => 'glucose',
  };
}

HealthReading healthReadingFromJson(
  Map<String, dynamic> json,
  String patientId,
) {
  return HealthReading(
    id: json['id'] as String,
    patientId: patientId,
    metricType: healthMetricFromApi(json['metric_type'] as String),
    value: (json['value'] as num).toDouble(),
    secondaryValue: (json['secondary_value'] as num?)?.toDouble(),
    unit: json['unit'] as String,
    source: (json['source'] as String?) ?? 'self_reported',
    measurementContext: json['measurement_context'] as String?,
    notes: json['notes'] as String?,
    measuredAt: DateTime.parse(json['measured_at'] as String).toLocal(),
  );
}

HealthArticle articleFromJson(Map<String, dynamic> json) {
  return HealthArticle(
    id: json['id'] as String,
    category: (json['category_name'] as String?) ?? 'Wellness',
    title: json['title'] as String,
    summary: json['summary'] as String,
    content: json['content'] as String,
    authorName: json['author_name'] as String,
    readingTimeMinutes: (json['reading_time_minutes'] as num).toInt(),
    publishedAt: DateTime.parse(json['published_at'] as String).toLocal(),
    isFeatured: (json['is_featured'] as bool?) ?? false,
    isBookmarked: (json['is_bookmarked'] as bool?) ?? false,
  );
}

NotificationType notificationTypeFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'appointment' || 'appointment_reminder' => NotificationType.appointmentReminder,
    'medication' || 'medication_reminder' => NotificationType.medicationReminder,
    'consultation' => NotificationType.consultation,
    'medical_record' => NotificationType.medicalRecord,
    'account' => NotificationType.account,
    _ => NotificationType.system,
  };
}

AppNotification notificationFromJson(
  Map<String, dynamic> json,
  String patientId,
) {
  return AppNotification(
    id: json['id'] as String,
    patientId: patientId,
    title: json['title'] as String,
    body: json['message'] as String,
    type: notificationTypeFromApi((json['category'] as String?) ?? 'system'),
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    isRead: (json['is_read'] as bool?) ?? false,
    targetRoute: json['action_route'] as String?,
  );
}

VisitType visitTypeFromApi(String raw) {
  return raw.toLowerCase() == 'in_person' ? VisitType.inPerson : VisitType.video;
}

String visitTypeToApi(VisitType visitType) {
  return visitType == VisitType.inPerson ? 'in_person' : 'video';
}

AppointmentStatus appointmentStatusFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'confirmed' => AppointmentStatus.confirmed,
    'in_progress' => AppointmentStatus.inProgress,
    'completed' => AppointmentStatus.completed,
    'cancelled' => AppointmentStatus.cancelled,
    _ => AppointmentStatus.confirmed,
  };
}

Appointment appointmentFromJson(Map<String, dynamic> json) {
  return Appointment(
    id: json['id'] as String,
    patientId: (json['patient_id'] as String?) ?? '',
    doctorId: json['doctor_id'] as String,
    doctorName: json['doctor_name'] as String,
    doctorSpecialty: json['doctor_specialty'] as String,
    scheduledAt: DateTime.parse(json['scheduled_at'] as String).toLocal(),
    visitType: visitTypeFromApi((json['visit_type'] as String?) ?? 'video'),
    status: appointmentStatusFromApi((json['status'] as String?) ?? 'confirmed'),
    reason: (json['reason'] as String?) ?? '',
    feeAmount: (json['fee_amount'] as num?)?.toDouble() ?? 0.0,
  );
}

DoseTimeSlot doseTimeSlotFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'morning' => DoseTimeSlot.morning,
    'afternoon' => DoseTimeSlot.afternoon,
    'evening' => DoseTimeSlot.evening,
    'bedtime' => DoseTimeSlot.bedtime,
    _ => DoseTimeSlot.morning,
  };
}

MedicationSchedule medicationScheduleFromJson(Map<String, dynamic> json) {
  return MedicationSchedule(
    id: json['id'] as String,
    patientId: (json['patient_id'] as String?) ?? '',
    medicationName: json['medication_name'] as String,
    dosage: json['dosage'] as String,
    timeSlot: doseTimeSlotFromApi((json['time_slot'] as String?) ?? 'morning'),
    scheduledTimeLabel: json['scheduled_time_label'] as String,
    reminderEnabled: (json['reminder_enabled'] as bool?) ?? true,
    takenToday: (json['taken_today'] as bool?) ?? false,
  );
}

RecordCategory recordCategoryFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'prescription' => RecordCategory.prescription,
    'lab_result' => RecordCategory.labResult,
    'imaging' => RecordCategory.imaging,
    'discharge_summary' => RecordCategory.dischargeSummary,
    'visit_summary' => RecordCategory.visitSummary,
    'vaccination' => RecordCategory.vaccination,
    'health_checkup' => RecordCategory.healthCheckup,
    'vitals' => RecordCategory.vitals,
    'medical_certificate' => RecordCategory.medicalCertificate,
    'other' => RecordCategory.other,
    _ => RecordCategory.labResult,
  };
}

String recordCategoryToApi(RecordCategory category) {
  return switch (category) {
    RecordCategory.prescription => 'prescription',
    RecordCategory.labResult => 'lab_result',
    RecordCategory.imaging => 'imaging',
    RecordCategory.dischargeSummary => 'discharge_summary',
    RecordCategory.visitSummary => 'visit_summary',
    RecordCategory.vaccination => 'vaccination',
    RecordCategory.healthCheckup => 'health_checkup',
    RecordCategory.vitals => 'vitals',
    RecordCategory.medicalCertificate => 'medical_certificate',
    RecordCategory.other => 'other',
  };
}

RecordAttachment recordAttachmentFromJson(Map<String, dynamic> json) {
  return RecordAttachment(
    id: (json['id'] as String?) ?? '',
    originalFilename: (json['original_filename'] as String?) ?? 'document.pdf',
    mimeType: (json['mime_type'] as String?) ?? 'application/pdf',
    fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt() ?? 0,
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
  );
}

MedicalRecord medicalRecordFromJson(Map<String, dynamic> json) {
  final rawFindings = json['findings'] as List<dynamic>? ?? const [];
  final findings = rawFindings.whereType<Map<String, dynamic>>().map((f) {
    return RecordFinding(
      label: f['label'] as String,
      value: f['value'] as String,
      unit: f['unit'] as String?,
      referenceRange: f['reference_range'] as String?,
      isAbnormal: (f['is_abnormal'] as bool?) ?? false,
    );
  }).toList();

  final rawAttachments = json['attachments'] as List<dynamic>? ?? const [];
  final attachments = rawAttachments
      .whereType<Map<String, dynamic>>()
      .map(recordAttachmentFromJson)
      .toList();

  final rawTags = json['tags'] as List<dynamic>? ?? const [];
  final tags = rawTags.whereType<String>().toList();

  final rawCreated = json['created_at'] as String?;
  final rawUpdated = json['updated_at'] as String?;

  return MedicalRecord(
    id: json['id'] as String,
    patientId: (json['patient_id'] as String?) ?? '',
    title: json['title'] as String,
    category: recordCategoryFromApi((json['category'] as String?) ?? 'lab_result'),
    providerName: (json['provider_name'] as String?) ?? '',
    facilityName: (json['facility_name'] as String?) ?? 'Patient Uploaded',
    recordedDate: DateTime.parse(json['recorded_date'] as String).toLocal(),
    summary: (json['summary'] as String?) ?? '',
    findings: findings,
    attachmentLabel: json['attachment_label'] as String?,
    notes: (json['notes'] as String?) ?? '',
    tags: tags,
    version: (json['version'] as num?)?.toInt() ?? 1,
    totalSizeBytes: (json['total_size_bytes'] as num?)?.toInt() ?? 0,
    attachments: attachments,
    createdAt: rawCreated != null ? DateTime.tryParse(rawCreated)?.toLocal() : null,
    updatedAt: rawUpdated != null ? DateTime.tryParse(rawUpdated)?.toLocal() : null,
  );
}

Phase6StorageSummary phase6StorageSummaryFromJson(Map<String, dynamic> json) {
  return Phase6StorageSummary(
    quotaBytes: (json['quota_bytes'] as num?)?.toInt() ?? 250000000,
    usedBytes: (json['used_bytes'] as num?)?.toInt() ?? 0,
    activeDocumentBytes: (json['active_document_bytes'] as num?)?.toInt() ?? 0,
    pendingCleanupBytes: (json['pending_cleanup_bytes'] as num?)?.toInt() ?? 0,
    stagedUploadBytes: (json['staged_upload_bytes'] as num?)?.toInt() ?? 0,
    reservedBytes: (json['reserved_bytes'] as num?)?.toInt() ?? 0,
    allocatedBytes: (json['allocated_bytes'] as num?)?.toInt() ?? 0,
    availableBytes: (json['available_bytes'] as num?)?.toInt() ?? 250000000,
    usagePercentage: (json['usage_percentage'] as num?)?.toDouble() ?? 0.0,
    allocatedPercentage: (json['allocated_percentage'] as num?)?.toDouble() ?? 0.0,
    storageStatus: (json['storage_status'] as String?) ?? 'normal',
    activeRecordCount: (json['active_record_count'] as num?)?.toInt() ?? 0,
    activeAttachmentCount: (json['active_attachment_count'] as num?)?.toInt() ?? 0,
    pendingDeletionCount: (json['pending_deletion_count'] as num?)?.toInt() ?? 0,
    incompleteUploadCount: (json['incomplete_upload_count'] as num?)?.toInt() ?? 0,
  );
}

StorageBreakdownItem storageBreakdownItemFromJson(Map<String, dynamic> json) {
  return StorageBreakdownItem(
    key: (json['key'] as String?) ?? '',
    label: (json['label'] as String?) ?? '',
    bytesUsed: (json['bytes_used'] as num?)?.toInt() ?? 0,
    percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
    documentCount: (json['document_count'] as num?)?.toInt() ?? 0,
  );
}

DeletionRequestStatus deletionRequestStatusFromJson(Map<String, dynamic> json) {
  final rawCompleted = json['completed_at'] as String?;
  return DeletionRequestStatus(
    requestId: (json['request_id'] as String?) ?? '',
    recordId: (json['record_id'] as String?) ?? '',
    recordTitle: (json['record_title'] as String?) ?? '',
    status: (json['status'] as String?) ?? 'pending',
    stagedDocuments: (json['staged_documents'] as num?)?.toInt() ?? 0,
    deletedDocuments: (json['deleted_documents'] as num?)?.toInt() ?? 0,
    remainingDocuments: (json['remaining_documents'] as num?)?.toInt() ?? 0,
    stagedBytes: (json['staged_bytes'] as num?)?.toInt() ?? 0,
    releasedBytes: (json['released_bytes'] as num?)?.toInt() ?? 0,
    remainingBytes: (json['remaining_bytes'] as num?)?.toInt() ?? 0,
    requestedAt: DateTime.parse(json['requested_at'] as String).toLocal(),
    completedAt: rawCompleted != null ? DateTime.tryParse(rawCompleted)?.toLocal() : null,
  );
}

IncompleteUploadSession incompleteUploadSessionFromJson(Map<String, dynamic> json) {
  final rawFiles = json['files'] as List<dynamic>? ?? const [];
  final files = rawFiles.whereType<Map<String, dynamic>>().map((f) {
    return IncompleteUploadFile(
      id: (f['id'] as String?) ?? '',
      clientAttachmentId: (f['client_attachment_id'] as String?) ?? '',
      fileName: (f['file_name'] as String?) ?? '',
      mimeType: (f['mime_type'] as String?) ?? 'application/pdf',
      fileSizeBytes: (f['file_size_bytes'] as num?)?.toInt() ?? 0,
      displayOrder: (f['display_order'] as num?)?.toInt() ?? 0,
      status: (f['status'] as String?) ?? 'staged',
    );
  }).toList();

  return IncompleteUploadSession(
    id: (json['id'] as String?) ?? '',
    clientSubmissionId: (json['client_submission_id'] as String?) ?? '',
    expectedAttachmentCount:
        (json['expected_attachment_count'] as num?)?.toInt() ?? 1,
    status: (json['status'] as String?) ?? 'created',
    reservedBytes: (json['reserved_bytes'] as num?)?.toInt() ?? 0,
    expiresAt: DateTime.parse(json['expires_at'] as String).toLocal(),
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    files: files,
  );
}

AttachmentAccessInfo attachmentAccessInfoFromJson(Map<String, dynamic> json) {
  return AttachmentAccessInfo(
    attachmentId: (json['attachment_id'] as String?) ?? '',
    originalFilename: (json['original_filename'] as String?) ?? '',
    mimeType: (json['mime_type'] as String?) ?? 'application/pdf',
    fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt() ?? 0,
    accessUrl: (json['access_url'] as String?) ?? '',
    expiresIn: (json['expires_in'] as num?)?.toInt() ?? 300,
    expiresAt: DateTime.parse(json['expires_at'] as String).toLocal(),
  );
}

MessageSender messageSenderFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'patient' => MessageSender.patient,
    'doctor' => MessageSender.doctor,
    _ => MessageSender.system,
  };
}

ConsultationMessage consultationMessageFromJson(Map<String, dynamic> json) {
  return ConsultationMessage(
    id: json['id'] as String,
    appointmentId: json['appointment_id'] as String,
    sender: messageSenderFromApi((json['sender'] as String?) ?? 'system'),
    senderName: json['sender_name'] as String,
    content: json['content'] as String,
    sentAt: DateTime.parse(json['sent_at'] as String).toLocal(),
  );
}

PrescriptionStatus prescriptionStatusFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'active' => PrescriptionStatus.active,
    'refill_requested' => PrescriptionStatus.refillRequested,
    'completed' => PrescriptionStatus.completed,
    'expired' => PrescriptionStatus.expired,
    _ => PrescriptionStatus.active,
  };
}

Prescription prescriptionFromJson(Map<String, dynamic> json) {
  return Prescription(
    id: json['id'] as String,
    patientId: (json['patient_id'] as String?) ?? '',
    doctorName: json['doctor_name'] as String,
    medicationName: json['medication_name'] as String,
    dosage: json['dosage'] as String,
    frequency: json['frequency'] as String,
    instructions: json['instructions'] as String,
    refillsRemaining: (json['refills_remaining'] as num).toInt(),
    status: prescriptionStatusFromApi((json['status'] as String?) ?? 'active'),
    issuedDate: DateTime.parse(json['issued_date'] as String).toLocal(),
    expiryDate: DateTime.parse(json['expiry_date'] as String).toLocal(),
  );
}

PaymentMethod paymentMethodFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'card' => PaymentMethod.card,
    'upi' => PaymentMethod.upi,
    'insurance' => PaymentMethod.insurance,
    _ => PaymentMethod.card,
  };
}

String paymentMethodToApi(PaymentMethod method) {
  return switch (method) {
    PaymentMethod.card => 'card',
    PaymentMethod.upi => 'upi',
    PaymentMethod.insurance => 'insurance',
  };
}

PaymentStatus paymentStatusFromApi(String raw) {
  return switch (raw.toLowerCase()) {
    'paid' => PaymentStatus.paid,
    'pending' => PaymentStatus.pending,
    'refunded' => PaymentStatus.refunded,
    _ => PaymentStatus.paid,
  };
}

PaymentInvoice paymentInvoiceFromJson(Map<String, dynamic> json) {
  return PaymentInvoice(
    id: json['id'] as String,
    patientId: (json['patient_id'] as String?) ?? '',
    appointmentId: json['appointment_id'] as String,
    title: json['title'] as String,
    doctorName: json['doctor_name'] as String,
    amount: (json['amount'] as num).toDouble(),
    method: paymentMethodFromApi((json['method'] as String?) ?? 'card'),
    status: paymentStatusFromApi((json['status'] as String?) ?? 'paid'),
    issuedAt: DateTime.parse(json['issued_at'] as String).toLocal(),
    methodDetail: json['method_detail'] as String?,
  );
}

FaqItem faqItemFromJson(Map<String, dynamic> json) {
  return FaqItem(
    id: json['id'] as String,
    category: json['category'] as String,
    question: json['question'] as String,
    answer: json['answer'] as String,
  );
}

SupportTicket supportTicketFromJson(Map<String, dynamic> json) {
  return SupportTicket(
    id: json['id'] as String,
    subject: json['subject'] as String,
    category: json['category'] as String,
    message: json['message'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
  );
}
