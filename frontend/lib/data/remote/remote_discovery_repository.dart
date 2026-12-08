import 'package:dio/dio.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/repositories/discovery_repository.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RemoteDiscoveryRepository implements DiscoveryRepository {
  RemoteDiscoveryRepository(
    this._client, {
    SharedPreferences? preferences,
  }) : _preferences = preferences;

  static const String _recentSearchesKey = 'mediconnect_recent_searches';

  final ApiClient _client;
  final SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<List<HealthcareFacility>> fetchFacilities({
    FacilityCategory? category,
    String query = '',
  }) async {
    try {
      final params = <String, dynamic>{};
      if (category != null) {
        params['category'] = facilityCategoryToApi(category);
      }
      if (query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }
      final response = await _client.dio.get<List<dynamic>>(
        '/facilities',
        queryParameters: params,
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((item) => facilityFromJson(item))
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<HealthcareFacility?> fetchFacilityById(String id) async {
    try {
      final results = await Future.wait([
        _client.dio.get<Map<String, dynamic>>('/facilities/$id'),
        _client.dio.get<List<dynamic>>('/facilities/$id/doctors'),
      ]);
      final facJson = results[0].data as Map<String, dynamic>?;
      if (facJson == null) return null;
      final docsJson = results[1].data as List<dynamic>? ?? const [];
      final docIds = docsJson
          .whereType<Map<String, dynamic>>()
          .map((d) => d['id'] as String)
          .toList();
      return facilityFromJson(facJson, doctorIds: docIds);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<HealthReading>> fetchHealthReadings(String patientId) async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/health/readings');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((item) => healthReadingFromJson(item, patientId))
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<HealthReading> addHealthReading(HealthReading reading) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/health/readings',
        data: {
          'metric_type': healthMetricToApi(reading.metricType),
          'unit': reading.unit,
          'value': reading.value,
          'secondary_value': reading.secondaryValue,
          'measurement_context': reading.measurementContext,
          'notes': reading.notes,
          'measured_at': reading.measuredAt.toUtc().toIso8601String(),
        },
      );
      return healthReadingFromJson(response.data!, reading.patientId);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<HealthReading> updateHealthReading(HealthReading reading) async {
    try {
      final response = await _client.dio.patch<Map<String, dynamic>>(
        '/health/readings/${reading.id}',
        data: {
          'value': reading.value,
          'secondary_value': reading.secondaryValue,
          'measurement_context': reading.measurementContext,
          'notes': reading.notes,
        },
      );
      return healthReadingFromJson(response.data!, reading.patientId);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> deleteHealthReading(String id) async {
    try {
      await _client.dio.delete<void>('/health/readings/$id');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<HealthArticle>> fetchArticles({
    String? category,
    String query = '',
    bool bookmarkedOnly = false,
  }) async {
    try {
      if (bookmarkedOnly) {
        final response =
            await _client.dio.get<List<dynamic>>('/articles/bookmarks');
        final q = query.trim().toLowerCase();
        return (response.data ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(articleFromJson)
            .where((a) {
          if (category != null &&
              category != 'All' &&
              a.category.toLowerCase() != category.toLowerCase()) {
            return false;
          }
          if (q.isEmpty) return true;
          return a.title.toLowerCase().contains(q) ||
              a.summary.toLowerCase().contains(q) ||
              a.category.toLowerCase().contains(q);
        }).toList();
      }

      final params = <String, dynamic>{};
      if (category != null && category != 'All') {
        params['category'] = category;
      }
      if (query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }
      final response = await _client.dio.get<List<dynamic>>(
        '/articles',
        queryParameters: params,
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(articleFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<HealthArticle?> fetchArticleById(String id) async {
    try {
      final response =
          await _client.dio.get<Map<String, dynamic>>('/articles/$id');
      if (response.data == null) return null;
      return articleFromJson(response.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<HealthArticle> toggleBookmark(String articleId) async {
    try {
      final current = await fetchArticleById(articleId);
      final currentlyBookmarked = current?.isBookmarked ?? false;
      if (currentlyBookmarked) {
        await _client.dio.delete<Map<String, dynamic>>(
          '/articles/$articleId/bookmark',
        );
      } else {
        await _client.dio.post<Map<String, dynamic>>(
          '/articles/$articleId/bookmark',
        );
      }
      final refreshed = await fetchArticleById(articleId);
      return refreshed!;
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<String>> fetchRecentSearches() async {
    final prefs = await _prefs();
    return List<String>.from(
      prefs.getStringList(_recentSearchesKey) ?? const [],
    );
  }

  @override
  Future<void> saveSearchQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    final prefs = await _prefs();
    final current = List<String>.from(
      prefs.getStringList(_recentSearchesKey) ?? const [],
    )..removeWhere((e) => e.toLowerCase() == trimmed.toLowerCase());
    current.insert(0, trimmed);
    if (current.length > 8) {
      current.removeRange(8, current.length);
    }
    await prefs.setStringList(_recentSearchesKey, current);
  }

  @override
  Future<void> removeSearchQuery(String query) async {
    final prefs = await _prefs();
    final current = List<String>.from(
      prefs.getStringList(_recentSearchesKey) ?? const [],
    )..removeWhere((e) => e.toLowerCase() == query.trim().toLowerCase());
    await prefs.setStringList(_recentSearchesKey, current);
  }

  @override
  Future<void> clearSearchHistory() async {
    final prefs = await _prefs();
    await prefs.remove(_recentSearchesKey);
  }
}
