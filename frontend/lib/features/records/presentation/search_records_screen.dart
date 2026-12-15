import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/record_filter_sort_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SearchRecordsScreen extends ConsumerStatefulWidget {
  const SearchRecordsScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
  });

  final String initialQuery;
  final RecordCategory? initialCategory;

  @override
  ConsumerState<SearchRecordsScreen> createState() =>
      _SearchRecordsScreenState();
}

class _SearchRecordsScreenState extends ConsumerState<SearchRecordsScreen> {
  static const String _recentKey = 'healora_records_recent_searches_v1';
  static const String _historyEnabledKey =
      'healora_records_search_history_enabled_v1';

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<String> _recentSearches = const [
    'Blood test',
    'Prescription',
    'Annual health checkup',
  ];
  bool _historyEnabled = true;

  String _query = '';
  bool _submitted = false;
  bool _isGridView = false;

  RecordCollectionFilter _filter = const RecordCollectionFilter();
  RecordSortOption _sortOrder = RecordSortOption.relevant;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
    _searchController.text = widget.initialQuery;
    if (widget.initialCategory != null) {
      _filter = _filter.copyWith(categories: {widget.initialCategory!});
      _submitted = true;
    } else if (widget.initialQuery.trim().isNotEmpty) {
      _submitted = true;
    }
    _loadSearchPrefs();
    if (!_submitted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadSearchPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_historyEnabledKey);
      final saved = prefs.getStringList(_recentKey);
      if (!mounted) return;
      setState(() {
        if (enabled != null) _historyEnabled = enabled;
        if (saved != null) _recentSearches = saved;
      });
    } catch (_) {
      // Fallback to in-memory defaults when storage is unavailable.
    }
  }

  Future<void> _saveRecentQuery(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !_historyEnabled) return;
    final next = [
      trimmed,
      ..._recentSearches
          .where((q) => q.toLowerCase() != trimmed.toLowerCase()),
    ].take(8).toList();
    setState(() => _recentSearches = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, next);
    } catch (_) {}
  }

  Future<void> _removeRecentQuery(String query) async {
    final next = _recentSearches.where((q) => q != query).toList();
    setState(() => _recentSearches = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, next);
    } catch (_) {}
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(dialogCtx).colorScheme.onSurfaceVariant;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF3E181B) : AppColors.errorBg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.history_toggle_off_rounded,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Clear search history?',
                textAlign: TextAlign.center,
                style: Theme.of(dialogCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your recent medical record searches will be removed. Your medical records will not be affected.',
                textAlign: TextAlign.center,
                style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(
                      color: subtleText,
                      height: 1.4,
                    ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 42),
                  ),
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: const Text('Clear History'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                    minimumSize: const Size(double.infinity, 42),
                  ),
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed != true) return;
    setState(() => _recentSearches = const []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, const []);
    } catch (_) {}
  }

  void _runSearch(String raw) {
    final trimmed = raw.trim();
    _searchFocusNode.unfocus();
    setState(() {
      _query = trimmed;
      _searchController.text = trimmed;
      _submitted = trimmed.isNotEmpty || _activeFilterCount > 0;
    });
    if (trimmed.isNotEmpty) {
      _saveRecentQuery(trimmed);
    }
  }

  int get _activeFilterCount => _filter.activeCount;
  Set<RecordCategory> get _selectedCategories => _filter.categories;

  void _clearAllFilters({bool clearQuery = true}) {
    setState(() {
      if (clearQuery) {
        _query = '';
        _searchController.clear();
        _submitted = false;
      }
      _filter = const RecordCollectionFilter();
    });
  }

  List<MedicalRecord> _filterAndSortResults(List<MedicalRecord> records) {
    return applyRecordFilterAndSort(
      records,
      filter: _filter,
      sortOrder: _sortOrder,
      query: _query,
    );
  }

  Future<void> _showAdvancedFilterSheet(List<MedicalRecord> allRecords) async {
    final updated = await showRecordFiltersSheet(
      context,
      initialFilter: _filter,
      allRecords: allRecords,
      currentQuery: _query,
      isOffline: ref.read(dashboardOfflineProvider),
    );
    if (updated != null && mounted) {
      setState(() {
        _filter = updated;
        _submitted = _query.trim().isNotEmpty || _filter.activeCount > 0;
      });
    }
  }

  Future<void> _showSortResultsSheet() async {
    final updated = await showRecordSortSheet(
      context,
      currentSort: _sortOrder,
    );
    if (updated != null && mounted) {
      setState(() => _sortOrder = updated);
    }
  }

  Future<void> _showResultActionsSheet(MedicalRecord record) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final surfaceAlt =
            isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC);
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(sheetCtx).textTheme;

        Widget row(String id, IconData icon, String label,
            {bool destructive = false}) {
          final color = destructive
              ? AppColors.error
              : Theme.of(sheetCtx).colorScheme.onSurface;
          return InkWell(
            onTap: () => Navigator.of(sheetCtx).pop(id),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
              child: Row(
                children: [
                  Icon(icon, size: 19, color: destructive ? color : subtleText),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Text(
                  record.title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)}',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 10),
                row('view', LucideIcons.eye, 'View Details'),
                row('preview', LucideIcons.fileText, 'Preview Document'),
                row('edit', LucideIcons.pencil, 'Edit Record'),
                row('download', LucideIcons.download, 'Download'),
                row('share', LucideIcons.share2, 'Share'),
                Divider(height: 12, color: borderColor),
                row('delete', LucideIcons.trash2, 'Delete', destructive: true),
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: surfaceAlt,
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;
    switch (action) {
      case 'view':
        context.push('/records/${record.id}');
      case 'preview':
        if (record.attachmentLabel != null &&
            record.attachmentLabel!.trim().isNotEmpty) {
          context.push('/records/${record.id}/viewer');
        } else {
          context.push('/records/${record.id}');
        }
      case 'download':
        context.push('/records/${record.id}/share-download?mode=download');
      case 'edit':
        context.push('/records/${record.id}/edit');
      case 'share':
        await showShareRecordSheet(context, record);
      case 'delete':
        await showDeleteRecordSheet(context, ref, record);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final allRecordsAsync = ref.watch(allPatientRecordsProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final hasActiveFilters = _activeFilterCount > 0;
    final allRecords = allRecordsAsync.value ?? const <MedicalRecord>[];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 768;
            final hPadding = isTablet ? 28.0 : 20.0;
            final largeScale =
                MediaQuery.textScalerOf(context).scale(1.0) >= 1.25;

            final searchField = Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _searchFocusNode.hasFocus ? primaryColor : borderColor,
                  width: _searchFocusNode.hasFocus ? 1.5 : 1,
                ),
              ),
              child: TextField(
                key: const Key('searchRecordsInput'),
                controller: _searchController,
                focusNode: _searchFocusNode,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  setState(() {
                    _query = value;
                    if (value.trim().isEmpty && _activeFilterCount == 0) {
                      _submitted = false;
                    }
                  });
                },
                onSubmitted: _runSearch,
                decoration: InputDecoration(
                  hintText: 'Search your medical records',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  prefixIcon: Icon(
                    LucideIcons.search,
                    size: 18,
                    color: subtleText,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                              if (_activeFilterCount == 0) {
                                _submitted = false;
                              }
                            });
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            );

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(hPadding, 12, hPadding, 10),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/records');
                          }
                        },
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 18),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Search Records',
                          textAlign: TextAlign.center,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          InkWell(
                            onTap: () => _showAdvancedFilterSheet(allRecords),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: hasActiveFilters
                                      ? primaryColor
                                      : borderColor,
                                ),
                              ),
                              child: Icon(
                                LucideIcons.slidersHorizontal,
                                size: 18,
                                color: hasActiveFilters ? primaryColor : null,
                              ),
                            ),
                          ),
                          if (hasActiveFilters)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryColor,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$_activeFilterCount',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(hPadding, 0, hPadding, 10),
                  child: searchField,
                ),
                Expanded(
                  child: allRecordsAsync.when(
                    loading: () => _SearchSkeletonView(hPadding: hPadding),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF33181A)
                                    : AppColors.errorBg,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.cloud_off_rounded,
                                color: AppColors.error,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              "Couldn't search your records.",
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Something went wrong. Please try again.',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: isDark
                                    ? AppColors.darkBackground
                                    : Colors.white,
                                minimumSize: const Size(150, 42),
                              ),
                              onPressed: () => ref
                                  .read(allPatientRecordsProvider.notifier)
                                  .refresh(),
                              child: const Text('Retry Search'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (records) {
                      if (isOffline) {
                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            4,
                            hPadding,
                            32,
                          ),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF31240C)
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.wifi_off_rounded,
                                    size: 18,
                                    color: AppColors.warningText,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      "You're offline. Connect to the internet to search your medical records.",
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? const Color(0xFFFDE68A)
                                            : AppColors.warningText,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => ref
                                        .read(
                                          allPatientRecordsProvider.notifier,
                                        )
                                        .refresh(),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            _BrowseCategoriesPillsSection(
                              records: records,
                              onCategoryTap: (cat) => context.push(
                                '/records/all?category=${recordCategoryToApi(cat)}',
                              ),
                              onViewAllTap: () =>
                                  context.push('/records/categories'),
                            ),
                          ],
                        );
                      }

                      if (records.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF103132)
                                        : const Color(0xFFCCFBF1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    LucideIcons.folderOpen,
                                    color: primaryColor,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'Your health library is empty.',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Add your first medical document to start building your personal health library.',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                    minimumSize: const Size(210, 44),
                                  ),
                                  onPressed: () =>
                                      context.push('/records/upload'),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add Medical Record'),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: () =>
                                      context.push('/records/categories'),
                                  child: const Text('Browse Categories'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final q = _query.trim().toLowerCase();
                      final isTypingSuggestions = q.isNotEmpty && !_submitted;
                      final results = _filterAndSortResults(records);

                      if (isTablet) {
                        return Padding(
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            4,
                            hPadding,
                            24,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 280,
                                child: ListView(
                                  children: [
                                    if (_recentSearches.isNotEmpty) ...[
                                      _RecentSearchesSection(
                                        searches: _recentSearches,
                                        historyEnabled: _historyEnabled,
                                        onTapSearch: _runSearch,
                                        onRemove: _removeRecentQuery,
                                        onClearAll: _confirmClearHistory,
                                        onEnableSettings: () => setState(
                                          () => _historyEnabled = true,
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                    ],
                                    _BrowseCategoriesPillsSection(
                                      records: records,
                                      verticalList: true,
                                      onCategoryTap: (cat) {
                                        setState(() {
                                          _filter = _filter.copyWith(
                                            categories: {cat},
                                          );
                                          _submitted = true;
                                        });
                                      },
                                      onViewAllTap: () =>
                                          context.push('/records/categories'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _buildResultsList(
                                  records: results,
                                  query: _query.trim(),
                                  isTablet: true,
                                  largeScale: largeScale,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      if (isTypingSuggestions) {
                        return _LiveSuggestionsView(
                          hPadding: hPadding,
                          query: _query.trim(),
                          allRecords: records,
                          onTapRecord: (r) => context.push('/records/${r.id}'),
                          onTapCategory: (cat) {
                            setState(() {
                              _filter = _filter.copyWith(categories: {cat});
                              _submitted = true;
                            });
                          },
                          onTapDoctor: (doc) {
                            setState(() {
                              _filter = _filter.copyWith(doctor: doc);
                              _query = '';
                              _searchController.clear();
                              _submitted = true;
                            });
                          },
                          onTapFacility: (fac) {
                            setState(() {
                              _filter = _filter.copyWith(facility: fac);
                              _query = '';
                              _searchController.clear();
                              _submitted = true;
                            });
                          },
                          onSearchAnyway: () => _runSearch(_query),
                        );
                      }

                      if (!_submitted && q.isEmpty && !hasActiveFilters) {
                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            4,
                            hPadding,
                            32,
                          ),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF103132)
                                          : const Color(0xFFCCFBF1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      LucideIcons.search,
                                      color: primaryColor,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Find the record you need.',
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Search by document name, doctor, category or healthcare facility.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            _RecentSearchesSection(
                              searches: _recentSearches,
                              historyEnabled: _historyEnabled,
                              onTapSearch: _runSearch,
                              onRemove: _removeRecentQuery,
                              onClearAll: _confirmClearHistory,
                              onEnableSettings: () =>
                                  setState(() => _historyEnabled = true),
                            ),
                            const SizedBox(height: 20),
                            _BrowseCategoriesPillsSection(
                              records: records,
                              onCategoryTap: (cat) {
                                setState(() {
                                  _filter = _filter.copyWith(categories: {cat});
                                  _submitted = true;
                                });
                              },
                              onViewAllTap: () =>
                                  context.push('/records/categories'),
                            ),
                          ],
                        );
                      }

                      return Padding(
                        padding: EdgeInsets.fromLTRB(hPadding, 0, hPadding, 0),
                        child: _buildResultsList(
                          records: results,
                          query: _query.trim(),
                          isTablet: false,
                          largeScale: largeScale,
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildResultsList({
    required List<MedicalRecord> records,
    required String query,
    required bool isTablet,
    required bool largeScale,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (!isTablet &&
            _filter.datePreset == RecordDatePreset.anyTime &&
            _filter.fileTypeGroup == null &&
            _filter.doctor == null &&
            _filter.facility == null &&
            !_filter.hasAttachmentOnly) ...[
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _selectedCategories.isEmpty,
                    onSelected: (_) => setState(
                      () => _filter = _filter.copyWith(categories: {}),
                    ),
                  ),
                ),
                for (final cat in browseDocumentCategories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat.label),
                      selected: _selectedCategories.contains(cat),
                      onSelected: (_) => setState(() {
                        if (_selectedCategories.contains(cat)) {
                          _filter = _filter.copyWith(categories: {});
                        } else {
                          _filter = _filter.copyWith(categories: {cat});
                        }
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_activeFilterCount > 0) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final cat in _selectedCategories)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(cat.label),
                  onDeleted: () {
                    final next = {..._selectedCategories}..remove(cat);
                    setState(() => _filter = _filter.copyWith(categories: next));
                  },
                ),
              if (_filter.datePreset != RecordDatePreset.anyTime)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_filter.datePreset.label),
                  onDeleted: () => setState(
                    () => _filter = _filter.copyWith(
                      datePreset: RecordDatePreset.anyTime,
                      clearCustomDateRange: true,
                    ),
                  ),
                ),
              if (_filter.fileTypeGroup != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    _filter.fileTypeGroup == 'IMAGE'
                        ? 'JPG / PNG'
                        : _filter.fileTypeGroup!,
                  ),
                  onDeleted: () => setState(
                    () => _filter = _filter.copyWith(clearFileTypeGroup: true),
                  ),
                ),
              if (_filter.doctor != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_filter.doctor!),
                  onDeleted: () => setState(
                    () => _filter = _filter.copyWith(clearDoctor: true),
                  ),
                ),
              if (_filter.facility != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(_filter.facility!),
                  onDeleted: () => setState(
                    () => _filter = _filter.copyWith(clearFacility: true),
                  ),
                ),
              if (_filter.hasAttachmentOnly)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('With attachments'),
                  onDeleted: () => setState(
                    () => _filter = _filter.copyWith(hasAttachmentOnly: false),
                  ),
                ),
              TextButton(
                onPressed: () => _clearAllFilters(clearQuery: false),
                child: const Text('Clear Filters'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Search Results',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${records.length} ${records.length == 1 ? 'record' : 'records'} found'
                    '${query.isNotEmpty ? ' • Results for "$query"' : ''}',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: _showSortResultsSheet,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(LucideIcons.arrowUpDown, size: 15, color: subtleText),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => setState(() => _isGridView = !_isGridView),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  _isGridView ? LucideIcons.list : LucideIcons.layoutGrid,
                  size: 15,
                  color: subtleText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (records.isEmpty) ...[
          const SizedBox(height: 28),
          Center(
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF103132)
                        : const Color(0xFFCCFBF1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(LucideIcons.searchX, color: primaryColor, size: 24),
                ),
                const SizedBox(height: 14),
                Text(
                  'No matching records.',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "We couldn't find any medical records matching your search. Try checking your spelling or removing some filters.",
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 16),
                if (_activeFilterCount > 0) ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                      minimumSize: const Size(200, 42),
                    ),
                    onPressed: () => _clearAllFilters(clearQuery: false),
                    child: const Text('Clear Filters'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(200, 40),
                  ),
                  onPressed: _clearAllFilters,
                  child: const Text('Clear Search'),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => context.push('/records/all'),
                  child: const Text('View All Records'),
                ),
              ],
            ),
          ),
        ] else if (_isGridView || isTablet) ...[
          _SearchGrid(
            records: records,
            query: query,
            columns: (largeScale && !isTablet) ? 1 : 2,
            onTapRecord: (r) => context.push('/records/${r.id}'),
            onMenuTap: _showResultActionsSheet,
          ),
          const SizedBox(height: 20),
          _EndOfSearchFooter(subtleText: subtleText),
        ] else ...[
          for (int i = 0; i < records.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _SearchListCard(
              record: records[i],
              query: query,
              onTap: () => context.push('/records/${records[i].id}'),
              onMenuTap: () => _showResultActionsSheet(records[i]),
            ),
          ],
          const SizedBox(height: 20),
          _EndOfSearchFooter(subtleText: subtleText),
        ],
      ],
    );
  }
}

class _RecentSearchesSection extends StatelessWidget {
  const _RecentSearchesSection({
    required this.searches,
    required this.historyEnabled,
    required this.onTapSearch,
    required this.onRemove,
    required this.onClearAll,
    required this.onEnableSettings,
  });

  final List<String> searches;
  final bool historyEnabled;
  final ValueChanged<String> onTapSearch;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearAll;
  final VoidCallback onEnableSettings;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    if (!historyEnabled) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(Icons.history_toggle_off_rounded, color: subtleText, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent searches are off',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Searches are not saved to this device for privacy.',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onEnableSettings,
              child: const Text('Settings'),
            ),
          ],
        ),
      );
    }

    if (searches.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Searches',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: onClearAll,
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                minimumSize: const Size(0, 30),
              ),
              child: const Text('Clear All'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final term in searches)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: ListTile(
              dense: true,
              leading: Icon(LucideIcons.history, size: 17, color: subtleText),
              title: Text(
                term,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              trailing: IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => onRemove(term),
                icon: Icon(Icons.close_rounded, size: 16, color: subtleText),
              ),
              onTap: () => onTapSearch(term),
            ),
          ),
      ],
    );
  }
}

class _BrowseCategoriesPillsSection extends StatelessWidget {
  const _BrowseCategoriesPillsSection({
    required this.records,
    this.verticalList = false,
    required this.onCategoryTap,
    required this.onViewAllTap,
  });

  final List<MedicalRecord> records;
  final bool verticalList;
  final ValueChanged<RecordCategory> onCategoryTap;
  final VoidCallback onViewAllTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final textTheme = Theme.of(context).textTheme;

    Widget chipFor(RecordCategory category) {
      final visual = recordCategoryVisual(category, isDark: isDark);
      return InkWell(
        onTap: () => onCategoryTap(category),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: verticalList ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: visual.tint,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(visual.icon, color: visual.accent, size: 14),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Browse by Category',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: onViewAllTap,
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                minimumSize: const Size(0, 30),
              ),
              child: const Text('View All Categories'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (verticalList)
          Column(
            children: [
              for (final cat in browseDocumentCategories) ...[
                chipFor(cat),
                const SizedBox(height: 8),
              ],
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cat in browseDocumentCategories) chipFor(cat),
            ],
          ),
      ],
    );
  }
}

class _LiveSuggestionsView extends StatelessWidget {
  const _LiveSuggestionsView({
    required this.hPadding,
    required this.query,
    required this.allRecords,
    required this.onTapRecord,
    required this.onTapCategory,
    required this.onTapDoctor,
    required this.onTapFacility,
    required this.onSearchAnyway,
  });

  final double hPadding;
  final String query;
  final List<MedicalRecord> allRecords;
  final ValueChanged<MedicalRecord> onTapRecord;
  final ValueChanged<RecordCategory> onTapCategory;
  final ValueChanged<String> onTapDoctor;
  final ValueChanged<String> onTapFacility;
  final VoidCallback onSearchAnyway;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final q = query.toLowerCase();

    final matchingRecords = allRecords
        .where((r) => r.title.toLowerCase().contains(q))
        .take(5)
        .toList();
    final matchingCategories = browseDocumentCategories
        .where((c) => c.label.toLowerCase().contains(q))
        .toList();
    final doctorCounts = <String, int>{};
    final facilityCounts = <String, int>{};
    for (final r in allRecords) {
      if (r.providerName.toLowerCase().contains(q)) {
        doctorCounts[r.providerName] = (doctorCounts[r.providerName] ?? 0) + 1;
      }
      if (r.facilityName.toLowerCase().contains(q)) {
        facilityCounts[r.facilityName] =
            (facilityCounts[r.facilityName] ?? 0) + 1;
      }
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(hPadding, 4, hPadding, 32),
      children: [
        if (matchingRecords.isNotEmpty) ...[
          Text(
            'SUGGESTED RECORDS',
            style: textTheme.labelSmall?.copyWith(
              color: subtleText,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          for (final rec in matchingRecords)
            _SuggestionTile(
              icon: recordCategoryVisual(rec.category, isDark: isDark).icon,
              iconBg: recordCategoryVisual(rec.category, isDark: isDark).tint,
              iconColor:
                  recordCategoryVisual(rec.category, isDark: isDark).accent,
              title: rec.title,
              subtitle:
                  '${rec.category.label} • ${DateFormatters.shortDate(rec.recordedDate)}',
              trailing: Icons.north_west_rounded,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: () => onTapRecord(rec),
            ),
          const SizedBox(height: 14),
        ],
        if (matchingCategories.isNotEmpty) ...[
          Text(
            'SUGGESTED CATEGORIES',
            style: textTheme.labelSmall?.copyWith(
              color: subtleText,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          for (final cat in matchingCategories)
            _SuggestionTile(
              icon: recordCategoryVisual(cat, isDark: isDark).icon,
              iconBg: recordCategoryVisual(cat, isDark: isDark).tint,
              iconColor: recordCategoryVisual(cat, isDark: isDark).accent,
              title: cat.label,
              subtitle:
                  'Category • ${allRecords.where((r) => r.category == cat).length} records',
              trailing: LucideIcons.search,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: () => onTapCategory(cat),
            ),
          const SizedBox(height: 14),
        ],
        if (doctorCounts.isNotEmpty) ...[
          Text(
            'DOCTORS',
            style: textTheme.labelSmall?.copyWith(
              color: subtleText,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          for (final entry in doctorCounts.entries)
            _SuggestionTile(
              icon: LucideIcons.stethoscope,
              iconBg: isDark ? const Color(0xFF103132) : const Color(0xFFE0F2FE),
              iconColor:
                  isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
              title: entry.key,
              subtitle: '${entry.value} matching ${entry.value == 1 ? 'record' : 'records'}',
              trailing: Icons.north_west_rounded,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: () => onTapDoctor(entry.key),
            ),
          const SizedBox(height: 14),
        ],
        if (facilityCounts.isNotEmpty) ...[
          Text(
            'HEALTHCARE FACILITIES',
            style: textTheme.labelSmall?.copyWith(
              color: subtleText,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          for (final entry in facilityCounts.entries)
            _SuggestionTile(
              icon: LucideIcons.building2,
              iconBg: isDark ? const Color(0xFF103132) : const Color(0xFFD1FAE5),
              iconColor: isDark ? AppColors.secondary : AppColors.primary,
              title: entry.key,
              subtitle: '${entry.value} matching ${entry.value == 1 ? 'record' : 'records'}',
              trailing: Icons.north_west_rounded,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: () => onTapFacility(entry.key),
            ),
          const SizedBox(height: 14),
        ],
        FilledButton.icon(
          onPressed: onSearchAnyway,
          icon: const Icon(LucideIcons.search, size: 16),
          label: Text('Search all records for "$query"'),
        ),
      ],
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final IconData trailing;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: ListTile(
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(
          trailing,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({
    required this.text,
    required this.query,
    required this.style,
    this.maxLines = 2,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final q = query.trim();
    if (q.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final lowerText = text.toLowerCase();
    final lowerQ = q.toLowerCase();
    final idx = lowerText.indexOf(lowerQ);
    if (idx < 0) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final highlightBg =
        isDark ? const Color(0xFF10403C) : const Color(0xFFCCFBF1);
    final highlightFg = isDark ? AppColors.secondary : AppColors.primary;

    return Text.rich(
      TextSpan(
        style: style,
        children: [
          if (idx > 0) TextSpan(text: text.substring(0, idx)),
          TextSpan(
            text: text.substring(idx, idx + q.length),
            style: TextStyle(
              backgroundColor: highlightBg,
              color: highlightFg,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (idx + q.length < text.length)
            TextSpan(text: text.substring(idx + q.length)),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _SearchListCard extends StatelessWidget {
  const _SearchListCard({
    required this.record,
    required this.query,
    required this.onTap,
    required this.onMenuTap,
  });

  final MedicalRecord record;
  final String query;
  final VoidCallback onTap;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(record.category, isDark: isDark);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: visual.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(visual.icon, color: visual.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HighlightedText(
                      text: record.title,
                      query: query,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${record.providerName} • ${record.facilityName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${recordFileTypeLabel(record)} • 1 attachment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onMenuTap,
                icon: Icon(Icons.more_vert_rounded, size: 20, color: subtleText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchGrid extends StatelessWidget {
  const _SearchGrid({
    required this.records,
    required this.query,
    required this.columns,
    required this.onTapRecord,
    required this.onMenuTap,
  });

  final List<MedicalRecord> records;
  final String query;
  final int columns;
  final ValueChanged<MedicalRecord> onTapRecord;
  final ValueChanged<MedicalRecord> onMenuTap;

  @override
  Widget build(BuildContext context) {
    Widget cardFor(MedicalRecord record) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(context).textTheme;
      final visual = recordCategoryVisual(record.category, isDark: isDark);

      return Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: InkWell(
          onTap: () => onTapRecord(record),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: visual.tint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(visual.icon, color: visual.accent, size: 19),
                    ),
                    Text(
                      recordFileTypeLabel(record),
                      style: textTheme.labelSmall?.copyWith(
                        color: subtleText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _HighlightedText(
                  text: record.title,
                  query: query,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  record.category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${DateFormatters.shortDate(record.recordedDate)} • 1 attachment',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => onMenuTap(record),
                      borderRadius: BorderRadius.circular(8),
                      child: Icon(
                        Icons.more_vert_rounded,
                        size: 16,
                        color: subtleText,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (columns <= 1) {
      return Column(
        children: [
          for (int i = 0; i < records.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cardFor(records[i]),
          ],
        ],
      );
    }

    return Column(
      children: [
        for (int start = 0; start < records.length; start += columns) ...[
          if (start > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int c = 0; c < columns; c++) ...[
                  if (c > 0) const SizedBox(width: 10),
                  Expanded(
                    child: start + c < records.length
                        ? cardFor(records[start + c])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EndOfSearchFooter extends StatelessWidget {
  const _EndOfSearchFooter({required this.subtleText});

  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.check_circle_outline_rounded, size: 15, color: subtleText),
        const SizedBox(width: 6),
        Text(
          "You've reached the end of your records.",
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: subtleText,
              ),
        ),
      ],
    );
  }
}

class _SearchSkeletonView extends StatelessWidget {
  const _SearchSkeletonView({required this.hPadding});

  final double hPadding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final blockColor =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    Widget box(double h) => Container(
          height: h,
          decoration: BoxDecoration(
            color: blockColor,
            borderRadius: BorderRadius.circular(14),
          ),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(hPadding, 4, hPadding, 24),
      children: [
        box(76),
        const SizedBox(height: 12),
        box(76),
        const SizedBox(height: 12),
        box(76),
      ],
    );
  }
}
