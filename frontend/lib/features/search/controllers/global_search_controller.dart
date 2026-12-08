import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/home/presentation/home_sheets.dart';

enum SearchSortOption {
  relevance('Relevance'),
  highestRated('Highest Rated'),
  lowestFee('Lowest Fee'),
  mostExperienced('Most Experienced'),
  nearestDistance('Nearest Distance');

  const SearchSortOption(this.label);
  final String label;
}

enum SearchCategoryScope {
  all('All'),
  doctors('Doctors'),
  specialties('Specialties'),
  facilities('Facilities'),
  articles('Articles');

  const SearchCategoryScope(this.label);
  final String label;
}

class GlobalSearchFilter {
  const GlobalSearchFilter({
    this.scope = SearchCategoryScope.all,
    this.specialty,
    this.telehealthOnly = false,
    this.availableOnly = false,
    this.maxFee,
    this.minExperienceYears,
    this.facilityCategory,
    this.maxDistanceKm,
    this.articleCategory,
  });

  final SearchCategoryScope scope;
  final String? specialty;
  final bool telehealthOnly;
  final bool availableOnly;
  final double? maxFee;
  final int? minExperienceYears;
  final FacilityCategory? facilityCategory;
  final double? maxDistanceKm;
  final String? articleCategory;

  bool get hasActiveFilters =>
      scope != SearchCategoryScope.all ||
      specialty != null ||
      telehealthOnly ||
      availableOnly ||
      maxFee != null ||
      minExperienceYears != null ||
      facilityCategory != null ||
      maxDistanceKm != null ||
      articleCategory != null;

  GlobalSearchFilter copyWith({
    SearchCategoryScope? scope,
    String? specialty,
    bool clearSpecialty = false,
    bool? telehealthOnly,
    bool? availableOnly,
    double? maxFee,
    bool clearMaxFee = false,
    int? minExperienceYears,
    bool clearMinExperience = false,
    FacilityCategory? facilityCategory,
    bool clearFacilityCategory = false,
    double? maxDistanceKm,
    bool clearMaxDistance = false,
    String? articleCategory,
    bool clearArticleCategory = false,
  }) {
    return GlobalSearchFilter(
      scope: scope ?? this.scope,
      specialty: clearSpecialty ? null : (specialty ?? this.specialty),
      telehealthOnly: telehealthOnly ?? this.telehealthOnly,
      availableOnly: availableOnly ?? this.availableOnly,
      maxFee: clearMaxFee ? null : (maxFee ?? this.maxFee),
      minExperienceYears: clearMinExperience
          ? null
          : (minExperienceYears ?? this.minExperienceYears),
      facilityCategory: clearFacilityCategory
          ? null
          : (facilityCategory ?? this.facilityCategory),
      maxDistanceKm:
          clearMaxDistance ? null : (maxDistanceKm ?? this.maxDistanceKm),
      articleCategory: clearArticleCategory
          ? null
          : (articleCategory ?? this.articleCategory),
    );
  }
}

class GlobalSearchSuggestions {
  const GlobalSearchSuggestions({
    this.doctors = const [],
    this.specialties = const [],
    this.facilities = const [],
    this.articles = const [],
  });

  final List<Doctor> doctors;
  final List<String> specialties;
  final List<HealthcareFacility> facilities;
  final List<HealthArticle> articles;

  bool get isEmpty =>
      doctors.isEmpty &&
      specialties.isEmpty &&
      facilities.isEmpty &&
      articles.isEmpty;

  int get totalCount =>
      doctors.length + specialties.length + facilities.length + articles.length;
}

class GlobalSearchState {
  const GlobalSearchState({
    this.query = '',
    this.isLoading = false,
    this.errorMessage,
    this.recentSearches = const [],
    this.filter = const GlobalSearchFilter(),
    this.suggestions = const GlobalSearchSuggestions(),
  });

  final String query;
  final bool isLoading;
  final String? errorMessage;
  final List<String> recentSearches;
  final GlobalSearchFilter filter;
  final GlobalSearchSuggestions suggestions;

  GlobalSearchState copyWith({
    String? query,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<String>? recentSearches,
    GlobalSearchFilter? filter,
    GlobalSearchSuggestions? suggestions,
  }) {
    return GlobalSearchState(
      query: query ?? this.query,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      recentSearches: recentSearches ?? this.recentSearches,
      filter: filter ?? this.filter,
      suggestions: suggestions ?? this.suggestions,
    );
  }
}

final globalSearchDebounceProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 350),
);

final globalSearchControllerProvider =
    NotifierProvider<GlobalSearchController, GlobalSearchState>(
  GlobalSearchController.new,
);

class GlobalSearchController extends Notifier<GlobalSearchState> {
  Timer? _debounce;
  int _requestSequence = 0;

  @override
  GlobalSearchState build() {
    ref.onDispose(() => _debounce?.cancel());
    Future.microtask(_loadHistory);
    return const GlobalSearchState();
  }

  Future<void> _loadHistory() async {
    final history =
        await ref.read(discoveryRepositoryProvider).fetchRecentSearches();
    if (ref.mounted) {
      state = state.copyWith(recentSearches: history);
    }
  }

  void setQuery(String value) {
    _debounce?.cancel();
    state = state.copyWith(query: value, clearError: true);

    final trimmed = value.trim();
    if (trimmed.length < 2) {
      _requestSequence++;
      state = state.copyWith(
        isLoading: false,
        suggestions: const GlobalSearchSuggestions(),
      );
      return;
    }

    final debounceDelay = ref.read(globalSearchDebounceProvider);
    if (debounceDelay == Duration.zero) {
      unawaited(_executeSearch(trimmed));
      return;
    }

    state = state.copyWith(isLoading: true);
    _debounce = Timer(debounceDelay, () {
      unawaited(_executeSearch(trimmed));
    });
  }

  Future<void> searchNow([String? overrideQuery]) async {
    _debounce?.cancel();
    final q = (overrideQuery ?? state.query).trim();
    if (overrideQuery != null) {
      state = state.copyWith(query: overrideQuery, clearError: true);
    }
    if (q.length < 2) {
      state = state.copyWith(
        isLoading: false,
        suggestions: const GlobalSearchSuggestions(),
      );
      return;
    }
    await _executeSearch(q);
  }

  Future<void> _executeSearch(String query) async {
    final reqId = ++_requestSequence;
    if (ref.read(dashboardOfflineProvider)) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: "You're offline. Showing local cached suggestions unavailable.",
      );
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final scope = state.filter.scope;
      final filter = state.filter;
      final doctorRepo = ref.read(doctorRepositoryProvider);
      final discoveryRepo = ref.read(discoveryRepositoryProvider);

      final includeDoctors = scope == SearchCategoryScope.all ||
          scope == SearchCategoryScope.doctors;
      final includeSpecialties = scope == SearchCategoryScope.all ||
          scope == SearchCategoryScope.specialties;
      final includeFacilities = scope == SearchCategoryScope.all ||
          scope == SearchCategoryScope.facilities;
      final includeArticles = scope == SearchCategoryScope.all ||
          scope == SearchCategoryScope.articles;

      final results = await Future.wait([
        includeDoctors
            ? doctorRepo.fetchDoctors(
                query: query,
                telehealthOnly: filter.telehealthOnly,
                availableOnly: filter.availableOnly,
              )
            : Future.value(<Doctor>[]),
        includeFacilities
            ? discoveryRepo.fetchFacilities(query: query)
            : Future.value(<HealthcareFacility>[]),
        includeArticles
            ? discoveryRepo.fetchArticles(query: query)
            : Future.value(<HealthArticle>[]),
      ]);

      if (!ref.mounted || reqId != _requestSequence) return;

      var doctors = results[0] as List<Doctor>;
      if (filter.maxFee != null) {
        doctors = doctors
            .where((d) => d.consultationFee <= filter.maxFee!)
            .toList();
      }
      final facilities = results[1] as List<HealthcareFacility>;
      final articles = results[2] as List<HealthArticle>;

      final qLower = query.toLowerCase();
      final specialties = includeSpecialties
          ? allPhase2Specialties
              .where((s) => s.toLowerCase().contains(qLower))
              .take(5)
              .toList()
          : const <String>[];

      state = state.copyWith(
        isLoading: false,
        suggestions: GlobalSearchSuggestions(
          doctors: doctors.take(5).toList(),
          specialties: specialties,
          facilities: facilities.take(5).toList(),
          articles: articles.take(5).toList(),
        ),
      );
    } catch (e) {
      if (!ref.mounted || reqId != _requestSequence) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to complete search right now. Please try again.',
      );
    }
  }

  Future<void> saveSearchTerm(String term) async {
    final repo = ref.read(discoveryRepositoryProvider);
    await repo.saveSearchQuery(term);
    final updated = await repo.fetchRecentSearches();
    if (ref.mounted) {
      state = state.copyWith(recentSearches: updated);
    }
  }

  Future<void> removeRecentSearch(String term) async {
    final repo = ref.read(discoveryRepositoryProvider);
    await repo.removeSearchQuery(term);
    final updated = await repo.fetchRecentSearches();
    if (ref.mounted) {
      state = state.copyWith(recentSearches: updated);
    }
  }

  Future<void> clearAllHistory() async {
    final repo = ref.read(discoveryRepositoryProvider);
    await repo.clearSearchHistory();
    if (ref.mounted) {
      state = state.copyWith(recentSearches: const []);
    }
  }

  Future<void> updateFilter(GlobalSearchFilter filter) async {
    state = state.copyWith(filter: filter);
    if (state.query.trim().length >= 2) {
      await _executeSearch(state.query.trim());
    }
  }

  Future<void> clearFilters() async {
    await updateFilter(const GlobalSearchFilter());
  }
}
