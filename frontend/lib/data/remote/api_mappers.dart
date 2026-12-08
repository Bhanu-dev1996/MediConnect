import 'package:mediconnect/domain/models/app_notification.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/domain/models/patient.dart';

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
