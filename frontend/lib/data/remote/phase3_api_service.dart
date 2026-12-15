import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/profile/presentation/addresses_data.dart';
import 'package:mediconnect/features/profile/presentation/addresses_sheets.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_data.dart';
import 'package:mediconnect/features/profile/presentation/health_profile_data.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_data.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_models.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/ticket_details_subscreens.dart';

const bool kUseMockData = bool.fromEnvironment(
  'USE_MOCK_DATA',
  defaultValue: false,
);

final phase3ApiServiceProvider = Provider<Phase3ApiService>(
  (ref) => Phase3ApiService(ref.watch(apiClientProvider)),
);

class Phase3ApiService {
  Phase3ApiService(this._client);

  final ApiClient _client;

  // ---------------- Profile Completion ----------------

  Future<int?> fetchProfileCompletionPercent() async {
    if (kUseMockData) return null;
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/profile/completion',
      );
      return res.data?['percent'] as int?;
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  // ---------------- Health Profile ----------------

  Future<({HealthProfileData data, String bloodGroup, int version})>
      fetchHealthProfile() async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>('/health-profile');
      final json = res.data ?? const {};
      final allergiesList = (json['allergies'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AllergyDetail.fromJson)
          .toList();
      final allergyMeta = <String, AllergyDetail>{
        for (final a in allergiesList)
          if (a.name.trim().isNotEmpty) a.name.trim(): a,
      };
      final conditions = (json['conditions'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (c) => ConditionItem(
              name: c['name'] as String? ?? '',
              reportedSince: c['reported_since'] as String? ??
                  c['reportedSince'] as String? ??
                  '2024',
              status: c['status'] as String? ?? 'Ongoing',
              notes: c['notes'] as String? ?? '',
            ),
          )
          .toList();
      final surgeries = (json['surgeries'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (s) => SurgeryItem(
              name: s['name'] as String? ?? '',
              year: s['year'] as String? ?? '2020',
              hospital: s['hospital'] as String? ?? '',
              notes: s['notes'] as String? ?? '',
            ),
          )
          .toList();
      final familyHistory =
          (json['family_history'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(FamilyHistoryItem.fromJson)
              .toList();

      final data = HealthProfileData(
        heightCm: (json['height_cm'] as num?)?.toDouble(),
        weightKg: (json['weight_kg'] as num?)?.toDouble(),
        lastUpdatedIso: (json['last_updated'] as String?) ??
            DateTime.now().toIso8601String(),
        allergyMeta: allergyMeta,
        conditions: conditions,
        surgeries: surgeries,
        familyHistory: familyHistory,
        physicalActivity:
            json['physical_activity'] as String? ?? 'Prefer not to say',
        smokingStatus: json['smoking_status'] as String? ?? 'Prefer not to say',
        alcoholConsumption:
            json['alcohol_consumption'] as String? ?? 'Prefer not to say',
        dietaryPreference:
            json['dietary_preference'] as String? ?? 'Prefer not to say',
        averageSleep: json['average_sleep'] as String? ?? 'Prefer not to say',
        noKnownAllergiesConfirmed:
            json['no_known_allergies_confirmed'] as bool? ?? false,
        conditionsReportingStatus:
            json['conditions_reporting_status'] as String? ?? 'not_provided',
        surgeriesReportingStatus:
            json['surgeries_reporting_status'] as String? ?? 'not_provided',
        familyReportingStatus:
            json['family_reporting_status'] as String? ?? 'not_provided',
        lifestyleNotes: json['lifestyle_notes'] as String? ?? '',
      );
      return (
        data: data,
        bloodGroup: json['blood_group'] as String? ?? 'O+',
        version: json['version'] as int? ?? 1,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<HealthProfileData> saveHealthProfile({
    required String bloodGroup,
    required HealthProfileData data,
    required List<AllergyDetail> allergies,
  }) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '/health-profile',
        data: {
          'blood_group': bloodGroup,
          'height_cm': data.heightCm,
          'weight_kg': data.weightKg,
          'no_known_allergies_confirmed': data.noKnownAllergiesConfirmed,
          'allergies': allergies
              .map(
                (a) => {
                  'name': a.name,
                  'category': a.category,
                  'reaction': a.reaction,
                  'severity': a.severity,
                  'notes': a.notes,
                },
              )
              .toList(),
          'conditions_reporting_status': data.conditionsReportingStatus,
          'conditions': data.conditions
              .map(
                (c) => {
                  'name': c.name,
                  'reported_since': c.reportedSince,
                  'status': c.status,
                  'notes': c.notes,
                },
              )
              .toList(),
          'surgeries_reporting_status': data.surgeriesReportingStatus,
          'surgeries': data.surgeries
              .map(
                (s) => {
                  'name': s.name,
                  'year': s.year,
                  'hospital': s.hospital,
                  'notes': s.notes,
                },
              )
              .toList(),
          'family_reporting_status': data.familyReportingStatus,
          'family_history': data.familyHistory
              .map(
                (f) => {
                  'condition': f.condition,
                  'relationship': f.relationship,
                  'notes': f.notes,
                },
              )
              .toList(),
          'physical_activity': data.physicalActivity,
          'smoking_status': data.smokingStatus,
          'alcohol_consumption': data.alcoholConsumption,
          'dietary_preference': data.dietaryPreference,
          'average_sleep': data.averageSleep,
          'lifestyle_notes': data.lifestyleNotes,
        },
      );
      final updatedIso = (res.data?['last_updated'] as String?) ??
          DateTime.now().toIso8601String();
      return data.copyWith(lastUpdatedIso: updatedIso);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  // ---------------- Emergency Contacts ----------------

  EmergencyContactItem _contactFromApi(Map<String, dynamic> json) {
    return EmergencyContactItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      relationship: json['relationship'] as String? ?? 'Friend',
      phone: json['phone'] as String? ?? '',
      alternatePhone: json['alternate_phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      isPrimary: json['is_primary'] as bool? ?? false,
    );
  }

  Map<String, dynamic> _contactToApi(EmergencyContactItem item) => {
        'name': item.name,
        'relationship': item.relationship,
        'phone': item.phone,
        'alternate_phone': item.alternatePhone,
        'email': item.email,
        'notes': item.notes,
        'is_primary': item.isPrimary,
      };

  Future<List<EmergencyContactItem>> fetchEmergencyContacts() async {
    try {
      final res = await _client.dio.get<List<dynamic>>('/emergency-contacts');
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_contactFromApi)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<EmergencyContactItem> createEmergencyContact(
    EmergencyContactItem item,
  ) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/emergency-contacts',
        data: _contactToApi(item),
      );
      return _contactFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<EmergencyContactItem> updateEmergencyContact(
    EmergencyContactItem item,
  ) async {
    try {
      final res = await _client.dio.patch<Map<String, dynamic>>(
        '/emergency-contacts/${item.id}',
        data: _contactToApi(item),
      );
      return _contactFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> deleteEmergencyContact(String id) async {
    try {
      await _client.dio.delete<void>('/emergency-contacts/$id');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<EmergencyContactItem> setPrimaryEmergencyContact(
    String id, {
    bool isPrimary = true,
  }) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/emergency-contacts/$id/primary',
        queryParameters: {'is_primary': isPrimary},
      );
      return _contactFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  // ---------------- Addresses ----------------

  SavedAddressItem _addressFromApi(Map<String, dynamic> json) {
    return SavedAddressItem(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? 'Home',
      category: json['category'] as String? ?? 'Home',
      recipientName: json['recipient_name'] as String? ?? '',
      addressLine: json['address_line'] as String? ?? '',
      streetRoad: json['street_road'] as String? ?? '',
      areaLocality: json['area_locality'] as String? ?? '',
      city: json['city'] as String? ?? '',
      stateName: json['state_name'] as String? ?? '',
      country: json['country'] as String? ?? 'India',
      pincode: json['pincode'] as String? ?? '',
      landmark: json['landmark'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      isDefault: json['is_default'] as bool? ?? false,
    );
  }

  Map<String, dynamic> _addressToApi(SavedAddressItem item) => {
        'label': item.label,
        'category': item.resolvedCategory,
        'recipient_name': item.recipientName,
        'address_line': item.addressLine,
        'street_road': item.streetRoad,
        'area_locality': item.areaLocality,
        'city': item.city,
        'state_name': item.stateName,
        'country': item.country,
        'pincode': item.pincode,
        'landmark': item.landmark,
        'phone': item.phone,
        'is_default': item.isDefault,
      };

  Future<List<SavedAddressItem>> fetchAddresses() async {
    try {
      final res = await _client.dio.get<List<dynamic>>('/addresses');
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_addressFromApi)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<SavedAddressItem> createAddress(SavedAddressItem item) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/addresses',
        data: _addressToApi(item),
      );
      return _addressFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<SavedAddressItem> updateAddress(SavedAddressItem item) async {
    try {
      final res = await _client.dio.patch<Map<String, dynamic>>(
        '/addresses/${item.id}',
        data: _addressToApi(item),
      );
      return _addressFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> deleteAddress(String id) async {
    try {
      await _client.dio.delete<void>('/addresses/$id');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<SavedAddressItem> setDefaultAddress(
    String id, {
    bool isDefault = true,
  }) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/addresses/$id/default',
        queryParameters: {'is_default': isDefault},
      );
      return _addressFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  /// Resolves Indian State (and optional city from PIN) using the backend
  /// `/geo/india/resolve` proxy first, with direct free public API fallbacks
  /// (OpenStreetMap Nominatim + India Post) when needed.
  Future<({String? state, String? city})> resolveIndianCityState({
    String city = '',
    String pincode = '',
  }) async {
    final cleanCity = city.trim();
    final cleanPin = pincode.trim();
    if (cleanCity.length < 2 && cleanPin.length != 6) {
      return (state: null, city: null);
    }

    if (!kUseMockData) {
      try {
        final res = await _client.dio.get<Map<String, dynamic>>(
          '/geo/india/resolve',
          queryParameters: {
            if (cleanCity.isNotEmpty) 'city': cleanCity,
            if (cleanPin.isNotEmpty) 'pincode': cleanPin,
          },
        );
        final rawState = res.data?['state'] as String?;
        final normalized =
            rawState == null ? null : normalizeIndianStateName(rawState);
        if (normalized != null && normalized.isNotEmpty) {
          return (
            state: normalized,
            city: res.data?['city'] as String?,
          );
        }
      } catch (_) {}
    }

    // Direct free public API fallbacks (works even without redeploying backend).
    final externalDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
      ),
    );

    if (!kIsWeb && cleanPin.length == 6) {
      try {
        final res = await externalDio.get<List<dynamic>>(
          'https://api.postalpincode.in/pincode/$cleanPin',
        );
        final first = res.data?.firstOrNull;
        if (first is Map<String, dynamic> && first['Status'] == 'Success') {
          final offices = first['PostOffice'] as List<dynamic>? ?? const [];
          if (offices.isNotEmpty && offices.first is Map<String, dynamic>) {
            final po = offices.first as Map<String, dynamic>;
            final st = normalizeIndianStateName(po['State'] as String? ?? '');
            if (st != null) {
              return (state: st, city: po['District'] as String?);
            }
          }
        }
      } catch (_) {}
    }

    if (cleanCity.length >= 2) {
      if (!kIsWeb) {
        try {
          final res = await externalDio.get<List<dynamic>>(
            'https://api.postalpincode.in/postoffice/${Uri.encodeComponent(cleanCity)}',
          );
          final first = res.data?.firstOrNull;
          if (first is Map<String, dynamic> && first['Status'] == 'Success') {
            final offices = first['PostOffice'] as List<dynamic>? ?? const [];
            if (offices.isNotEmpty && offices.first is Map<String, dynamic>) {
              final po = offices.first as Map<String, dynamic>;
              final st = normalizeIndianStateName(po['State'] as String? ?? '');
              if (st != null) {
                return (state: st, city: po['District'] as String?);
              }
            }
          }
        } catch (_) {}
      }

      try {
        final res = await externalDio.get<List<dynamic>>(
          'https://nominatim.openstreetmap.org/search',
          queryParameters: {
            'city': cleanCity,
            'country': 'India',
            'format': 'json',
            'addressdetails': 1,
            'limit': 1,
          },
        );
        final first = res.data?.firstOrNull;
        if (first is Map<String, dynamic>) {
          final addr = first['address'] as Map<String, dynamic>? ?? const {};
          final st = normalizeIndianStateName(addr['state'] as String? ?? '');
          if (st != null) {
            return (
              state: st,
              city: (addr['city'] ?? addr['town']) as String?,
            );
          }
        }
      } catch (_) {}
    }

    return (state: null, city: null);
  }

  // ---------------- Preferences, Privacy & Deletion ----------------

  Future<Map<String, dynamic>> fetchPreferences() async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>('/preferences');
      return res.data ?? const {};
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> updatePreferences(
    Map<String, dynamic> patch,
  ) async {
    try {
      final res = await _client.dio.patch<Map<String, dynamic>>(
        '/preferences',
        data: patch,
      );
      return res.data ?? const {};
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  NotificationPreferencesData notificationPrefsFromApi(
    Map<String, dynamic> raw,
    NotificationPreferencesData fallback,
  ) {
    final nested = raw['notification_preferences'];
    if (nested is Map<String, dynamic> && nested.isNotEmpty) {
      return NotificationPreferencesData.fromJson(nested);
    }
    return fallback.copyWith(
      appointmentReminders:
          (raw['appointment_reminders'] as bool?) ?? fallback.appointmentReminders,
      medicationReminders:
          (raw['medication_reminders'] as bool?) ?? fallback.medicationReminders,
    );
  }

  Future<List<PrivacyPreferenceHistoryItem>> fetchPrivacyHistory() async {
    try {
      final res =
          await _client.dio.get<List<dynamic>>('/privacy/preference-history');
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) {
        final dt = DateTime.tryParse(e['recorded_at'] as String? ?? '') ??
            DateTime.now();
        return PrivacyPreferenceHistoryItem(
          title: e['title'] as String? ?? '',
          enabled: e['enabled'] as bool? ?? false,
          dateLabel: DateFormat('d MMMM yyyy').format(dt.toLocal()),
          policyVersion: e['policy_version'] as String? ?? 'Policy v2.1',
        );
      }).toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  DataExportRecord _exportFromApi(Map<String, dynamic> json) {
    final created =
        DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now();
    final expires = DateTime.tryParse(json['expires_at'] as String? ?? '') ??
        created.add(const Duration(days: 7));
    return DataExportRecord(
      id: json['id'] as String? ?? '',
      formatLabel: json['format_label'] as String? ?? 'ZIP Archive',
      sizeLabel: json['size_label'] as String? ?? '1.2 MB',
      requestedDate: DateFormat('MMM d, yyyy').format(created.toLocal()),
      expiresLabel: DateFormat('MMM d, yyyy').format(expires.toLocal()),
      categoriesCount: json['categories_count'] as int? ?? 0,
      status: (json['status'] as String?) == 'expired'
          ? ExportStatus.expired
          : ExportStatus.ready,
    );
  }

  Future<List<DataExportRecord>> fetchDataExports() async {
    try {
      final res = await _client.dio.get<List<dynamic>>('/privacy/exports');
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_exportFromApi)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<DataExportRecord> createDataExport({
    required String format,
    required String formatLabel,
    required List<String> categories,
  }) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/privacy/exports',
        data: {
          'format': format,
          'format_label': formatLabel,
          'categories': categories,
        },
      );
      return _exportFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> downloadDataExport(String exportId) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/privacy/exports/$exportId/download',
      );
      return res.data ?? const {};
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> fetchAccountStatus() async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>('/account/status');
      return res.data ?? const {};
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<String> revokeOtherSessions() async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/auth/sessions/revoke-others',
      );
      return res.data?['access_token'] as String? ?? '';
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> revokeAllSessions() async {
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/auth/sessions/revoke-all',
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> fetchAccountDeletionSummary() async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/account/deletion/summary',
      );
      return res.data ?? const {};
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<String> authorizeAccountDeletion({String? currentPassword}) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/account/deletion/authorize',
        data: {
          if (currentPassword != null) 'current_password': currentPassword,
        },
      );
      return res.data?['reauth_token'] as String? ?? '';
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  // ---------------- Support & Help Centre ----------------

  RecentSupportRequest ticketFromApi(Map<String, dynamic> json) {
    final updatedDt =
        DateTime.tryParse(json['updated_at'] as String? ?? '') ??
            DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now();
    final createdDt =
        DateTime.tryParse(json['created_at'] as String? ?? '') ?? updatedDt;
    return RecentSupportRequest(
      id: json['id'] as String? ?? '',
      subject: json['subject'] as String? ?? 'Support Request',
      status: json['status'] as String? ?? 'Open',
      updatedAt: DateFormat('d MMM yyyy, h:mm a').format(updatedDt.toLocal()),
      category: json['category'] as String? ?? 'Account & Profile',
      issueType: json['issue_type'] as String?,
      message: json['message'] as String? ?? '',
      lastSnippet: json['last_snippet'] as String? ?? '',
      unreadReplies: json['unread_replies'] as int? ?? 0,
      attachmentCount: json['attachment_count'] as int? ?? 0,
      updatedEpochMs: updatedDt.millisecondsSinceEpoch,
      createdEpochMs: createdDt.millisecondsSinceEpoch,
    );
  }

  Future<Map<String, dynamic>> fetchSupportHome({String lang = 'en'}) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/support/home',
        queryParameters: {'lang': lang},
      );
      return res.data ?? const {};
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<HelpGuideItem>> fetchSupportArticles() async {
    try {
      final res = await _client.dio.get<List<dynamic>>('/support/articles');
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_guideFromApi)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<HelpGuideItem?> fetchSupportArticleDetail(String slugOrId) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/support/articles/$slugOrId',
      );
      if (res.data == null) return null;
      return _guideFromApi(res.data!);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  HelpGuideItem _guideFromApi(Map<String, dynamic> json) {
    final content = json['content_json'] as Map<String, dynamic>? ?? const {};
    final stepsRaw = content['steps'] as List<dynamic>? ?? const [];
    final introRaw = content['introParagraphs'] as List<dynamic>? ?? const [];
    final beforeRaw = content['beforeYouBegin'] as List<dynamic>? ?? const [];
    final relFaqs = content['relatedFaqIds'] as List<dynamic>? ?? const [];
    final relGuides = content['relatedGuideIds'] as List<dynamic>? ?? const [];
    return HelpGuideItem(
      id: json['id'] as String? ?? '',
      topicId: json['category_id'] as String? ?? 'getting_started',
      topicLabel: json['topic_label'] as String? ?? 'General',
      readTime: json['read_time'] as String? ?? '3 min read',
      title: json['title'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      body: json['body'] as String? ?? '',
      updatedAt: json['updated_label'] as String? ?? '14 Dec 2026',
      introParagraphs: introRaw.whereType<String>().toList(),
      beforeYouBegin: beforeRaw.whereType<String>().toList(),
      steps: stepsRaw
          .whereType<Map<String, dynamic>>()
          .map(
            (s) => HelpArticleStep(
              title: s['title'] as String? ?? '',
              description: s['description'] as String? ?? '',
            ),
          )
          .toList(),
      primaryActionLabel: content['primaryActionLabel'] as String?,
      primaryActionRoute: content['primaryActionRoute'] as String?,
      relatedFaqIds: relFaqs.whereType<String>().toList(),
      relatedGuideIds: relGuides.whereType<String>().toList(),
    );
  }

  Future<List<HelpFaqEntry>> fetchDynamicFaqs({
    String? category,
    String? query,
  }) async {
    try {
      final res = await _client.dio.get<List<dynamic>>(
        '/support/faqs',
        queryParameters: {
          if (category != null && category != 'all') 'category': category,
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        },
      );
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (f) => HelpFaqEntry(
              id: f['id'] as String? ?? '',
              topicId: f['topic_id'] as String? ?? 'getting_started',
              topicLabel: f['topic_label'] as String? ??
                  (f['category'] as String? ?? 'General'),
              question: f['question'] as String? ?? '',
              answer: f['answer'] as String? ?? '',
              questionTe: f['question_te'] as String?,
              answerTe: f['answer_te'] as String?,
              questionHi: f['question_hi'] as String?,
              answerHi: f['answer_hi'] as String?,
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<RecentSupportRequest>> fetchSupportTickets() async {
    try {
      final res = await _client.dio.get<List<dynamic>>('/support/tickets');
      return (res.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ticketFromApi)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<RecentSupportRequest> submitSupportTicket({
    required String subject,
    required String category,
    required String message,
    String issueType = 'General Inquiry',
    List<Map<String, dynamic>> attachments = const [],
    Map<String, dynamic> deviceInfo = const {},
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/support/tickets',
        data: {
          'subject': subject,
          'category': category,
          'message': message,
          'issue_type': issueType,
          'attachments': attachments,
          'device_info': deviceInfo,
          if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
        },
      );
      return ticketFromApi(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<
      ({
        RecentSupportRequest ticket,
        List<TicketThreadMessage> messages,
        List<TicketActivityEntry> activities,
        int? rating,
        String ratingComment,
      })> fetchSupportTicketDetail(String ticketId) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/support/tickets/$ticketId',
      );
      final data = res.data ?? const {};
      final ticket = ticketFromApi(data);
      final rawMsgs = data['messages'] as List<dynamic>? ?? const [];
      final msgs = rawMsgs.whereType<Map<String, dynamic>>().map((m) {
        final dt = DateTime.tryParse(m['created_at'] as String? ?? '') ??
            DateTime.now();
        final senderStr = m['sender'] as String? ?? 'patient';
        final sender = switch (senderStr) {
          'support' => TicketMessageSender.support,
          'system' => TicketMessageSender.system,
          _ => TicketMessageSender.patient,
        };
        final atts = m['attachments'] as List<dynamic>? ?? const [];
        TicketThreadAttachment? att;
        if (atts.isNotEmpty && atts.first is Map<String, dynamic>) {
          final first = atts.first as Map<String, dynamic>;
          att = TicketThreadAttachment(
            name: first['name'] as String? ?? 'attachment',
            sizeLabel: first['sizeLabel'] as String? ?? 'File',
            isPdf: first['isPdf'] as bool? ?? false,
          );
        }
        return TicketThreadMessage(
          id: m['id'] as String? ?? '',
          sender: sender,
          text: m['body'] as String? ?? '',
          timestamp: DateFormat('d MMM, h:mm a').format(dt.toLocal()),
          isNew: m['is_new'] as bool? ?? false,
          attachment: att,
        );
      }).toList();

      final rawActs = data['activities'] as List<dynamic>? ?? const [];
      final acts = rawActs.whereType<Map<String, dynamic>>().map((a) {
        final dt = DateTime.tryParse(a['created_at'] as String? ?? '') ??
            DateTime.now();
        return TicketActivityEntry(
          title: a['title'] as String? ?? '',
          subtitle: a['subtitle'] as String? ?? '',
          timestamp: DateFormat('d MMM yyyy, h:mm a').format(dt.toLocal()),
        );
      }).toList();

      return (
        ticket: ticket,
        messages: msgs,
        activities: acts,
        rating: data['rating'] as int?,
        ratingComment: data['rating_comment'] as String? ?? '',
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> replyToSupportTicket(
    String ticketId, {
    required String body,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    try {
      await _client.dio.post<Map<String, dynamic>>(
        '/support/tickets/$ticketId/messages',
        data: {
          'body': body,
          'attachments': attachments,
        },
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> patchSupportTicket(
    String ticketId, {
    String? status,
    String? reason,
    bool? markRead,
    int? rating,
    String? ratingComment,
  }) async {
    try {
      await _client.dio.patch<Map<String, dynamic>>(
        '/support/tickets/$ticketId',
        data: {
          if (status != null) 'status': status,
          if (reason != null) 'reason': reason,
          if (markRead != null) 'mark_read': markRead,
          if (rating != null) 'rating': rating,
          if (ratingComment != null) 'rating_comment': ratingComment,
        },
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Map<String, bool>> fetchFaqFeedbackMap() async {
    try {
      final res =
          await _client.dio.get<Map<String, dynamic>>('/support/faqs/feedback/me');
      final data = res.data ?? const {};
      return data.map((k, v) => MapEntry(k, v == true));
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> submitFaqFeedback(String faqId, bool helpful) async {
    try {
      await _client.dio.put<Map<String, dynamic>>(
        '/support/faqs/$faqId/feedback',
        data: {'helpful': helpful},
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Map<String, dynamic>?> fetchArticleFeedback(String articleId) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        '/support/articles/$articleId/feedback',
      );
      final data = res.data;
      if (data == null || data['helpful'] == null) return null;
      return data;
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> submitArticleFeedback({
    required String articleId,
    required bool helpful,
    List<String> reasons = const [],
    String comment = '',
  }) async {
    try {
      await _client.dio.put<Map<String, dynamic>>(
        '/support/articles/$articleId/feedback',
        data: {
          'helpful': helpful,
          'reasons': reasons,
          'comment': comment,
        },
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<String> submitAppFeedback({
    int? experienceRating,
    required String feedbackType,
    String moduleName = '',
    String subject = '',
    required String details,
    bool allowFollowUp = false,
    bool includeTechnicalInfo = false,
    Map<String, dynamic> deviceInfo = const {},
    List<Map<String, dynamic>> screenshots = const [],
  }) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '/support/feedback',
        data: {
          if (experienceRating != null) 'experience_rating': experienceRating,
          'feedback_type': feedbackType,
          'module_name': moduleName,
          'subject': subject,
          'details': details,
          'allow_follow_up': allowFollowUp,
          'include_technical_info': includeTechnicalInfo,
          'device_info': deviceInfo,
          'screenshots': screenshots,
        },
      );
      return res.data?['feedback_ref'] as String? ??
          res.data?['id'] as String? ??
          'HLR-FB-2026';
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}
