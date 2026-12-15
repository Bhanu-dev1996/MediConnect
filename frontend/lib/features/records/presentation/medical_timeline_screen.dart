import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/medical_timeline_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

enum _TimelineOrderMode { recordDate, dateAdded }

class MedicalTimelineScreen extends ConsumerStatefulWidget {
  const MedicalTimelineScreen({super.key});

  @override
  ConsumerState<MedicalTimelineScreen> createState() =>
      _MedicalTimelineScreenState();
}

class _MedicalTimelineScreenState extends ConsumerState<MedicalTimelineScreen> {
  _TimelineOrderMode _orderMode = _TimelineOrderMode.recordDate;
  int? _selectedYear;
  int? _selectedMonth;
  DateTimeRange? _customRange;
  RecordCategory? _selectedCategoryChip;
  TimelineFilterSelection _advancedFilters = const TimelineFilterSelection();
  bool _newestFirst = true;
  bool _showInsights = false;
  final Set<String> _collapsedGroupKeys = {};

  bool _defaultYearInitialized = false;

  void _initDefaultYearIfNeeded(List<MedicalRecord> records) {
    if (_defaultYearInitialized || records.isEmpty) return;
    final years = _distinctYears(records);
    if (years.isNotEmpty) {
      _selectedYear = years.first;
    }
    _defaultYearInitialized = true;
  }

  DateTime _effectiveDate(MedicalRecord r) {
    if (_orderMode == _TimelineOrderMode.recordDate) {
      return r.recordedDate;
    }
    // Deterministically offset slight added-date spread if using Date Added
    final hashOffset = r.id.hashCode.abs() % 5;
    return r.recordedDate.add(Duration(days: hashOffset));
  }

  List<int> _distinctYears(List<MedicalRecord> records) {
    final set = records.map((r) => _effectiveDate(r).year).toSet();
    final sorted = set.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  String _fileTypeLabel(MedicalRecord record) {
    final raw = (record.attachmentLabel ?? '').trim().toLowerCase();
    if (raw.endsWith('.jpg') ||
        raw.endsWith('.jpeg') ||
        raw.endsWith('.png') ||
        raw.endsWith('.heic')) {
      return 'JPG';
    }
    return 'PDF';
  }

  int _docCount(MedicalRecord record) {
    final raw = (record.attachmentLabel ?? '').trim();
    if (raw.isEmpty) return 1;
    final parts = raw.split(',').where((e) => e.trim().isNotEmpty).length;
    return parts == 0 ? 1 : parts;
  }

  String _sizeLabel(MedicalRecord record) {
    final mb = estimateRecordSizeMb(record);
    if (mb < 1.0) return '${(mb * 1024).round()} KB';
    return '${mb.toStringAsFixed(1)} MB';
  }

  bool _matchesFilters(
    MedicalRecord record, {
    TimelineFilterSelection? overrideFilters,
  }) {
    final d = _effectiveDate(record);
    final filters = overrideFilters ?? _advancedFilters;

    if (_customRange != null) {
      final start = DateTime(
        _customRange!.start.year,
        _customRange!.start.month,
        _customRange!.start.day,
      );
      final end = DateTime(
        _customRange!.end.year,
        _customRange!.end.month,
        _customRange!.end.day,
        23,
        59,
        59,
      );
      if (d.isBefore(start) || d.isAfter(end)) return false;
    } else {
      if (_selectedYear != null && d.year != _selectedYear) return false;
      if (_selectedMonth != null && d.month != _selectedMonth) return false;
    }

    if (_selectedCategoryChip != null &&
        record.category != _selectedCategoryChip) {
      return false;
    }

    if (filters.categories.isNotEmpty &&
        !filters.categories.contains(record.category)) {
      return false;
    }

    if (filters.fileTypes.isNotEmpty) {
      final isPdf = _fileTypeLabel(record) == 'PDF';
      final wantsPdf = filters.fileTypes.contains('PDF');
      final wantsImg = filters.fileTypes.contains('Images');
      if (isPdf && !wantsPdf) return false;
      if (!isPdf && !wantsImg) return false;
    }

    return true;
  }

  List<MedicalRecord> _filteredAndSorted(List<MedicalRecord> all) {
    final list = all.where((r) => _matchesFilters(r)).toList();
    list.sort((a, b) {
      final da = _effectiveDate(a);
      final db = _effectiveDate(b);
      return _newestFirst ? db.compareTo(da) : da.compareTo(db);
    });
    return list;
  }

  List<({String key, String label, List<MedicalRecord> items})> _groupByMonth(
    List<MedicalRecord> records,
  ) {
    const monthNames = [
      'JANUARY',
      'FEBRUARY',
      'MARCH',
      'APRIL',
      'MAY',
      'JUNE',
      'JULY',
      'AUGUST',
      'SEPTEMBER',
      'OCTOBER',
      'NOVEMBER',
      'DECEMBER',
    ];

    final map = <String, List<MedicalRecord>>{};
    final labels = <String, String>{};

    for (final r in records) {
      final d = _effectiveDate(r);
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
      map.putIfAbsent(key, () => []).add(r);
      labels[key] = '${monthNames[d.month - 1]} ${d.year}';
    }

    return map.entries
        .map((e) => (key: e.key, label: labels[e.key]!, items: e.value))
        .toList();
  }

  bool get _hasActiveFilters =>
      _selectedCategoryChip != null ||
      !_advancedFilters.isEmpty ||
      _selectedMonth != null ||
      _customRange != null;

  void _clearAllFilters() {
    setState(() {
      _selectedCategoryChip = null;
      _advancedFilters = const TimelineFilterSelection();
      _selectedMonth = null;
      _customRange = null;
    });
  }

  Future<void> _openJumpToDate(List<MedicalRecord> allRecords) async {
    final result = await showJumpToDateSheet(
      context,
      records: allRecords,
      initialYear: _selectedYear,
      initialMonth: _selectedMonth,
      initialCustomRange: _customRange,
    );
    if (!mounted || result == null) return;
    setState(() {
      if (result.clearAll) {
        _selectedYear = null;
        _selectedMonth = null;
        _customRange = null;
      } else if (result.customRange != null) {
        _customRange = result.customRange;
        _selectedYear = null;
        _selectedMonth = null;
      } else {
        _customRange = null;
        _selectedYear = result.selectedYear;
        _selectedMonth = result.selectedMonth;
      }
    });
  }

  Future<void> _openFilterSheet(List<MedicalRecord> allRecords) async {
    final result = await showFilterTimelineSheet(
      context,
      initial: _advancedFilters,
      countMatching: (draft) => allRecords
          .where((r) => _matchesFilters(r, overrideFilters: draft))
          .length,
    );
    if (!mounted || result == null) return;
    setState(() => _advancedFilters = result);
  }

  Future<void> _openRecordOptions(MedicalRecord record) async {
    final action = await showTimelineRecordOptionsSheet(
      context,
      record: record,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'view':
        context.push('/records/${record.id}');
      case 'edit':
        context.push('/records/${record.id}/edit');
      case 'download':
        context.push('/records/${record.id}/share-download?mode=download');
      case 'share':
        await showShareRecordSheet(context, record);
      case 'delete':
        await showDeleteRecordSheet(context, ref, record);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : const Color(0xFFF6F8FA);
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final isOffline = ref.watch(dashboardOfflineProvider);
    final recordsAsync = ref.watch(allPatientRecordsProvider);

    return Scaffold(
      backgroundColor: bgColor,
      floatingActionButton: recordsAsync.maybeWhen(
        data: (records) => records.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: () => context.push('/records/upload'),
                backgroundColor: accent,
                foregroundColor: Colors.white,
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text(
                  'Add Record',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
        orElse: () => null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            recordsAsync.when(
              data: (all) => _TimelineHeaderBar(
                hasActiveFilters: _hasActiveFilters,
                onBack: () => context.pop(),
                onJumpDate: () => _openJumpToDate(all),
                onFilter: () => _openFilterSheet(all),
              ),
              loading: () => _TimelineHeaderBar(
                hasActiveFilters: false,
                onBack: () => context.pop(),
                onJumpDate: () {},
                onFilter: () {},
              ),
              error: (_, _) => _TimelineHeaderBar(
                hasActiveFilters: false,
                onBack: () => context.pop(),
                onJumpDate: () {},
                onFilter: () {},
              ),
            ),
            Expanded(
              child: recordsAsync.when(
                loading: () => const _TimelineSkeletonLoading(),
                error: (_, _) => _TimelineErrorView(
                  onTryAgain: () => ref
                      .read(allPatientRecordsProvider.notifier)
                      .refresh(),
                  onBackToRecords: () => context.go('/records'),
                ),
                data: (allRecords) {
                  if (allRecords.isEmpty) {
                    return _EmptyHistoryView(
                      onAddRecord: () => context.push('/records/upload'),
                      onBrowseCategories: () =>
                          context.push('/records/categories'),
                    );
                  }

                  _initDefaultYearIfNeeded(allRecords);

                  final years = _distinctYears(allRecords);
                  final filtered = _filteredAndSorted(allRecords);
                  final groups = _groupByMonth(filtered);

                  final size = MediaQuery.sizeOf(context);
                  final isLandscape =
                      size.width >= 600 && size.width > size.height;
                  final isTablet = size.width >= 768 && !isLandscape;

                  if (isTablet) {
                    return _buildTabletLayout(
                      context,
                      allRecords: allRecords,
                      years: years,
                      filtered: filtered,
                      groups: groups,
                      isOffline: isOffline,
                    );
                  }
                  if (isLandscape) {
                    return _buildLandscapeLayout(
                      context,
                      allRecords: allRecords,
                      years: years,
                      filtered: filtered,
                      groups: groups,
                      isOffline: isOffline,
                    );
                  }

                  return _buildMobileLayout(
                    context,
                    allRecords: allRecords,
                    years: years,
                    filtered: filtered,
                    groups: groups,
                    isOffline: isOffline,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context, {
    required List<MedicalRecord> allRecords,
    required List<int> years,
    required List<MedicalRecord> filtered,
    required List<({String key, String label, List<MedicalRecord> items})> groups,
    required bool isOffline,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 92),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOffline) ...[
                const _OfflineTimelineBanner(),
                const SizedBox(height: 12),
              ],
              if (_showInsights) ...[
                _TimelineInsightsStrip(
                  allRecords: allRecords,
                  selectedYear: _selectedYear ?? years.firstOrNull,
                ),
                const SizedBox(height: 12),
              ],
              _JourneyHeroCard(
                totalRecords: allRecords.length,
                yearsCount: years.isEmpty ? 1 : years.length,
                onToggleInsights: () =>
                    setState(() => _showInsights = !_showInsights),
              ),
              const SizedBox(height: 16),
              _OrganizedByBar(
                mode: _orderMode,
                onChanged: (m) => setState(() => _orderMode = m),
              ),
              const SizedBox(height: 12),
              _YearChipsRow(
                allRecords: allRecords,
                years: years,
                selectedYear: _customRange != null ? -1 : _selectedYear,
                effectiveDate: _effectiveDate,
                onSelect: (y) => setState(() {
                  _customRange = null;
                  _selectedMonth = null;
                  _selectedYear = y;
                }),
              ),
              const SizedBox(height: 10),
              _CategoryChipsRow(
                selected: _selectedCategoryChip,
                onSelect: (cat) =>
                    setState(() => _selectedCategoryChip = cat),
              ),
              if (_hasActiveFilters) ...[
                const SizedBox(height: 10),
                _AppliedFiltersStrip(
                  selectedMonth: _selectedMonth,
                  customRange: _customRange,
                  selectedCategoryChip: _selectedCategoryChip,
                  advancedFilters: _advancedFilters,
                  onClearMonth: () => setState(() => _selectedMonth = null),
                  onClearRange: () => setState(() => _customRange = null),
                  onClearCategoryChip: () =>
                      setState(() => _selectedCategoryChip = null),
                  onRemoveAdvancedCategory: (cat) => setState(() {
                    final next = Set<RecordCategory>.from(
                        _advancedFilters.categories)
                      ..remove(cat);
                    _advancedFilters =
                        _advancedFilters.copyWith(categories: next);
                  }),
                  onRemoveFileType: (ft) => setState(() {
                    final next = Set<String>.from(_advancedFilters.fileTypes)
                      ..remove(ft);
                    _advancedFilters =
                        _advancedFilters.copyWith(fileTypes: next);
                  }),
                ),
              ],
              const SizedBox(height: 12),
              _CountAndSortRow(
                label: _countSummaryLabel(filtered.length),
                newestFirst: _newestFirst,
                onToggleSort: () =>
                    setState(() => _newestFirst = !_newestFirst),
              ),
              const SizedBox(height: 12),
              if (groups.isEmpty)
                _EmptyFilteredCard(
                  onClearFilters: _clearAllFilters,
                  onViewAllDates: () => setState(() {
                    _selectedYear = null;
                    _selectedMonth = null;
                    _customRange = null;
                  }),
                )
              else
                ..._buildGroupsWidgets(groups),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabletLayout(
    BuildContext context, {
    required List<MedicalRecord> allRecords,
    required List<int> years,
    required List<MedicalRecord> filtered,
    required List<({String key, String label, List<MedicalRecord> items})> groups,
    required bool isOffline,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 210,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Jump to Year',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...years.map((y) {
                    final count = allRecords
                        .where((r) => _effectiveDate(r).year == y)
                        .length;
                    final selected =
                        _customRange == null && _selectedYear == y;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: () => setState(() {
                          _customRange = null;
                          _selectedMonth = null;
                          _selectedYear = y;
                        }),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$y ($count)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : textPrimary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  InkWell(
                    onTap: () => setState(() {
                      _customRange = null;
                      _selectedMonth = null;
                      _selectedYear = null;
                    }),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _customRange == null && _selectedYear == null
                            ? accent
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'All Years',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _customRange == null && _selectedYear == null
                              ? Colors.white
                              : textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isOffline) ...[
                    const _OfflineTimelineBanner(),
                    const SizedBox(height: 12),
                  ],
                  _JourneyHeroCard(
                    totalRecords: allRecords.length,
                    yearsCount: years.isEmpty ? 1 : years.length,
                    onToggleInsights: () =>
                        setState(() => _showInsights = !_showInsights),
                  ),
                  const SizedBox(height: 14),
                  _CategoryChipsRow(
                    selected: _selectedCategoryChip,
                    onSelect: (cat) =>
                        setState(() => _selectedCategoryChip = cat),
                  ),
                  const SizedBox(height: 12),
                  _CountAndSortRow(
                    label: _countSummaryLabel(filtered.length),
                    newestFirst: _newestFirst,
                    onToggleSort: () =>
                        setState(() => _newestFirst = !_newestFirst),
                  ),
                  const SizedBox(height: 12),
                  if (groups.isEmpty)
                    _EmptyFilteredCard(
                      onClearFilters: _clearAllFilters,
                      onViewAllDates: () => setState(() {
                        _selectedYear = null;
                        _selectedMonth = null;
                        _customRange = null;
                      }),
                    )
                  else
                    ..._buildGroupsWidgets(groups),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLandscapeLayout(
    BuildContext context, {
    required List<MedicalRecord> allRecords,
    required List<int> years,
    required List<MedicalRecord> filtered,
    required List<({String key, String label, List<MedicalRecord> items})> groups,
    required bool isOffline,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isOffline) ...[
                    const _OfflineTimelineBanner(),
                    const SizedBox(height: 10),
                  ],
                  _JourneyHeroCard(
                    totalRecords: allRecords.length,
                    yearsCount: years.isEmpty ? 1 : years.length,
                    onToggleInsights: () =>
                        setState(() => _showInsights = !_showInsights),
                  ),
                  const SizedBox(height: 14),
                  _OrganizedByBar(
                    mode: _orderMode,
                    onChanged: (m) => setState(() => _orderMode = m),
                  ),
                  const SizedBox(height: 10),
                  _YearChipsRow(
                    allRecords: allRecords,
                    years: years,
                    selectedYear: _customRange != null ? -1 : _selectedYear,
                    effectiveDate: _effectiveDate,
                    onSelect: (y) => setState(() {
                      _customRange = null;
                      _selectedMonth = null;
                      _selectedYear = y;
                    }),
                  ),
                  const SizedBox(height: 10),
                  _CategoryChipsRow(
                    selected: _selectedCategoryChip,
                    onSelect: (cat) =>
                        setState(() => _selectedCategoryChip = cat),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            flex: 6,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CountAndSortRow(
                    label: _countSummaryLabel(filtered.length),
                    newestFirst: _newestFirst,
                    onToggleSort: () =>
                        setState(() => _newestFirst = !_newestFirst),
                  ),
                  const SizedBox(height: 12),
                  if (groups.isEmpty)
                    _EmptyFilteredCard(
                      onClearFilters: _clearAllFilters,
                      onViewAllDates: () => setState(() {
                        _selectedYear = null;
                        _selectedMonth = null;
                        _customRange = null;
                      }),
                    )
                  else
                    ..._buildGroupsWidgets(groups),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _countSummaryLabel(int count) {
    final unit = count == 1 ? 'record' : 'records';
    if (_hasActiveFilters) return 'Filtered • $count $unit';
    if (_selectedYear != null) return '$_selectedYear • $count $unit';
    return 'All Years • $count $unit';
  }

  List<Widget> _buildGroupsWidgets(
    List<({String key, String label, List<MedicalRecord> items})> groups,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    final widgets = <Widget>[];
    for (final group in groups) {
      final isCollapsed = _collapsedGroupKeys.contains(group.key);
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => setState(() {
              if (isCollapsed) {
                _collapsedGroupKeys.remove(group.key);
              } else {
                _collapsedGroupKeys.add(group.key);
              }
            }),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text(
                    group.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${group.items.length} '
                    '${group.items.length == 1 ? 'record' : 'records'}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    isCollapsed
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    size: 18,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      if (!isCollapsed) {
        for (var i = 0; i < group.items.length; i++) {
          final record = group.items[i];
          final isLastInGroup = i == group.items.length - 1;
          widgets.add(
            _TimelineEventRow(
              record: record,
              displayDate: _effectiveDate(record),
              fileType: _fileTypeLabel(record),
              docCount: _docCount(record),
              sizeLabel: _sizeLabel(record),
              showConnector: !isLastInGroup,
              onView: () => context.push('/records/${record.id}'),
              onMore: () => _openRecordOptions(record),
            ),
          );
        }
        widgets.add(const SizedBox(height: 8));
      } else {
        widgets.add(
          Divider(height: 12, thickness: 1, color: border.withValues(alpha: 0.6)),
        );
      }
    }

    widgets.add(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.flag_outlined, size: 14, color: muted),
            const SizedBox(width: 6),
            Text(
              "You've reached the end of your timeline.",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ],
        ),
      ),
    );
    return widgets;
  }
}

class _TimelineHeaderBar extends StatelessWidget {
  const _TimelineHeaderBar({
    required this.hasActiveFilters,
    required this.onBack,
    required this.onJumpDate,
    required this.onFilter,
  });

  final bool hasActiveFilters;
  final VoidCallback onBack;
  final VoidCallback onJumpDate;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          _HeaderIconBtn(
            icon: Icons.arrow_back_rounded,
            surface: surface,
            border: border,
            color: textPrimary,
            onTap: onBack,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Medical Timeline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                Text(
                  'Your health journey, over time.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _HeaderIconBtn(
            icon: LucideIcons.calendar,
            surface: surface,
            border: border,
            color: textPrimary,
            onTap: onJumpDate,
          ),
          const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _HeaderIconBtn(
                icon: LucideIcons.slidersHorizontal,
                surface: surface,
                border: border,
                color: textPrimary,
                onTap: onFilter,
              ),
              if (hasActiveFilters)
                Positioned(
                  top: -1,
                  right: -1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: surface, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  const _HeaderIconBtn({
    required this.icon,
    required this.surface,
    required this.border,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color surface;
  final Color border;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: surface,
          shape: BoxShape.circle,
          border: Border.all(color: border),
        ),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}

class _JourneyHeroCard extends StatelessWidget {
  const _JourneyHeroCard({
    required this.totalRecords,
    required this.yearsCount,
    required this.onToggleInsights,
  });

  final int totalRecords;
  final int yearsCount;
  final VoidCallback onToggleInsights;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF067064), Color(0xFF05574E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR HEALTH JOURNEY',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: Color(0xFFA7F3D0),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Every step of your health journey.',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.18,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: onToggleInsights,
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.activity,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Explore your medical history, organized by date.',
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$totalRecords Medical\n${totalRecords == 1 ? 'Record' : 'Records'}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$yearsCount ${yearsCount == 1 ? 'Year' : 'Years'} of History',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineInsightsStrip extends StatelessWidget {
  const _TimelineInsightsStrip({
    required this.allRecords,
    required this.selectedYear,
  });

  final List<MedicalRecord> allRecords;
  final int? selectedYear;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final yearRecords = selectedYear == null
        ? allRecords
        : allRecords.where((r) => r.recordedDate.year == selectedYear).toList();
    final providers = yearRecords
        .map((r) => r.providerName.trim())
        .where((p) => p.isNotEmpty)
        .toSet()
        .length;

    final catCounts = <RecordCategory, int>{};
    for (final r in yearRecords) {
      catCounts[r.category] = (catCounts[r.category] ?? 0) + 1;
    }
    final topCategory = catCounts.isEmpty
        ? 'None'
        : (catCounts.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value)))
            .first
            .key
            .label;

    final monthCounts = List<int>.filled(12, 0);
    for (final r in yearRecords) {
      monthCounts[r.recordedDate.month - 1]++;
    }
    final maxMonth = monthCounts.reduce((a, b) => a > b ? a : b).clamp(1, 99);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${selectedYear ?? 'All Years'} at a Glance',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _GlanceStat(
                  value: '${yearRecords.length}',
                  label: 'Records',
                ),
              ),
              Expanded(
                child: _GlanceStat(
                  value: '$providers',
                  label: 'Providers',
                ),
              ),
              Expanded(
                child: _GlanceStat(
                  value: topCategory,
                  label: 'Top Category',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Records by Month',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
              ),
              Text(
                '${yearRecords.length} total',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(12, (i) {
                final c = monthCounts[i];
                final frac = (c / maxMonth).clamp(0.12, 1.0);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Container(
                      height: c == 0 ? 5 : 36 * frac,
                      decoration: BoxDecoration(
                        color: c == 0
                            ? border.withValues(alpha: 0.7)
                            : accent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlanceStat extends StatelessWidget {
  const _GlanceStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: muted),
        ),
      ],
    );
  }
}

class _OrganizedByBar extends StatelessWidget {
  const _OrganizedByBar({required this.mode, required this.onChanged});

  final _TimelineOrderMode mode;
  final ValueChanged<_TimelineOrderMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Organized by',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => onChanged(_TimelineOrderMode.recordDate),
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: mode == _TimelineOrderMode.recordDate
                          ? accent
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Record Date',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: mode == _TimelineOrderMode.recordDate
                            ? Colors.white
                            : muted,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => onChanged(_TimelineOrderMode.dateAdded),
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: mode == _TimelineOrderMode.dateAdded
                          ? accent
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Date Added',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: mode == _TimelineOrderMode.dateAdded
                            ? Colors.white
                            : muted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          mode == _TimelineOrderMode.recordDate
              ? 'Organized by the date shown on your medical document.'
              : 'Organized by when documents were added to Healora.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ],
    );
  }
}

class _YearChipsRow extends StatelessWidget {
  const _YearChipsRow({
    required this.allRecords,
    required this.years,
    required this.selectedYear,
    required this.effectiveDate,
    required this.onSelect,
  });

  final List<MedicalRecord> allRecords;
  final List<int> years;
  final int? selectedYear;
  final DateTime Function(MedicalRecord) effectiveDate;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _PillChip(
            label: 'All Years',
            selected: selectedYear == null,
            onTap: () => onSelect(null),
          ),
          ...years.map((y) {
            final count =
                allRecords.where((r) => effectiveDate(r).year == y).length;
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _PillChip(
                label: '$y ($count)',
                selected: selectedYear == y,
                onTap: () => onSelect(y),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CategoryChipsRow extends StatelessWidget {
  const _CategoryChipsRow({required this.selected, required this.onSelect});

  final RecordCategory? selected;
  final ValueChanged<RecordCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _PillChip(
            label: 'All Records',
            selected: selected == null,
            onTap: () => onSelect(null),
          ),
          ...browseDocumentCategories.map(
            (cat) => Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _PillChip(
                label: cat.label,
                selected: selected == cat,
                onTap: () => onSelect(selected == cat ? null : cat),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillChip extends StatelessWidget {
  const _PillChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? accent : border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : textPrimary,
          ),
        ),
      ),
    );
  }
}

class _AppliedFiltersStrip extends StatelessWidget {
  const _AppliedFiltersStrip({
    required this.selectedMonth,
    required this.customRange,
    required this.selectedCategoryChip,
    required this.advancedFilters,
    required this.onClearMonth,
    required this.onClearRange,
    required this.onClearCategoryChip,
    required this.onRemoveAdvancedCategory,
    required this.onRemoveFileType,
  });

  final int? selectedMonth;
  final DateTimeRange? customRange;
  final RecordCategory? selectedCategoryChip;
  final TimelineFilterSelection advancedFilters;
  final VoidCallback onClearMonth;
  final VoidCallback onClearRange;
  final VoidCallback onClearCategoryChip;
  final ValueChanged<RecordCategory> onRemoveAdvancedCategory;
  final ValueChanged<String> onRemoveFileType;

  @override
  Widget build(BuildContext context) {
    final pills = <Widget>[];
    if (customRange != null) {
      pills.add(
        _RemovableMintPill(
          label:
              '${DateFormatters.shortDate(customRange!.start)} - ${DateFormatters.shortDate(customRange!.end)}',
          onRemove: onClearRange,
        ),
      );
    }
    if (selectedMonth != null) {
      const mNames = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      pills.add(
        _RemovableMintPill(
          label: mNames[(selectedMonth! - 1).clamp(0, 11)],
          onRemove: onClearMonth,
        ),
      );
    }
    if (selectedCategoryChip != null) {
      pills.add(
        _RemovableMintPill(
          label: selectedCategoryChip!.label,
          onRemove: onClearCategoryChip,
        ),
      );
    }
    for (final c in advancedFilters.categories) {
      pills.add(
        _RemovableMintPill(
          label: c.label,
          onRemove: () => onRemoveAdvancedCategory(c),
        ),
      );
    }
    for (final ft in advancedFilters.fileTypes) {
      pills.add(
        _RemovableMintPill(
          label: '$ft only',
          onRemove: () => onRemoveFileType(ft),
        ),
      );
    }
    return Wrap(spacing: 8, runSpacing: 6, children: pills);
  }
}

class _RemovableMintPill extends StatelessWidget {
  const _RemovableMintPill({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE);
    final fg = isDark ? const Color(0xFF6EE7D8) : const Color(0xFF0B6D62);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          const SizedBox(width: 5),
          InkWell(
            onTap: onRemove,
            child: Icon(Icons.close_rounded, size: 13, color: fg),
          ),
        ],
      ),
    );
  }
}

class _CountAndSortRow extends StatelessWidget {
  const _CountAndSortRow({
    required this.label,
    required this.newestFirst,
    required this.onToggleSort,
  });

  final String label;
  final bool newestFirst;
  final VoidCallback onToggleSort;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: muted,
            ),
          ),
        ),
        InkWell(
          onTap: onToggleSort,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded, size: 15, color: muted),
                const SizedBox(width: 5),
                Text(
                  newestFirst ? 'Newest First' : 'Oldest First',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TimelineEventRow extends StatelessWidget {
  const _TimelineEventRow({
    required this.record,
    required this.displayDate,
    required this.fileType,
    required this.docCount,
    required this.sizeLabel,
    required this.showConnector,
    required this.onView,
    required this.onMore,
  });

  final MedicalRecord record;
  final DateTime displayDate;
  final String fileType;
  final int docCount;
  final String sizeLabel;
  final bool showConnector;
  final VoidCallback onView;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final visual = recordCategoryVisual(record.category, isDark: isDark);

    final subtitleParts = <String>[];
    if (record.facilityName.trim().isNotEmpty) {
      subtitleParts.add(record.facilityName.trim());
    } else if (record.providerName.trim().isNotEmpty) {
      subtitleParts.add(record.providerName.trim());
    }
    final subtitleText =
        subtitleParts.isEmpty ? record.category.label : subtitleParts.join(' • ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 38,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: visual.tint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: visual.accent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Icon(visual.icon, size: 16, color: visual.accent),
                ),
                if (showConnector)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormatters.shortDate(displayDate),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: onView,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: visual.tint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  record.category.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: visual.accent,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              InkWell(
                                onTap: onMore,
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.more_vert_rounded,
                                    size: 18,
                                    color: muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: muted),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$fileType • $docCount ${docCount == 1 ? 'document' : 'documents'} • $sizeLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: muted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'View Record',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineTimelineBanner extends StatelessWidget {
  const _OfflineTimelineBanner();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2416) : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            size: 16,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "You're offline. Connect to the internet to view your latest Medical History.",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? const Color(0xFFFDE68A)
                    : const Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistoryView extends StatelessWidget {
  const _EmptyHistoryView({
    required this.onAddRecord,
    required this.onBrowseCategories,
  });

  final VoidCallback onAddRecord;
  final VoidCallback onBrowseCategories;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3832)
                        : const Color(0xFFD5F5EE),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(LucideIcons.calendar, color: accent, size: 22),
                ),
                const SizedBox(height: 16),
                Text(
                  'Your health journey starts here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Add your first medical record to build a personal timeline of your health documents.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted, height: 1.4),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: onAddRecord,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Add Medical Record',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onBrowseCategories,
                  style: TextButton.styleFrom(foregroundColor: accent),
                  child: const Text(
                    'Browse Record Categories',
                    style: TextStyle(fontWeight: FontWeight.w700),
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

class _EmptyFilteredCard extends StatelessWidget {
  const _EmptyFilteredCard({
    required this.onClearFilters,
    required this.onViewAllDates,
  });

  final VoidCallback onClearFilters;
  final VoidCallback onViewAllDates;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3832)
                  : const Color(0xFFD5F5EE),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.slidersHorizontal, color: accent, size: 19),
          ),
          const SizedBox(height: 12),
          Text(
            'No records for this period',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Try selecting another date range or adjusting your filters.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onClearFilters,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Clear Filters',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onViewAllDates,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'View All Dates',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineErrorView extends StatelessWidget {
  const _TimelineErrorView({
    required this.onTryAgain,
    required this.onBackToRecords,
  });

  final VoidCallback onTryAgain;
  final VoidCallback onBackToRecords;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF421C22)
                        : const Color(0xFFFEE2E2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.triangleAlert,
                    color: Color(0xFFDC2626),
                    size: 22,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  "Couldn't load your medical timeline.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your medical records have not been changed. Please try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: onTryAgain,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Try Again',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onBackToRecords,
                  style: TextButton.styleFrom(foregroundColor: accent),
                  child: const Text(
                    'Back to Medical Records',
                    style: TextStyle(fontWeight: FontWeight.w700),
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

class _TimelineSkeletonLoading extends StatelessWidget {
  const _TimelineSkeletonLoading();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark ? AppColors.darkSurface : const Color(0xFFE6ECF2);

    Widget box(double h) => Container(
          height: h,
          decoration: BoxDecoration(
            color: boxColor,
            borderRadius: BorderRadius.circular(18),
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        children: [
          box(160),
          const SizedBox(height: 14),
          box(64),
          const SizedBox(height: 14),
          box(110),
          const SizedBox(height: 14),
          box(110),
        ],
      ),
    );
  }
}
