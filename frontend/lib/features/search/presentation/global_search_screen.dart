import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/home/presentation/home_sheets.dart';
import 'package:mediconnect/features/search/controllers/global_search_controller.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();

  static const _popularTerms = [
    'Cardiology',
    'Dr. Elena Vance',
    'General Practice',
    'Blood Pressure',
    'Healora Medical Centre',
    'Dermatology',
  ];

  @override
  void initState() {
    super.initState();
    final existing = ref.read(globalSearchControllerProvider).query;
    _searchController.text = existing;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submitQuery(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.length < 2) return;
    await ref
        .read(globalSearchControllerProvider.notifier)
        .saveSearchTerm(trimmed);
    if (!mounted) return;
    final scope = ref.read(globalSearchControllerProvider).filter.scope;
    context.push(
      '/search/results?q=${Uri.encodeQueryComponent(trimmed)}&tab=${scope.name}',
    );
  }

  Future<void> _openFilterSheet() async {
    final current = ref.read(globalSearchControllerProvider).filter;
    var draft = current;

    final applied = await showModalBottomSheet<GlobalSearchFilter>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Search Filters',
                          style:
                              Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              draft = const GlobalSearchFilter();
                            });
                          },
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Category',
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
                        for (final scope in SearchCategoryScope.values)
                          ChoiceChip(
                            label: Text(scope.label),
                            selected: draft.scope == scope,
                            onSelected: (_) => setSheetState(
                              () => draft = draft.copyWith(scope: scope),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppSwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Telehealth available only'),
                      value: draft.telehealthOnly,
                      onChanged: (v) => setSheetState(
                        () => draft = draft.copyWith(telehealthOnly: v),
                      ),
                    ),
                    AppSwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Open appointment slots only'),
                      value: draft.availableOnly,
                      onChanged: (v) => setSheetState(
                        () => draft = draft.copyWith(availableOnly: v),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Maximum Consultation Fee',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Any'),
                          selected: draft.maxFee == null,
                          onSelected: (_) => setSheetState(
                            () => draft = draft.copyWith(clearMaxFee: true),
                          ),
                        ),
                        for (final fee in [100.0, 150.0, 200.0])
                          ChoiceChip(
                            label: Text('≤ ₹${fee.round()}'),
                            selected: draft.maxFee == fee,
                            onSelected: (_) => setSheetState(
                              () => draft = draft.copyWith(maxFee: fee),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      key: const Key('applySearchFiltersButton'),
                      onPressed: () => Navigator.of(sheetCtx).pop(draft),
                      child: const Text('Apply Filters'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (applied != null) {
      await ref
          .read(globalSearchControllerProvider.notifier)
          .updateFilter(applied);
    }
  }

  Future<void> _confirmClearHistory() async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Clear all search history?',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'This will remove all of your recent search queries from this device.',
                  style: Theme.of(sheetCtx).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('confirmClearHistoryButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  child: const Text('Clear History'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirm == true) {
      await ref.read(globalSearchControllerProvider.notifier).clearAllHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final searchState = ref.watch(globalSearchControllerProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final trimmed = searchState.query.trim();

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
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
                            context.go('/home');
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
                      Expanded(
                        child: Text(
                          'Search',
                          textAlign: TextAlign.center,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('searchFilterButton'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: _openFilterSheet,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: searchState.filter.hasActiveFilters
                                ? (isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer)
                                : surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: searchState.filter.hasActiveFilters
                                  ? primaryColor
                                  : borderColor,
                            ),
                          ),
                          child: Icon(
                            LucideIcons.slidersHorizontal,
                            size: 18,
                            color: searchState.filter.hasActiveFilters
                                ? primaryColor
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    key: const Key('globalSearchInput'),
                    controller: _searchController,
                    focusNode: _focusNode,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => ref
                        .read(globalSearchControllerProvider.notifier)
                        .setQuery(v),
                    onSubmitted: _submitQuery,
                    decoration: InputDecoration(
                      hintText:
                          'Search doctors, specialties, facilities, articles...',
                      prefixIcon: const Icon(LucideIcons.search, size: 19),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              key: const Key('clearSearchQueryButton'),
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                ref
                                    .read(
                                      globalSearchControllerProvider.notifier,
                                    )
                                    .setQuery('');
                              },
                              icon: const Icon(Icons.close_rounded, size: 19),
                            )
                          : null,
                    ),
                  ),
                ),
                if (searchState.filter.hasActiveFilters)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (searchState.filter.scope !=
                              SearchCategoryScope.all)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Chip(
                                label: Text(searchState.filter.scope.label),
                                onDeleted: () => ref
                                    .read(
                                      globalSearchControllerProvider.notifier,
                                    )
                                    .updateFilter(
                                      searchState.filter.copyWith(
                                        scope: SearchCategoryScope.all,
                                      ),
                                    ),
                              ),
                            ),
                          if (searchState.filter.telehealthOnly)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Chip(
                                label: const Text('Telehealth'),
                                onDeleted: () => ref
                                    .read(
                                      globalSearchControllerProvider.notifier,
                                    )
                                    .updateFilter(
                                      searchState.filter
                                          .copyWith(telehealthOnly: false),
                                    ),
                              ),
                            ),
                          if (searchState.filter.availableOnly)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Chip(
                                label: const Text('Available'),
                                onDeleted: () => ref
                                    .read(
                                      globalSearchControllerProvider.notifier,
                                    )
                                    .updateFilter(
                                      searchState.filter
                                          .copyWith(availableOnly: false),
                                    ),
                              ),
                            ),
                          if (searchState.filter.maxFee != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Chip(
                                label: Text(
                                  '≤ ₹${searchState.filter.maxFee!.round()}',
                                ),
                                onDeleted: () => ref
                                    .read(
                                      globalSearchControllerProvider.notifier,
                                    )
                                    .updateFilter(
                                      searchState.filter
                                          .copyWith(clearMaxFee: true),
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      if (isOffline)
                        _SearchOfflineView(
                          isDark: isDark,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          onRetry: () => ref
                              .read(globalSearchControllerProvider.notifier)
                              .searchNow(),
                        )
                      else if (trimmed.isEmpty)
                        _InitialDiscoveryView(
                          recentSearches: searchState.recentSearches,
                          popularTerms: _popularTerms,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          subtleText: subtleText,
                          onCategoryTap: (scope) {
                            context.push(
                              '/search/results?q=&tab=${scope.name}',
                            );
                          },
                          onPickTerm: (term) {
                            _searchController.text = term;
                            ref
                                .read(globalSearchControllerProvider.notifier)
                                .searchNow(term);
                          },
                          onRemoveRecent: (term) => ref
                              .read(globalSearchControllerProvider.notifier)
                              .removeRecentSearch(term),
                          onClearAllHistory: _confirmClearHistory,
                        )
                      else if (trimmed.length == 1)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3E3A)
                                : AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.info,
                                size: 17,
                                color: primaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Type at least 2 characters to search doctors, specialties, facilities, or articles.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (searchState.errorMessage != null)
                        _SearchErrorView(
                          message: searchState.errorMessage!,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          onRetry: () => ref
                              .read(globalSearchControllerProvider.notifier)
                              .searchNow(),
                        )
                      else if (searchState.isLoading)
                        _SearchLoadingSkeleton(
                          isDark: isDark,
                          borderColor: borderColor,
                        )
                      else if (searchState.suggestions.isEmpty)
                        _NoMatchesView(
                          query: trimmed,
                          hasFilters: searchState.filter.hasActiveFilters,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          subtleText: subtleText,
                          onClearFilters: () => ref
                              .read(globalSearchControllerProvider.notifier)
                              .clearFilters(),
                          onBrowseAll: () => context.go('/doctors'),
                        )
                      else
                        _SuggestionsResultsList(
                          query: trimmed,
                          suggestions: searchState.suggestions,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          subtleText: subtleText,
                          onSeeAllResults: () => _submitQuery(trimmed),
                          onDoctorTap: (docId) {
                            ref
                                .read(globalSearchControllerProvider.notifier)
                                .saveSearchTerm(trimmed);
                            context.push('/doctors/$docId');
                          },
                          onSpecialtyTap: (specialty) {
                            ref
                                .read(globalSearchControllerProvider.notifier)
                                .saveSearchTerm(specialty);
                            ref
                                .read(doctorFilterProvider.notifier)
                                .setSpecialty(specialty);
                            context.go('/doctors');
                          },
                          onFacilityTap: (facility) {
                            ref
                                .read(globalSearchControllerProvider.notifier)
                                .saveSearchTerm(facility.name);
                            showFacilityDetailSheet(context, ref, facility);
                          },
                          onArticleTap: (article) {
                            ref
                                .read(globalSearchControllerProvider.notifier)
                                .saveSearchTerm(article.title);
                            showArticleDetailSheet(context, ref, article);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InitialDiscoveryView extends StatelessWidget {
  const _InitialDiscoveryView({
    required this.recentSearches,
    required this.popularTerms,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onCategoryTap,
    required this.onPickTerm,
    required this.onRemoveRecent,
    required this.onClearAllHistory,
  });

  final List<String> recentSearches;
  final List<String> popularTerms;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final ValueChanged<SearchCategoryScope> onCategoryTap;
  final ValueChanged<String> onPickTerm;
  final ValueChanged<String> onRemoveRecent;
  final VoidCallback onClearAllHistory;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'DISCOVER CARE',
          style: textTheme.labelSmall?.copyWith(
            color: primaryColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Find what you are looking for.',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        Text(
          'Browse by category',
          style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _CategoryCard(
                label: 'Doctors',
                subtitle: 'Verified specialists',
                icon: LucideIcons.stethoscope,
                accent: primaryColor,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                onTap: () => onCategoryTap(SearchCategoryScope.doctors),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CategoryCard(
                label: 'Specialties',
                subtitle: '15 medical areas',
                icon: LucideIcons.layoutGrid,
                accent: const Color(0xFF0284C7),
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                onTap: () => onCategoryTap(SearchCategoryScope.specialties),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _CategoryCard(
                label: 'Facilities',
                subtitle: 'Clinics & labs',
                icon: LucideIcons.building2,
                accent: const Color(0xFF7C3AED),
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                onTap: () => onCategoryTap(SearchCategoryScope.facilities),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CategoryCard(
                label: 'Articles',
                subtitle: 'Health tips & guides',
                icon: LucideIcons.bookOpen,
                accent: const Color(0xFFD97706),
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                onTap: () => onCategoryTap(SearchCategoryScope.articles),
              ),
            ),
          ],
        ),
        if (recentSearches.isNotEmpty) ...[
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Recent searches',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                key: const Key('clearAllHistoryButton'),
                onPressed: onClearAllHistory,
                child: const Text('Clear All'),
              ),
            ],
          ),
          for (final term in recentSearches)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(LucideIcons.clock, size: 17, color: subtleText),
              title: Text(term),
              trailing: IconButton(
                tooltip: 'Remove $term',
                onPressed: () => onRemoveRecent(term),
                icon: Icon(Icons.close_rounded, size: 17, color: subtleText),
              ),
              onTap: () => onPickTerm(term),
            ),
        ],
        const SizedBox(height: 18),
        Text(
          'Popular searches',
          style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final term in popularTerms)
              ActionChip(
                label: Text(term),
                onPressed: () => onPickTerm(term),
              ),
          ],
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: accent.withValues(alpha: 0.14),
              child: Icon(icon, size: 18, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: subtleText,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionsResultsList extends StatelessWidget {
  const _SuggestionsResultsList({
    required this.query,
    required this.suggestions,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onSeeAllResults,
    required this.onDoctorTap,
    required this.onSpecialtyTap,
    required this.onFacilityTap,
    required this.onArticleTap,
  });

  final String query;
  final GlobalSearchSuggestions suggestions;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onSeeAllResults;
  final ValueChanged<String> onDoctorTap;
  final ValueChanged<String> onSpecialtyTap;
  final ValueChanged<dynamic> onFacilityTap;
  final ValueChanged<dynamic> onArticleTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (suggestions.doctors.isNotEmpty) ...[
          Text(
            'Doctors',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final doc in suggestions.doctors)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      Color(doc.accentHex).withValues(alpha: 0.14),
                  child: Text(
                    doc.initials,
                    style: TextStyle(
                      color: Color(doc.accentHex),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                title: _HighlightedText(
                  text: doc.fullName,
                  query: query,
                  highlightColor: primaryColor,
                ),
                subtitle: Text(
                  '${doc.specialty} • ${DateFormatters.currency(doc.consultationFee)}',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onDoctorTap(doc.id),
              ),
            ),
          const SizedBox(height: 10),
        ],
        if (suggestions.specialties.isNotEmpty) ...[
          Text(
            'Specialties',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final specialty in suggestions.specialties)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isDark
                      ? const Color(0xFF0E3E3A)
                      : AppColors.primaryContainer,
                  child: Icon(
                    LucideIcons.stethoscope,
                    size: 17,
                    color: primaryColor,
                  ),
                ),
                title: _HighlightedText(
                  text: specialty,
                  query: query,
                  highlightColor: primaryColor,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onSpecialtyTap(specialty),
              ),
            ),
          const SizedBox(height: 10),
        ],
        if (suggestions.facilities.isNotEmpty) ...[
          Text(
            'Facilities',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final facility in suggestions.facilities)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.building2, size: 17),
                ),
                title: _HighlightedText(
                  text: facility.name,
                  query: query,
                  highlightColor: primaryColor,
                ),
                subtitle: Text(
                  '${facility.category.label} • ${facility.distanceKm} km',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onFacilityTap(facility),
              ),
            ),
          const SizedBox(height: 10),
        ],
        if (suggestions.articles.isNotEmpty) ...[
          Text(
            'Health Articles',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final article in suggestions.articles)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(LucideIcons.bookOpen, size: 17),
                ),
                title: _HighlightedText(
                  text: article.title,
                  query: query,
                  highlightColor: primaryColor,
                ),
                subtitle: Text(
                  '${article.category} • ${article.readingTimeMinutes} min read',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => onArticleTap(article),
              ),
            ),
        ],
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('seeAllSearchResultsButton'),
          onPressed: onSeeAllResults,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'See all results for "$query"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        ),
      ],
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({
    required this.text,
    required this.query,
    required this.highlightColor,
  });

  final String text;
  final String query;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final matchIndex = lowerText.indexOf(lowerQuery);
    if (matchIndex < 0 || query.isEmpty) {
      return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
    }

    final before = text.substring(0, matchIndex);
    final match = text.substring(matchIndex, matchIndex + query.length);
    final after = text.substring(matchIndex + query.length);

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: before),
          TextSpan(
            text: match,
            style: TextStyle(
              color: highlightColor,
              fontWeight: FontWeight.w800,
              backgroundColor: highlightColor.withValues(alpha: 0.14),
            ),
          ),
          TextSpan(text: after),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _SearchLoadingSkeleton extends StatelessWidget {
  const _SearchLoadingSkeleton({
    required this.isDark,
    required this.borderColor,
  });

  final bool isDark;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 4; i++)
          Container(
            height: 68,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
          ),
      ],
    );
  }
}

class _NoMatchesView extends StatelessWidget {
  const _NoMatchesView({
    required this.query,
    required this.hasFilters,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onClearFilters,
    required this.onBrowseAll,
  });

  final String query;
  final bool hasFilters;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onClearFilters;
  final VoidCallback onBrowseAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor:
                isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
            child: Icon(LucideIcons.searchX, size: 24, color: primaryColor),
          ),
          const SizedBox(height: 12),
          Text(
            'No matches found',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'No results for "$query". Try another keyword or browse all categories.',
            textAlign: TextAlign.center,
            style:
                Theme.of(context).textTheme.bodySmall?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onBrowseAll,
            child: const Text('Browse All Doctors'),
          ),
          if (hasFilters) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onClearFilters,
              child: const Text('Clear Filters'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SearchOfflineView extends StatelessWidget {
  const _SearchOfflineView({
    required this.isDark,
    required this.borderColor,
    required this.surfaceColor,
    required this.onRetry,
  });

  final bool isDark;
  final Color borderColor;
  final Color surfaceColor;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Icon(Icons.wifi_off_rounded, size: 32, color: AppColors.warning),
          const SizedBox(height: 10),
          Text(
            'You are offline',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Reconnect to the internet to run live global search.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: onRetry, child: const Text('Try Again')),
        ],
      ),
    );
  }
}

class _SearchErrorView extends StatelessWidget {
  const _SearchErrorView({
    required this.message,
    required this.borderColor,
    required this.surfaceColor,
    required this.onRetry,
  });

  final String message;
  final Color borderColor;
  final Color surfaceColor;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded, size: 32, color: AppColors.error),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: onRetry, child: const Text('Try Again')),
        ],
      ),
    );
  }
}
