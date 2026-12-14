import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AllergyDetail {
  const AllergyDetail({
    required this.name,
    this.category = 'Environmental',
    this.reaction = 'Sneezing',
    this.severity = 'Mild',
    this.notes = '',
  });

  final String name;
  final String category;
  final String reaction;
  final String severity;
  final String notes;

  Map<String, dynamic> toJson() => {
        'name': name,
        'category': category,
        'reaction': reaction,
        'severity': severity,
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory AllergyDetail.fromJson(Map<String, dynamic> json) => AllergyDetail(
        name: json['name'] as String? ?? '',
        category: json['category'] as String? ?? 'Environmental',
        reaction: json['reaction'] as String? ?? 'Mild reaction',
        severity: json['severity'] as String? ?? 'Mild',
        notes: json['notes'] as String? ?? '',
      );
}

class ConditionItem {
  const ConditionItem({
    required this.name,
    required this.reportedSince,
    this.status = 'Ongoing',
    this.notes = '',
  });

  final String name;
  final String reportedSince;
  final String status;
  final String notes;

  Map<String, dynamic> toJson() => {
        'name': name,
        'reportedSince': reportedSince,
        'status': status,
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory ConditionItem.fromJson(Map<String, dynamic> json) => ConditionItem(
        name: json['name'] as String? ?? '',
        reportedSince: json['reportedSince'] as String? ?? '2024',
        status: json['status'] as String? ?? 'Ongoing',
        notes: json['notes'] as String? ?? '',
      );
}

class SurgeryItem {
  const SurgeryItem({
    required this.name,
    required this.year,
    this.hospital = '',
    this.notes = '',
  });

  final String name;
  final String year;
  final String hospital;
  final String notes;

  Map<String, dynamic> toJson() => {
        'name': name,
        'year': year,
        if (hospital.isNotEmpty) 'hospital': hospital,
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory SurgeryItem.fromJson(Map<String, dynamic> json) => SurgeryItem(
        name: json['name'] as String? ?? '',
        year: json['year'] as String? ?? '2020',
        hospital: json['facility'] as String? ??
            json['hospital'] as String? ??
            '',
        notes: json['notes'] as String? ?? '',
      );
}

class FamilyHistoryItem {
  const FamilyHistoryItem({
    required this.condition,
    required this.relationship,
    this.notes = '',
  });

  final String condition;
  final String relationship;
  final String notes;

  String get relationCategory {
    final match = RegExp(r'\(([^)]+)\)\s*$').firstMatch(relationship.trim());
    if (match != null) return match.group(1)!.trim();
    final lower = relationship.toLowerCase();
    if (lower.contains('grand')) return 'Grandparent';
    if (lower.contains('father') ||
        lower.contains('mother') ||
        lower.contains('parent')) {
      return 'Parent';
    }
    if (lower.contains('brother') ||
        lower.contains('sister') ||
        lower.contains('sibling')) {
      return 'Sibling';
    }
    return 'Relative';
  }

  String get relationDisplay =>
      relationship.replaceFirst(RegExp(r'\s*\([^)]+\)\s*$'), '').trim();

  Map<String, dynamic> toJson() => {
        'condition': condition,
        'relationship': relationship,
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory FamilyHistoryItem.fromJson(Map<String, dynamic> json) =>
      FamilyHistoryItem(
        condition: json['condition'] as String? ?? '',
        relationship: json['relationship'] as String? ?? 'Parent',
        notes: json['notes'] as String? ?? '',
      );
}

class HealthProfileData {
  const HealthProfileData({
    required this.heightCm,
    required this.weightKg,
    required this.lastUpdatedIso,
    required this.allergyMeta,
    required this.conditions,
    required this.surgeries,
    required this.familyHistory,
    required this.physicalActivity,
    required this.smokingStatus,
    required this.alcoholConsumption,
    required this.dietaryPreference,
    required this.averageSleep,
    this.noKnownAllergiesConfirmed = false,
    this.conditionsReportingStatus = 'yes',
    this.surgeriesReportingStatus = 'yes',
    this.familyReportingStatus = 'yes',
    this.lifestyleNotes = '',
  });

  final double? heightCm;
  final double? weightKg;
  final String lastUpdatedIso;
  final Map<String, AllergyDetail> allergyMeta;
  final List<ConditionItem> conditions;
  final List<SurgeryItem> surgeries;
  final List<FamilyHistoryItem> familyHistory;
  final String physicalActivity;
  final String smokingStatus;
  final String alcoholConsumption;
  final String dietaryPreference;
  final String averageSleep;
  final bool noKnownAllergiesConfirmed;
  final String conditionsReportingStatus; // 'yes' | 'none' | 'not_provided'
  final String surgeriesReportingStatus;  // 'yes' | 'none' | 'not_provided'
  final String familyReportingStatus;     // 'yes' | 'none' | 'not_provided'
  final String lifestyleNotes;

  double? get bmi {
    final h = heightCm;
    final w = weightKg;
    if (h == null || w == null || h <= 0 || w <= 0) return null;
    final hMeters = h / 100.0;
    return w / (hMeters * hMeters);
  }

  HealthProfileData copyWith({
    double? heightCm,
    bool clearHeight = false,
    double? weightKg,
    bool clearWeight = false,
    String? lastUpdatedIso,
    Map<String, AllergyDetail>? allergyMeta,
    List<ConditionItem>? conditions,
    List<SurgeryItem>? surgeries,
    List<FamilyHistoryItem>? familyHistory,
    String? physicalActivity,
    String? smokingStatus,
    String? alcoholConsumption,
    String? dietaryPreference,
    String? averageSleep,
    bool? noKnownAllergiesConfirmed,
    String? conditionsReportingStatus,
    String? surgeriesReportingStatus,
    String? familyReportingStatus,
    String? lifestyleNotes,
  }) {
    return HealthProfileData(
      heightCm: clearHeight ? null : (heightCm ?? this.heightCm),
      weightKg: clearWeight ? null : (weightKg ?? this.weightKg),
      lastUpdatedIso: lastUpdatedIso ?? this.lastUpdatedIso,
      allergyMeta: allergyMeta ?? this.allergyMeta,
      conditions: conditions ?? this.conditions,
      surgeries: surgeries ?? this.surgeries,
      familyHistory: familyHistory ?? this.familyHistory,
      physicalActivity: physicalActivity ?? this.physicalActivity,
      smokingStatus: smokingStatus ?? this.smokingStatus,
      alcoholConsumption: alcoholConsumption ?? this.alcoholConsumption,
      dietaryPreference: dietaryPreference ?? this.dietaryPreference,
      averageSleep: averageSleep ?? this.averageSleep,
      noKnownAllergiesConfirmed:
          noKnownAllergiesConfirmed ?? this.noKnownAllergiesConfirmed,
      conditionsReportingStatus:
          conditionsReportingStatus ?? this.conditionsReportingStatus,
      surgeriesReportingStatus:
          surgeriesReportingStatus ?? this.surgeriesReportingStatus,
      familyReportingStatus:
          familyReportingStatus ?? this.familyReportingStatus,
      lifestyleNotes: lifestyleNotes ?? this.lifestyleNotes,
    );
  }

  factory HealthProfileData.defaults() => HealthProfileData(
        heightCm: 178,
        weightKg: 72.5,
        lastUpdatedIso: DateTime.now().toIso8601String(),
        allergyMeta: const {
          'Dust Mites': AllergyDetail(
            name: 'Dust Mites',
            category: 'Environmental',
            reaction: 'Sneezing',
            severity: 'Mild',
          ),
          'Penicillin': AllergyDetail(
            name: 'Penicillin',
            category: 'Medication',
            reaction: 'Skin rash',
            severity: 'Moderate',
          ),
        },
        conditions: const [
          ConditionItem(
            name: 'Seasonal allergic rhinitis',
            reportedSince: '2022',
          ),
        ],
        surgeries: const [
          SurgeryItem(name: 'Appendectomy', year: '2018'),
        ],
        familyHistory: const [
          FamilyHistoryItem(
            condition: 'Hypertension',
            relationship: 'Father (Parent)',
          ),
        ],
        physicalActivity: 'Moderately active',
        smokingStatus: 'Never smoked',
        alcoholConsumption: 'Occasionally',
        dietaryPreference: 'No specific preference',
        averageSleep: '7–8 hours',
      );

  Map<String, dynamic> toJson() => {
        'heightCm': heightCm,
        'weightKg': weightKg,
        'lastUpdatedIso': lastUpdatedIso,
        'allergyMeta': allergyMeta.map((k, v) => MapEntry(k, v.toJson())),
        'conditions': conditions.map((c) => c.toJson()).toList(),
        'surgeries': surgeries.map((s) => s.toJson()).toList(),
        'familyHistory': familyHistory.map((f) => f.toJson()).toList(),
        'physicalActivity': physicalActivity,
        'smokingStatus': smokingStatus,
        'alcoholConsumption': alcoholConsumption,
        'dietaryPreference': dietaryPreference,
        'averageSleep': averageSleep,
        'noKnownAllergiesConfirmed': noKnownAllergiesConfirmed,
        'conditionsReportingStatus': conditionsReportingStatus,
        'surgeriesReportingStatus': surgeriesReportingStatus,
        'familyReportingStatus': familyReportingStatus,
        if (lifestyleNotes.isNotEmpty) 'lifestyleNotes': lifestyleNotes,
      };

  factory HealthProfileData.fromJson(Map<String, dynamic> json) {
    final defaults = HealthProfileData.defaults();
    final rawMeta = json['allergyMeta'] as Map<String, dynamic>?;
    final parsedMeta = <String, AllergyDetail>{};
    if (rawMeta != null) {
      rawMeta.forEach((k, v) {
        if (v is Map<String, dynamic>) {
          parsedMeta[k] = AllergyDetail.fromJson(v);
        }
      });
    }
    return HealthProfileData(
      heightCm: json.containsKey('heightCm')
          ? (json['heightCm'] as num?)?.toDouble()
          : defaults.heightCm,
      weightKg: json.containsKey('weightKg')
          ? (json['weightKg'] as num?)?.toDouble()
          : defaults.weightKg,
      lastUpdatedIso:
          json['lastUpdatedIso'] as String? ?? defaults.lastUpdatedIso,
      allergyMeta: parsedMeta.isEmpty ? defaults.allergyMeta : parsedMeta,
      conditions: (json['conditions'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(ConditionItem.fromJson)
              .toList() ??
          defaults.conditions,
      surgeries: (json['surgeries'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(SurgeryItem.fromJson)
              .toList() ??
          defaults.surgeries,
      familyHistory: (json['familyHistory'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(FamilyHistoryItem.fromJson)
              .toList() ??
          defaults.familyHistory,
      physicalActivity:
          json['physicalActivity'] as String? ?? defaults.physicalActivity,
      smokingStatus:
          json['smokingStatus'] as String? ?? defaults.smokingStatus,
      alcoholConsumption:
          json['alcoholConsumption'] as String? ?? defaults.alcoholConsumption,
      dietaryPreference:
          json['dietaryPreference'] as String? ?? defaults.dietaryPreference,
      averageSleep: json['averageSleep'] as String? ?? defaults.averageSleep,
      noKnownAllergiesConfirmed:
          json['noKnownAllergiesConfirmed'] as bool? ?? false,
      conditionsReportingStatus:
          json['conditionsReportingStatus'] as String? ?? 'yes',
      surgeriesReportingStatus:
          json['surgeriesReportingStatus'] as String? ?? 'yes',
      familyReportingStatus:
          json['familyReportingStatus'] as String? ?? 'yes',
      lifestyleNotes: json['lifestyleNotes'] as String? ?? '',
    );
  }

  static Future<HealthProfileData> loadForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('healora_health_profile_$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        return HealthProfileData.fromJson(decoded);
      } catch (_) {}
    }
    return HealthProfileData.defaults();
  }

  static Future<HealthProfileData> saveForUser(
    String userId,
    HealthProfileData data,
  ) async {
    final stamped = data.copyWith(
      lastUpdatedIso: DateTime.now().toIso8601String(),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'healora_health_profile_$userId',
      jsonEncode(stamped.toJson()),
    );
    return stamped;
  }
}

const List<String> kHealthBloodGroups = [
  'A+',
  'A-',
  'B+',
  'B-',
  'AB+',
  'AB-',
  'O+',
  'O-',
];

const List<String> kAllBloodGroupChoices = [
  ...kHealthBloodGroups,
  'Unknown',
  'Prefer not to provide',
];
