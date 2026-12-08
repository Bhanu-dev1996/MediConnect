import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/discovery_repository.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';

class MockDiscoveryRepository implements DiscoveryRepository {
  MockDiscoveryRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 120),
  })  : _readings = List<HealthReading>.from(_store.healthReadings),
        _articles = List<HealthArticle>.from(_store.articles),
        _recentSearches = List<String>.from(_store.recentSearches);

  final MockDataStore _store;
  final Duration delay;
  final List<HealthReading> _readings;
  final List<HealthArticle> _articles;
  final List<String> _recentSearches;

  @override
  Future<List<HealthcareFacility>> fetchFacilities({
    FacilityCategory? category,
    String query = '',
  }) async {
    await Future<void>.delayed(delay);
    final q = query.trim().toLowerCase();
    return _store.facilities.where((facility) {
      if (category != null && facility.category != category) return false;
      if (q.isEmpty) return true;
      return facility.name.toLowerCase().contains(q) ||
          facility.category.label.toLowerCase().contains(q) ||
          facility.city.toLowerCase().contains(q) ||
          facility.specialties.any((s) => s.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Future<HealthcareFacility?> fetchFacilityById(String id) async {
    await Future<void>.delayed(delay);
    for (final facility in _store.facilities) {
      if (facility.id == id) return facility;
    }
    return null;
  }

  @override
  Future<List<HealthReading>> fetchHealthReadings(String patientId) async {
    await Future<void>.delayed(delay);
    final items = _readings.where((r) => r.patientId == patientId).toList()
      ..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
    return items;
  }

  @override
  Future<HealthReading> addHealthReading(HealthReading reading) async {
    await Future<void>.delayed(delay);
    _readings.insert(0, reading);
    return reading;
  }

  @override
  Future<HealthReading> updateHealthReading(HealthReading reading) async {
    await Future<void>.delayed(delay);
    final idx = _readings.indexWhere((r) => r.id == reading.id);
    if (idx != -1) {
      _readings[idx] = reading;
    } else {
      _readings.insert(0, reading);
    }
    return reading;
  }

  @override
  Future<void> deleteHealthReading(String id) async {
    await Future<void>.delayed(delay);
    _readings.removeWhere((r) => r.id == id);
  }

  @override
  Future<List<HealthArticle>> fetchArticles({
    String? category,
    String query = '',
    bool bookmarkedOnly = false,
  }) async {
    await Future<void>.delayed(delay);
    final q = query.trim().toLowerCase();
    return _articles.where((article) {
      if (bookmarkedOnly && !article.isBookmarked) return false;
      if (category != null &&
          category != 'All' &&
          article.category.toLowerCase() != category.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return article.title.toLowerCase().contains(q) ||
          article.summary.toLowerCase().contains(q) ||
          article.category.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Future<HealthArticle?> fetchArticleById(String id) async {
    await Future<void>.delayed(delay);
    for (final article in _articles) {
      if (article.id == id) return article;
    }
    return null;
  }

  @override
  Future<HealthArticle> toggleBookmark(String articleId) async {
    await Future<void>.delayed(delay);
    final index = _articles.indexWhere((a) => a.id == articleId);
    if (index == -1) {
      throw StateError('Article not found: $articleId');
    }
    final updated =
        _articles[index].copyWith(isBookmarked: !_articles[index].isBookmarked);
    _articles[index] = updated;
    return updated;
  }

  @override
  Future<List<String>> fetchRecentSearches() async {
    return List<String>.unmodifiable(_recentSearches);
  }

  @override
  Future<void> saveSearchQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    _recentSearches
      ..removeWhere((item) => item.toLowerCase() == trimmed.toLowerCase())
      ..insert(0, trimmed);
    if (_recentSearches.length > 10) {
      _recentSearches.removeRange(10, _recentSearches.length);
    }
  }

  @override
  Future<void> removeSearchQuery(String query) async {
    _recentSearches.remove(query);
  }

  @override
  Future<void> clearSearchHistory() async {
    _recentSearches.clear();
  }
}
