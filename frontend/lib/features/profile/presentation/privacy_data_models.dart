import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class PrivacyPreferencesData {
  const PrivacyPreferencesData({
    this.optionalAnalytics = false,
    this.personalizedExperience = false,
    this.diagnosticReports = false,
  });

  static const String storageKey = 'healora_privacy_prefs_v1';
  static const String historyStorageKey = 'healora_privacy_history_v1';
  static const String exportsStorageKey = 'healora_data_exports_v1';
  static const String cacheMbStorageKey = 'healora_local_cache_mb_v1';

  final bool optionalAnalytics;
  final bool personalizedExperience;
  final bool diagnosticReports;

  PrivacyPreferencesData copyWith({
    bool? optionalAnalytics,
    bool? personalizedExperience,
    bool? diagnosticReports,
  }) {
    return PrivacyPreferencesData(
      optionalAnalytics: optionalAnalytics ?? this.optionalAnalytics,
      personalizedExperience:
          personalizedExperience ?? this.personalizedExperience,
      diagnosticReports: diagnosticReports ?? this.diagnosticReports,
    );
  }

  Map<String, dynamic> toJson() => {
        'optionalAnalytics': optionalAnalytics,
        'personalizedExperience': personalizedExperience,
        'diagnosticReports': diagnosticReports,
      };

  factory PrivacyPreferencesData.fromJson(Map<String, dynamic> json) {
    return PrivacyPreferencesData(
      optionalAnalytics: (json['optionalAnalytics'] as bool?) ?? false,
      personalizedExperience:
          (json['personalizedExperience'] as bool?) ?? false,
      diagnosticReports: (json['diagnosticReports'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PrivacyPreferencesData &&
        other.optionalAnalytics == optionalAnalytics &&
        other.personalizedExperience == personalizedExperience &&
        other.diagnosticReports == diagnosticReports;
  }

  @override
  int get hashCode =>
      Object.hash(optionalAnalytics, personalizedExperience, diagnosticReports);
}

class PrivacyPreferenceHistoryItem {
  const PrivacyPreferenceHistoryItem({
    required this.title,
    required this.enabled,
    required this.dateLabel,
    this.policyVersion = 'Policy v2.1',
  });

  final String title;
  final bool enabled;
  final String dateLabel;
  final String policyVersion;

  Map<String, dynamic> toJson() => {
        'title': title,
        'enabled': enabled,
        'dateLabel': dateLabel,
        'policyVersion': policyVersion,
      };

  factory PrivacyPreferenceHistoryItem.fromJson(Map<String, dynamic> json) {
    return PrivacyPreferenceHistoryItem(
      title: (json['title'] as String?) ?? '',
      enabled: (json['enabled'] as bool?) ?? false,
      dateLabel: (json['dateLabel'] as String?) ?? '',
      policyVersion: (json['policyVersion'] as String?) ?? 'Policy v2.1',
    );
  }
}

enum ExportFormat {
  zip(
    'ZIP Archive (JSON + Attachments)',
    'Recommended. Structured data and uploaded documents.',
    'ZIP Archive',
  ),
  csv(
    'CSV Tables',
    'Suitable for tabular health readings and appointments.',
    'CSV Tables',
  ),
  pdf(
    'PDF Summary',
    'Readable summary of key profile and health records.',
    'PDF Summary',
  );

  const ExportFormat(this.title, this.subtitle, this.shortLabel);

  final String title;
  final String subtitle;
  final String shortLabel;
}

enum ExportStatus { ready, expired }

class DataExportRecord {
  const DataExportRecord({
    required this.id,
    required this.formatLabel,
    required this.sizeLabel,
    required this.requestedDate,
    required this.expiresLabel,
    required this.categoriesCount,
    this.status = ExportStatus.ready,
  });

  final String id;
  final String formatLabel;
  final String sizeLabel;
  final String requestedDate;
  final String expiresLabel;
  final int categoriesCount;
  final ExportStatus status;

  Map<String, dynamic> toJson() => {
        'id': id,
        'formatLabel': formatLabel,
        'sizeLabel': sizeLabel,
        'requestedDate': requestedDate,
        'expiresLabel': expiresLabel,
        'categoriesCount': categoriesCount,
        'status': status.name,
      };

  factory DataExportRecord.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status'] as String?;
    return DataExportRecord(
      id: (json['id'] as String?) ?? '',
      formatLabel: (json['formatLabel'] as String?) ?? 'ZIP Archive',
      sizeLabel: (json['sizeLabel'] as String?) ?? '4.8 MB',
      requestedDate: (json['requestedDate'] as String?) ?? '',
      expiresLabel: (json['expiresLabel'] as String?) ?? '',
      categoriesCount: (json['categoriesCount'] as int?) ?? 10,
      status: statusStr == ExportStatus.expired.name
          ? ExportStatus.expired
          : ExportStatus.ready,
    );
  }
}

enum PermissionAccessStatus {
  allowed('Allowed'),
  limited('Limited Access'),
  denied('Denied'),
  restricted('Restricted'),
  notAvailable('Not Available');

  const PermissionAccessStatus(this.label);

  final String label;
}

class AppPermissionInfo {
  const AppPermissionInfo({
    required this.id,
    required this.title,
    required this.shortSummary,
    required this.detailDescription,
    required this.status,
    this.hasNotificationShortcut = false,
  });

  final String id;
  final String title;
  final String shortSummary;
  final String detailDescription;
  final PermissionAccessStatus status;
  final bool hasNotificationShortcut;
}

Future<PrivacyPreferencesData> loadPrivacyPreferences() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(PrivacyPreferencesData.storageKey);
  if (raw != null && raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PrivacyPreferencesData.fromJson(decoded);
      }
    } catch (_) {}
  }
  return const PrivacyPreferencesData();
}

Future<void> savePrivacyPreferences(PrivacyPreferencesData data) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    PrivacyPreferencesData.storageKey,
    jsonEncode(data.toJson()),
  );
}

Future<List<PrivacyPreferenceHistoryItem>> loadPrivacyHistory() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(PrivacyPreferencesData.historyStorageKey);
  if (raw == null || raw.isEmpty) return [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PrivacyPreferenceHistoryItem.fromJson)
          .toList();
    }
  } catch (_) {}
  return [];
}

Future<void> appendPrivacyHistory(
  List<PrivacyPreferenceHistoryItem> entries,
) async {
  if (entries.isEmpty) return;
  final existing = await loadPrivacyHistory();
  final combined = [...entries, ...existing];
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    PrivacyPreferencesData.historyStorageKey,
    jsonEncode(combined.map((e) => e.toJson()).toList()),
  );
}

Future<List<DataExportRecord>> loadDataExports() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(PrivacyPreferencesData.exportsStorageKey);
  if (raw == null || raw.isEmpty) return [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(DataExportRecord.fromJson)
          .toList();
    }
  } catch (_) {}
  return [];
}

Future<void> saveDataExportRecord(DataExportRecord record) async {
  final existing = await loadDataExports();
  final updated = [record, ...existing];
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    PrivacyPreferencesData.exportsStorageKey,
    jsonEncode(updated.map((e) => e.toJson()).toList()),
  );
}
