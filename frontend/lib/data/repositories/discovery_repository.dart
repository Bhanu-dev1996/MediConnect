import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';

abstract class DiscoveryRepository {
  Future<List<HealthcareFacility>> fetchFacilities({
    FacilityCategory? category,
    String query = '',
  });

  Future<HealthcareFacility?> fetchFacilityById(String id);

  Future<List<HealthReading>> fetchHealthReadings(String patientId);

  Future<HealthReading> addHealthReading(HealthReading reading);

  Future<HealthReading> updateHealthReading(HealthReading reading);

  Future<void> deleteHealthReading(String id);

  Future<List<HealthArticle>> fetchArticles({
    String? category,
    String query = '',
    bool bookmarkedOnly = false,
  });

  Future<HealthArticle?> fetchArticleById(String id);

  Future<HealthArticle> toggleBookmark(String articleId);

  Future<List<String>> fetchRecentSearches();
  Future<void> saveSearchQuery(String query);
  Future<void> removeSearchQuery(String query);
  Future<void> clearSearchHistory();
}
