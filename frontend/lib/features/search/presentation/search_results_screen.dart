import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/home/presentation/home_sheets.dart';
import 'package:mediconnect/features/search/controllers/global_search_controller.dart';

class SearchResultsScreen extends ConsumerStatefulWidget {
  const SearchResultsScreen({
    super.key,
    required this.initialQuery,
    this.initialTab = 'all',
  });

  final String initialQuery;
  final String initialTab;

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _queryController;
  SearchSortOption _sortOption = SearchSortOption.relevance;
  int _pageSize = 10;
  bool _isLoading = true;
  String? _errorMessage;

  List<Doctor> _doctors = const [];
  List<String> _specialties = const [];
  List<HealthcareFacility> _facilities = const [];
  List<HealthArticle> _articles = const [];

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery);
    final initialIndex = switch (widget.initialTab) {
      'doctors' => 1,
      'specialties' => 2,
      'facilities' => 3,
      'articles' => 4,
      _ => 0,
    };
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: initialIndex,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadResults());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _loadResults() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final query = _queryController.text.trim();
      final filter = ref.read(globalSearchControllerProvider).filter;
      final doctorRepo = ref.read(doctorRepositoryProvider);
      final discoveryRepo = ref.read(discoveryRepositoryProvider);

      var doctors = await doctorRepo.fetchDoctors(
        query: query,
        specialty: filter.specialty,
        telehealthOnly: filter.telehealthOnly,
        availableOnly: filter.availableOnly,
      );
      if (filter.maxFee != null) {
        doctors = doctors
            .where((d) => d.consultationFee <= filter.maxFee!)
            .toList();
      }
      if (filter.minExperienceYears != null) {
        doctors = doctors
            .where((d) => d.experienceYears >= filter.minExperienceYears!)
            .toList();
      }

      var facilities = await discoveryRepo.fetchFacilities(
        category: filter.facilityCategory,
        query: query,
      );
      if (filter.maxDistanceKm != null) {
        facilities = facilities
            .where((f) => f.distanceKm <= filter.maxDistanceKm!)
            .toList();
      }

      final articles = await discoveryRepo.fetchArticles(
        category: filter.articleCategory,
        query: query,
      );

      final specialties = query.isEmpty
          ? allPhase2Specialties
          : allPhase2Specialties
              .where((s) => s.toLowerCase().contains(query.toLowerCase()))
              .toList();

      doctors = _sortDoctors(doctors);
      facilities = _sortFacilities(facilities);

      if (!mounted) return;
      setState(() {
        _doctors = doctors;
        _specialties = specialties;
        _facilities = facilities;
        _articles = articles;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load search results. Please try again.';
        _isLoading = false;
      });
    }
  }

  List<Doctor> _sortDoctors(List<Doctor> input) {
    final list = List<Doctor>.from(input);
    switch (_sortOption) {
      case SearchSortOption.highestRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case SearchSortOption.lowestFee:
        list.sort((a, b) => a.consultationFee.compareTo(b.consultationFee));
      case SearchSortOption.mostExperienced:
        list.sort((a, b) => b.experienceYears.compareTo(a.experienceYears));
      case SearchSortOption.relevance:
      case SearchSortOption.nearestDistance:
        break;
    }
    return list;
  }

  List<HealthcareFacility> _sortFacilities(List<HealthcareFacility> input) {
    final list = List<HealthcareFacility>.from(input);
    switch (_sortOption) {
      case SearchSortOption.nearestDistance:
        list.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      case SearchSortOption.highestRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case SearchSortOption.relevance:
      case SearchSortOption.lowestFee:
      case SearchSortOption.mostExperienced:
        break;
    }
    return list;
  }

  Future<void> _openFilterSheet() async {
    var draft = ref.read(globalSearchControllerProvider).filter;

    final applied = await showModalBottomSheet<GlobalSearchFilter>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              maxChildSize: 0.94,
              minChildSize: 0.45,
              expand: false,
              builder: (_, scrollController) {
                return SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Filter Results',
                              style:
                                  Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                            ),
                            TextButton(
                              onPressed: () => setSheetState(
                                () => draft = const GlobalSearchFilter(),
                              ),
                              child: const Text('Reset'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          children: [
                            Text(
                              'Doctor Specialty',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('All'),
                                  selected: draft.specialty == null,
                                  onSelected: (_) => setSheetState(
                                    () => draft =
                                        draft.copyWith(clearSpecialty: true),
                                  ),
                                ),
                                for (final s in allPhase2Specialties.take(6))
                                  ChoiceChip(
                                    label: Text(s),
                                    selected: draft.specialty == s,
                                    onSelected: (_) => setSheetState(
                                      () => draft = draft.copyWith(specialty: s),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AppSwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Telehealth available'),
                              value: draft.telehealthOnly,
                              onChanged: (v) => setSheetState(
                                () => draft = draft.copyWith(telehealthOnly: v),
                              ),
                            ),
                            AppSwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Available slots only'),
                              value: draft.availableOnly,
                              onChanged: (v) => setSheetState(
                                () => draft = draft.copyWith(availableOnly: v),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Maximum Fee & Experience',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final fee in [100.0, 150.0, 200.0])
                                  ChoiceChip(
                                    label: Text('≤ ₹${fee.round()}'),
                                    selected: draft.maxFee == fee,
                                    onSelected: (_) => setSheetState(
                                      () => draft = draft.copyWith(
                                        maxFee: draft.maxFee == fee ? null : fee,
                                        clearMaxFee: draft.maxFee == fee,
                                      ),
                                    ),
                                  ),
                                for (final yrs in [5, 10])
                                  ChoiceChip(
                                    label: Text('$yrs+ yrs'),
                                    selected: draft.minExperienceYears == yrs,
                                    onSelected: (_) => setSheetState(
                                      () => draft = draft.copyWith(
                                        minExperienceYears:
                                            draft.minExperienceYears == yrs
                                                ? null
                                                : yrs,
                                        clearMinExperience:
                                            draft.minExperienceYears == yrs,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Facility Type & Distance',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final cat in FacilityCategory.values)
                                  ChoiceChip(
                                    label: Text(cat.label),
                                    selected: draft.facilityCategory == cat,
                                    onSelected: (_) => setSheetState(
                                      () => draft = draft.copyWith(
                                        facilityCategory:
                                            draft.facilityCategory == cat
                                                ? null
                                                : cat,
                                        clearFacilityCategory:
                                            draft.facilityCategory == cat,
                                      ),
                                    ),
                                  ),
                                for (final dist in [2.0, 5.0])
                                  ChoiceChip(
                                    label: Text('≤ ${dist.round()} km'),
                                    selected: draft.maxDistanceKm == dist,
                                    onSelected: (_) => setSheetState(
                                      () => draft = draft.copyWith(
                                        maxDistanceKm:
                                            draft.maxDistanceKm == dist
                                                ? null
                                                : dist,
                                        clearMaxDistance:
                                            draft.maxDistanceKm == dist,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Article Category',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('All'),
                                  selected: draft.articleCategory == null,
                                  onSelected: (_) => setSheetState(
                                    () => draft = draft.copyWith(
                                      clearArticleCategory: true,
                                    ),
                                  ),
                                ),
                                for (final cat in [
                                  'Heart Health',
                                  'Sleep',
                                  'Nutrition',
                                  'General Wellness',
                                ])
                                  ChoiceChip(
                                    label: Text(cat),
                                    selected: draft.articleCategory == cat,
                                    onSelected: (_) => setSheetState(
                                      () => draft = draft.copyWith(
                                        articleCategory: cat,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        child: FilledButton(
                          key: const Key('applyResultsFilterButton'),
                          onPressed: () => Navigator.of(sheetCtx).pop(draft),
                          child: const Text('Apply Filters'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (applied != null) {
      await ref
          .read(globalSearchControllerProvider.notifier)
          .updateFilter(applied);
      await _loadResults();
    }
  }

  Future<void> _openSortSheet() async {
    final chosen = await showModalBottomSheet<SearchSortOption>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sort By',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                for (final option in SearchSortOption.values)
                  ListTile(
                    dense: true,
                    title: Text(option.label),
                    trailing: _sortOption == option
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetCtx).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(option),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null) {
      setState(() {
        _sortOption = chosen;
        _doctors = _sortDoctors(_doctors);
        _facilities = _sortFacilities(_facilities);
      });
    }
  }

  Future<void> _clearAllFilters() async {
    await ref.read(globalSearchControllerProvider.notifier).clearFilters();
    await _loadResults();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final filter = ref.watch(globalSearchControllerProvider).filter;
    final isOffline = ref.watch(dashboardOfflineProvider);
    final total = _doctors.length +
        _specialties.length +
        _facilities.length +
        _articles.length;

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/search');
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          key: const Key('searchResultsQueryField'),
                          controller: _queryController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _loadResults(),
                          decoration: InputDecoration(
                            hintText: 'Search Healora...',
                            prefixIcon: const Icon(LucideIcons.search, size: 18),
                            suffixIcon: _queryController.text.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _queryController.clear();
                                      _loadResults();
                                    },
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        key: const Key('resultsFilterButton'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: _openFilterSheet,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: filter.hasActiveFilters
                                ? (isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer)
                                : surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: filter.hasActiveFilters
                                  ? primaryColor
                                  : borderColor,
                            ),
                          ),
                          child: Icon(
                            LucideIcons.slidersHorizontal,
                            size: 18,
                            color: filter.hasActiveFilters ? primaryColor : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A280A)
                          : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "You're offline. Showing cached search results.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: primaryColor,
                  indicatorColor: primaryColor,
                  tabs: [
                    Tab(text: 'All ($total)'),
                    Tab(text: 'Doctors (${_doctors.length})'),
                    Tab(text: 'Specialties (${_specialties.length})'),
                    Tab(text: 'Facilities (${_facilities.length})'),
                    Tab(text: 'Articles (${_articles.length})'),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$total ${total == 1 ? 'result' : 'results'} found',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('sortResultsButton'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: _openSortSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.arrowUpDown,
                                size: 14,
                                color: primaryColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _sortOption.label,
                                style: textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (filter.hasActiveFilters)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (filter.specialty != null)
                          Chip(label: Text(filter.specialty!)),
                        if (filter.telehealthOnly)
                          const Chip(label: Text('Telehealth')),
                        if (filter.availableOnly)
                          const Chip(label: Text('Available')),
                        if (filter.maxFee != null)
                          Chip(label: Text('≤ ₹${filter.maxFee!.round()}')),
                        if (filter.minExperienceYears != null)
                          Chip(label: Text('${filter.minExperienceYears}+ yrs')),
                        if (filter.facilityCategory != null)
                          Chip(label: Text(filter.facilityCategory!.label)),
                        if (filter.maxDistanceKm != null)
                          Chip(
                            label: Text('≤ ${filter.maxDistanceKm!.round()} km'),
                          ),
                        ActionChip(
                          label: const Text('Clear All'),
                          onPressed: _clearAllFilters,
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _isLoading
                      ? ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: 4,
                          itemBuilder: (_, _) => Container(
                            height: 84,
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurface
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                          ),
                        )
                      : _errorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 36,
                                      color: AppColors.error,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(_errorMessage!),
                                    const SizedBox(height: 14),
                                    FilledButton(
                                      onPressed: _loadResults,
                                      child: const Text('Try Again'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final isTablet = constraints.maxWidth >= 720;
                                return TabBarView(
                                  controller: _tabController,
                                  children: [
                                    _buildGroupedAllTab(
                                      isDark: isDark,
                                      isTablet: isTablet,
                                      primaryColor: primaryColor,
                                      borderColor: borderColor,
                                      surfaceColor: surfaceColor,
                                      subtleText: subtleText,
                                      hasFilters: filter.hasActiveFilters,
                                    ),
                                    _buildCardsList(
                                      cards: [
                                        for (final d in _doctors)
                                          _doctorCard(
                                            d,
                                            isDark: isDark,
                                            primaryColor: primaryColor,
                                            borderColor: borderColor,
                                            surfaceColor: surfaceColor,
                                            subtleText: subtleText,
                                          ),
                                      ],
                                      isTablet: isTablet,
                                      emptyTitle: 'No matching doctors found',
                                      hasFilters: filter.hasActiveFilters,
                                    ),
                                    _buildCardsList(
                                      cards: [
                                        for (final s in _specialties)
                                          _specialtyCard(
                                            s,
                                            isDark: isDark,
                                            primaryColor: primaryColor,
                                            borderColor: borderColor,
                                            surfaceColor: surfaceColor,
                                            subtleText: subtleText,
                                          ),
                                      ],
                                      isTablet: isTablet,
                                      emptyTitle: 'No matching specialties',
                                      hasFilters: filter.hasActiveFilters,
                                    ),
                                    _buildCardsList(
                                      cards: [
                                        for (final f in _facilities)
                                          _facilityCard(
                                            f,
                                            isDark: isDark,
                                            primaryColor: primaryColor,
                                            borderColor: borderColor,
                                            surfaceColor: surfaceColor,
                                            subtleText: subtleText,
                                          ),
                                      ],
                                      isTablet: isTablet,
                                      emptyTitle: 'No matching facilities',
                                      hasFilters: filter.hasActiveFilters,
                                    ),
                                    _buildCardsList(
                                      cards: [
                                        for (final a in _articles)
                                          _articleCard(
                                            a,
                                            isDark: isDark,
                                            primaryColor: primaryColor,
                                            borderColor: borderColor,
                                            surfaceColor: surfaceColor,
                                            subtleText: subtleText,
                                          ),
                                      ],
                                      isTablet: isTablet,
                                      emptyTitle: 'No matching articles',
                                      hasFilters: filter.hasActiveFilters,
                                    ),
                                  ],
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardsList({
    required List<Widget> cards,
    required bool isTablet,
    required String emptyTitle,
    required bool hasFilters,
  }) {
    if (cards.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.searchX, size: 36, color: AppColors.primary),
              const SizedBox(height: 10),
              Text(
                emptyTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Try adjusting your keywords or clearing active filters.',
                textAlign: TextAlign.center,
              ),
              if (hasFilters) ...[
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _clearAllFilters,
                  child: const Text('Clear Filters'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final visibleCount = cards.length > _pageSize ? _pageSize : cards.length;
    final visibleCards = cards.take(visibleCount).toList();
    final hasMore = cards.length > visibleCount;

    if (isTablet) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          for (var i = 0; i < visibleCards.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: visibleCards[i]),
                const SizedBox(width: 12),
                Expanded(
                  child: i + 1 < visibleCards.length
                      ? visibleCards[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
          if (hasMore) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => setState(() => _pageSize += 10),
              child: const Text('Load More'),
            ),
          ],
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        for (var i = 0; i < visibleCards.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          visibleCards[i],
        ],
        if (hasMore) ...[
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => setState(() => _pageSize += 10),
            child: const Text('Load More'),
          ),
        ],
      ],
    );
  }

  Widget _doctorCard(
    Doctor doc, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Color(doc.accentHex).withValues(alpha: 0.14),
                child: Text(
                  doc.initials,
                  style: TextStyle(
                    color: Color(doc.accentHex),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${doc.specialty} • ${doc.experienceYears} yrs exp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.star_rounded, size: 16, color: Color(0xFFD97706)),
              const SizedBox(width: 2),
              Text(
                doc.rating.toStringAsFixed(1),
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                DateFormatters.currency(doc.consultationFee),
                style: textTheme.titleSmall?.copyWith(
                  color: primaryColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => context.push('/doctors/${doc.id}'),
                child: const Text('Book Visit'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _specialtyCard(
    String specialty, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
          child: Icon(LucideIcons.stethoscope, size: 18, color: primaryColor),
        ),
        title: Text(
          specialty,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          'Browse verified $specialty doctors',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        trailing: const Icon(Icons.arrow_forward_rounded, size: 18),
        onTap: () {
          ref.read(doctorFilterProvider.notifier).setSpecialty(specialty);
          context.go('/doctors');
        },
      ),
    );
  }

  Widget _facilityCard(
    HealthcareFacility facility, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
          child: Icon(LucideIcons.building2, size: 18, color: primaryColor),
        ),
        title: Text(
          facility.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${facility.category.label} • ${facility.distanceKm} km • Simulated Demo',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => showFacilityDetailSheet(context, ref, facility),
      ),
    );
  }

  Widget _buildGroupedAllTab({
    required bool isDark,
    required bool isTablet,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
    required bool hasFilters,
  }) {
    if (_doctors.isEmpty &&
        _specialties.isEmpty &&
        _facilities.isEmpty &&
        _articles.isEmpty) {
      return _buildCardsList(
        cards: const [],
        isTablet: isTablet,
        emptyTitle: 'No results found',
        hasFilters: hasFilters,
      );
    }

    Widget groupHeader(String title, int count, int tabIndex) {
      return Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$title ($count)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            TextButton(
              onPressed: () => _tabController.animateTo(tabIndex),
              child: Text(
                'View all',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (_doctors.isNotEmpty) ...[
          groupHeader('Doctors', _doctors.length, 1),
          for (final d in _doctors.take(3)) ...[
            _doctorCard(
              d,
              isDark: isDark,
              primaryColor: primaryColor,
              borderColor: borderColor,
              surfaceColor: surfaceColor,
              subtleText: subtleText,
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (_specialties.isNotEmpty) ...[
          groupHeader('Specialties', _specialties.length, 2),
          for (final s in _specialties.take(3)) ...[
            _specialtyCard(
              s,
              isDark: isDark,
              primaryColor: primaryColor,
              borderColor: borderColor,
              surfaceColor: surfaceColor,
              subtleText: subtleText,
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (_facilities.isNotEmpty) ...[
          groupHeader('Facilities', _facilities.length, 3),
          for (final f in _facilities.take(3)) ...[
            _facilityCard(
              f,
              isDark: isDark,
              primaryColor: primaryColor,
              borderColor: borderColor,
              surfaceColor: surfaceColor,
              subtleText: subtleText,
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (_articles.isNotEmpty) ...[
          groupHeader('Health Articles', _articles.length, 4),
          for (final a in _articles.take(3)) ...[
            _articleCard(
              a,
              isDark: isDark,
              primaryColor: primaryColor,
              borderColor: borderColor,
              surfaceColor: surfaceColor,
              subtleText: subtleText,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  Widget _articleCard(
    HealthArticle article, {
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
          child: Icon(LucideIcons.bookOpen, size: 18, color: primaryColor),
        ),
        title: Text(
          article.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${article.category} • ${article.readingTimeMinutes} min read',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        trailing: IconButton(
          tooltip: article.isBookmarked ? 'Remove bookmark' : 'Save article',
          onPressed: () async {
            await ref
                .read(healthArticlesControllerProvider.notifier)
                .toggleBookmark(article.id);
            await _loadResults();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  article.isBookmarked
                      ? 'Removed from bookmarks.'
                      : 'Saved to bookmarks.',
                ),
              ),
            );
          },
          icon: Icon(
            article.isBookmarked
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded,
            color: primaryColor,
          ),
        ),
        onTap: () => showArticleDetailSheet(context, ref, article),
      ),
    );
  }
}
