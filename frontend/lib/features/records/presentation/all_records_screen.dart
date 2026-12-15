import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/file_save_helper.dart';
import 'package:mediconnect/features/records/presentation/record_filter_sort_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

class AllMedicalRecordsScreen extends ConsumerStatefulWidget {
  const AllMedicalRecordsScreen({
    super.key,
    this.initialCategory,
  });

  final RecordCategory? initialCategory;

  @override
  ConsumerState<AllMedicalRecordsScreen> createState() =>
      _AllMedicalRecordsScreenState();
}

class _AllMedicalRecordsScreenState
    extends ConsumerState<AllMedicalRecordsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedIds = {};

  String _query = '';
  RecordCollectionFilter _filter = const RecordCollectionFilter();
  RecordSortOption _sortOrder = RecordSortOption.newest;
  bool _isGridView = false;
  bool _isSelectionMode = false;
  bool _bulkBusy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null) {
      _filter = _filter.copyWith(categories: {widget.initialCategory!});
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _activeFilterCount => _filter.activeCount;
  Set<RecordCategory> get _selectedCategories => _filter.categories;

  void _clearAllFilters({bool clearQuery = true}) {
    setState(() {
      if (clearQuery) {
        _query = '';
        _searchController.clear();
      }
      _filter = const RecordCollectionFilter();
    });
  }

  void _toggleCategory(RecordCategory category) {
    final next = {..._filter.categories};
    if (!next.add(category)) next.remove(category);
    setState(() => _filter = _filter.copyWith(categories: next));
  }

  void _setSingleOrClearCategory(RecordCategory category) {
    setState(() {
      if (_filter.categories.length == 1 &&
          _filter.categories.contains(category)) {
        _filter = _filter.copyWith(categories: {});
      } else {
        _filter = _filter.copyWith(categories: {category});
      }
    });
  }

  void _enterSelectionWith(String id) {
    setState(() {
      _isSelectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelectedId(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  List<MedicalRecord> _applyFiltersAndSort(List<MedicalRecord> source) {
    return applyRecordFilterAndSort(
      source,
      filter: _filter,
      sortOrder: _sortOrder,
      query: _query,
    );
  }

  Future<void> _handleBulkDelete(List<MedicalRecord> currentList) async {
    final targets =
        currentList.where((r) => _selectedIds.contains(r.id)).toList();
    if (targets.isEmpty) return;

    final confirmed = await showBulkDeleteRecordsSheet(
      context,
      targets.length,
      records: targets,
    );
    if (!confirmed || !mounted) return;

    var deletedCount = 0;
    for (final rec in targets) {
      try {
        await ref.read(recordsControllerProvider.notifier).deleteRecord(rec.id);
        deletedCount += 1;
      } on AppException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
          );
        }
        break;
      }
    }
    if (mounted) {
      _exitSelectionMode();
      if (deletedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Deleted $deletedCount ${deletedCount == 1 ? 'record' : 'records'}.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _handleBulkDownload(List<MedicalRecord> currentList) async {
    if (_bulkBusy) return;
    final targets =
        currentList.where((r) => _selectedIds.contains(r.id)).toList();
    if (targets.isEmpty) return;

    if (targets.length == 1) {
      _exitSelectionMode();
      context.push('/records/${targets.first.id}/share?mode=download');
      return;
    }

    setState(() => _bulkBusy = true);
    var savedCount = 0;
    try {
      final ctrl = ref.read(recordsControllerProvider.notifier);
      final repo = ref.read(medicalRecordRepositoryProvider);
      for (final rec in targets) {
        final hydrated = rec.attachments.isNotEmpty
            ? rec
            : (await repo.getRecordById(rec.id)) ?? rec;
        final attIds = hydrated.attachments.map((e) => e.id).toList();
        if (attIds.isEmpty) continue;
        final cleanName = hydrated.title
            .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
            .replaceAll(RegExp(r'^_+|_+$'), '');
        final archiveName =
            cleanName.isEmpty ? 'record-${hydrated.id}' : cleanName;
        final zipBytes = await ctrl.exportRecordZip(
          recordId: hydrated.id,
          attachmentIds: attIds,
          includeSummary: true,
          includeProvider: true,
          includeNotes: true,
          includeTags: true,
          fileName: archiveName,
        );
        await saveBytesToDevice(
          bytes: zipBytes,
          fileName: '$archiveName.zip',
          mimeType: 'application/zip',
        );
        savedCount += 1;
      }
      if (!mounted) return;
      _exitSelectionMode();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedCount > 0
                ? 'Downloaded $savedCount ${savedCount == 1 ? 'record archive' : 'record archives'}.'
                : 'No downloadable attachments found in selected records.',
          ),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) {
        setState(() => _bulkBusy = false);
      }
    }
  }

  Future<void> _handleBulkShare(List<MedicalRecord> currentList) async {
    if (_bulkBusy) return;
    final targets =
        currentList.where((r) => _selectedIds.contains(r.id)).toList();
    if (targets.isEmpty) return;

    if (targets.length == 1) {
      _exitSelectionMode();
      context.push('/records/${targets.first.id}/share?mode=share');
      return;
    }

    setState(() => _bulkBusy = true);
    try {
      final repo = ref.read(medicalRecordRepositoryProvider);
      final apiUri = Uri.parse(ref.read(apiClientProvider).dio.options.baseUrl);
      final origin =
          '${apiUri.scheme}://${apiUri.host}${apiUri.hasPort ? ':${apiUri.port}' : ''}';
      final lines = <String>[];
      var linkCount = 0;

      for (final rec in targets) {
        final hydrated = rec.attachments.isNotEmpty
            ? rec
            : (await repo.getRecordById(rec.id)) ?? rec;
        for (final att in hydrated.attachments) {
          final access = await repo.requestAttachmentAccess(
            recordId: hydrated.id,
            attachmentId: att.id,
            purpose: 'share',
          );
          final fullUrl = access.accessUrl.startsWith('http')
              ? access.accessUrl
              : '$origin${access.accessUrl}';
          lines.add('${hydrated.title} (${att.originalFilename}): $fullUrl');
          linkCount += 1;
        }
      }

      if (lines.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: lines.join('\n')));
      }
      if (!mounted) return;
      _exitSelectionMode();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            linkCount > 0
                ? 'Copied $linkCount secure share ${linkCount == 1 ? 'link' : 'links'} for ${targets.length} records to clipboard.'
                : 'No shareable attachments found in selected records.',
          ),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) {
        setState(() => _bulkBusy = false);
      }
    }
  }

  Future<void> _showFilterBottomSheet(List<MedicalRecord> allRecords) async {
    final updated = await showRecordFiltersSheet(
      context,
      initialFilter: _filter,
      allRecords: allRecords,
      currentQuery: _query,
      isOffline: ref.read(dashboardOfflineProvider),
    );
    if (updated != null && mounted) {
      setState(() => _filter = updated);
    }
  }

  Future<void> _showSortBottomSheet() async {
    final updated = await showRecordSortSheet(
      context,
      currentSort: _sortOrder,
    );
    if (updated != null && mounted) {
      setState(() => _sortOrder = updated);
    }
  }

  void _openAddRecord(RecordStorageSummary storage) {
    final isOffline = ref.read(dashboardOfflineProvider);
    if (isOffline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reconnect to upload medical records.'),
        ),
      );
      return;
    }
    if (storage.isLimitReached) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Storage limit reached. Free up space before adding new records.',
          ),
        ),
      );
      return;
    }
    if (_selectedCategories.length == 1) {
      context.push(
        '/records/upload?category=${recordCategoryToApi(_selectedCategories.first)}',
      );
    } else {
      context.push('/records/upload');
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
    final patient = ref.watch(authControllerProvider).value;

    final currentList = allRecordsAsync.value ?? const <MedicalRecord>[];
    final filteredRecords = _applyFiltersAndSort(currentList);
    final storage = computeRecordStorage(currentList);

    return Scaffold(
      floatingActionButton: _isSelectionMode ||
              isOffline ||
              allRecordsAsync.isLoading ||
              allRecordsAsync.hasError ||
              currentList.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('allRecordsAddFab'),
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
              onPressed: () => _openAddRecord(storage),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Record'),
            ),
      bottomNavigationBar: _isSelectionMode
          ? _BulkActionsBottomBar(
              selectedCount: _selectedIds.length,
              onDownload: () => _handleBulkDownload(filteredRecords),
              onShare: () => _handleBulkShare(filteredRecords),
              onDelete: () => _handleBulkDelete(filteredRecords),
            )
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 768;
            final hPadding = isTablet ? 28.0 : 20.0;
            final largeScale =
                MediaQuery.textScalerOf(context).scale(1.0) >= 1.2;

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(hPadding, 12, hPadding, 8),
                  child: _isSelectionMode
                      ? Row(
                          children: [
                            IconButton(
                              onPressed: _exitSelectionMode,
                              icon: const Icon(Icons.close_rounded),
                            ),
                            Expanded(
                              child: Text(
                                '${_selectedIds.length} selected',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  if (_selectedIds.length ==
                                      filteredRecords.length) {
                                    _selectedIds.clear();
                                  } else {
                                    _selectedIds.addAll(
                                      filteredRecords.map((e) => e.id),
                                    );
                                  }
                                });
                              },
                              child: const Text('Select All Loaded'),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            InkWell(
                              onTap: () {
                                if (Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop();
                                } else {
                                  context.go('/records');
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: surfaceColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 18,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.initialCategory != null &&
                                            _selectedCategories.length == 1
                                        ? _selectedCategories.first.label
                                        : 'All Medical Records',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    widget.initialCategory != null &&
                                            _selectedCategories.length == 1
                                        ? '${filteredRecords.length} medical ${filteredRecords.length == 1 ? 'record' : 'records'}'
                                        : 'Manage your health documents.',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _openAddRecord(storage),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF103132)
                                      : const Color(0xFFD1FAE5),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  color: primaryColor,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                Expanded(
                  child: allRecordsAsync.when(
                    loading: () => _AllRecordsSkeletonView(hPadding: hPadding),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF33181A)
                                    : AppColors.errorBg,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.cloud_off_rounded,
                                color: AppColors.error,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              "Couldn't load your medical records.",
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Check your connection and try again.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: isDark
                                    ? AppColors.darkBackground
                                    : Colors.white,
                              ),
                              onPressed: () => ref
                                  .read(allPatientRecordsProvider.notifier)
                                  .refresh(),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (allRecords) {
                      if (isOffline) {
                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            8,
                            hPadding,
                            32,
                          ),
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF31240C)
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.warning.withValues(alpha: 0.5),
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
                                      "You're offline. Connect to access your medical records.",
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? const Color(0xFFFDE68A)
                                            : AppColors.warningText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 64),
                            Center(
                              child: Column(
                                children: [
                                  Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.darkSurface
                                          : const Color(0xFFF1F5F9),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      LucideIcons.lock,
                                      size: 24,
                                      color: subtleText,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Records unavailable offline',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Connect to the internet to view, upload, or manage your medical documents.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }

                      if (allRecords.isEmpty) {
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
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    LucideIcons.folderPlus,
                                    color: primaryColor,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No medical records yet.',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Upload your prescriptions, reports and medical documents to build your personal health library.',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                    minimumSize: const Size(220, 44),
                                  ),
                                  onPressed: () => _openAddRecord(storage),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add Medical Record'),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: () => showAllCategoriesSheet(
                                    context,
                                    ref,
                                    allRecords,
                                  ),
                                  child: const Text('Browse Categories'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final documentCount = allRecords
                          .where(
                            (r) =>
                                r.attachmentLabel != null &&
                                r.attachmentLabel!.trim().isNotEmpty,
                          )
                          .length;
                      final hasDemoData =
                          (patient?.email.contains('mediconnect.demo') ??
                                  false) ||
                              allRecords.any((r) => r.id.startsWith('rec-0'));

                      final searchBox = Container(
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: TextField(
                          key: const Key('allRecordsSearchField'),
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: 'Search medical records',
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
                                      setState(() => _query = '');
                                    },
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      );

                      final toolbar = Row(
                        children: [
                          Text(
                            '${filteredRecords.length} ${filteredRecords.length == 1 ? 'record' : 'records'}',
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: subtleText,
                            ),
                          ),
                          if (hasDemoData) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF103132)
                                    : const Color(0xFFCCFBF1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Demo Data',
                                style: textTheme.labelSmall?.copyWith(
                                  color: primaryColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          _ToolbarActionButton(
                            icon: LucideIcons.slidersHorizontal,
                            label: _activeFilterCount > 0
                                ? 'Filters • $_activeFilterCount'
                                : 'Filters',
                            badgeCount: 0,
                            isHighlighted: _activeFilterCount > 0,
                            onTap: () => _showFilterBottomSheet(allRecords),
                          ),
                          const SizedBox(width: 6),
                          _ToolbarActionButton(
                            icon: LucideIcons.arrowUpDown,
                            label: _sortOrder.label == 'Newest Record Date'
                                ? 'Newest First'
                                : _sortOrder.label,
                            onTap: _showSortBottomSheet,
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: _isGridView ? 'List View' : 'Grid View',
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _isGridView = !_isGridView),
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
                                  _isGridView
                                      ? LucideIcons.list
                                      : LucideIcons.layoutGrid,
                                  size: 16,
                                  color: subtleText,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );

                      return RefreshIndicator(
                        onRefresh: () => ref
                            .read(allPatientRecordsProvider.notifier)
                            .refresh(),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            6,
                            hPadding,
                            96,
                          ),
                          children: [
                            // Collection Overview Hero Card
                            _CollectionOverviewBanner(
                              totalRecords: allRecords.length,
                              documentCount: documentCount,
                              storageLabel: storage.usedLabel,
                            ),
                            const SizedBox(height: 14),
                            if (isTablet)
                              Row(
                                children: [
                                  Expanded(flex: 5, child: searchBox),
                                  const SizedBox(width: 14),
                                  Expanded(flex: 6, child: toolbar),
                                ],
                              )
                            else ...[
                              searchBox,
                              const SizedBox(height: 12),
                            ],
                            if (isTablet) const SizedBox(height: 12),
                            // Horizontal Category Filter Strip
                            SizedBox(
                              height: 38,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(
                                        _selectedCategories.length > 1
                                            ? 'Multiple Categories (${_selectedCategories.length})'
                                            : 'All Records',
                                      ),
                                      selected: _selectedCategories.isEmpty ||
                                          _selectedCategories.length > 1,
                                      onSelected: (_) => setState(
                                        () => _filter = _filter.copyWith(
                                          categories: {},
                                        ),
                                      ),
                                    ),
                                  ),
                                  for (final category in RecordCategory.values)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(category.label),
                                        selected: _selectedCategories.length ==
                                                1 &&
                                            _selectedCategories
                                                .contains(category),
                                        onSelected: (_) =>
                                            _setSingleOrClearCategory(category),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (!isTablet) ...[
                              const SizedBox(height: 12),
                              toolbar,
                            ],
                            // Active Filter Chips
                            if (_activeFilterCount > 0) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  for (final cat in _selectedCategories)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(cat.label),
                                      onDeleted: () => _toggleCategory(cat),
                                    ),
                                  if (_filter.datePreset !=
                                      RecordDatePreset.anyTime)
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
                                        () => _filter = _filter.copyWith(
                                          clearFileTypeGroup: true,
                                        ),
                                      ),
                                    ),
                                  if (_filter.doctor != null)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(_filter.doctor!),
                                      onDeleted: () => setState(
                                        () => _filter = _filter.copyWith(
                                          clearDoctor: true,
                                        ),
                                      ),
                                    ),
                                  if (_filter.facility != null)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(_filter.facility!),
                                      onDeleted: () => setState(
                                        () => _filter = _filter.copyWith(
                                          clearFacility: true,
                                        ),
                                      ),
                                    ),
                                  if (_filter.hasAttachmentOnly)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: const Text('With attachments'),
                                      onDeleted: () => setState(
                                        () => _filter = _filter.copyWith(
                                          hasAttachmentOnly: false,
                                        ),
                                      ),
                                    ),
                                  TextButton(
                                    onPressed: () =>
                                        _clearAllFilters(clearQuery: false),
                                    child: const Text('Clear All'),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            // Filtered Results or Empty Sub-States
                            if (filteredRecords.isEmpty) ...[
                              const SizedBox(height: 28),
                              if (_selectedCategories.length == 1 &&
                                  _query.trim().isEmpty &&
                                  _activeFilterCount == 1)
                                _EmptyCollectionBox(
                                  icon: LucideIcons.folderOpen,
                                  title: 'No records in this category.',
                                  subtitle:
                                      'Add a medical document to start organizing this category.',
                                  primaryLabel: '+ Add Record',
                                  onPrimary: () => _openAddRecord(storage),
                                )
                              else if (_activeFilterCount > 0 &&
                                  _query.trim().isEmpty)
                                _EmptyCollectionBox(
                                  icon: LucideIcons.filterX,
                                  title: 'No records match your filters.',
                                  subtitle:
                                      'Try adjusting or removing some filters to find your medical documents.',
                                  primaryLabel: 'Edit Filters',
                                  secondaryLabel: 'Clear Filters',
                                  onPrimary: () =>
                                      _showFilterBottomSheet(allRecords),
                                  onSecondary: () =>
                                      _clearAllFilters(clearQuery: false),
                                )
                              else
                                _EmptyCollectionBox(
                                  icon: LucideIcons.searchX,
                                  title: 'No matching records.',
                                  subtitle:
                                      'Try a different keyword or clear your filters.',
                                  primaryLabel: _query.isNotEmpty
                                      ? 'Clear Search'
                                      : 'Reset Filters',
                                  secondaryLabel: _query.isNotEmpty &&
                                          _activeFilterCount > 0
                                      ? 'Reset Filters'
                                      : null,
                                  onPrimary: () {
                                    if (_query.isNotEmpty) {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                    } else {
                                      _clearAllFilters();
                                    }
                                  },
                                  onSecondary: _clearAllFilters,
                                ),
                            ] else if (_isGridView || isTablet) ...[
                              _buildRecordsGrid(
                                filteredRecords,
                                columns: (largeScale && !isTablet) ? 1 : 2,
                              ),
                              const SizedBox(height: 20),
                              _EndOfCollectionFooter(subtleText: subtleText),
                            ] else ...[
                              for (int i = 0;
                                  i < filteredRecords.length;
                                  i++) ...[
                                if (i > 0) const SizedBox(height: 10),
                                _AllRecordListCard(
                                  record: filteredRecords[i],
                                  isSelectionMode: _isSelectionMode,
                                  isSelected: _selectedIds
                                      .contains(filteredRecords[i].id),
                                  onTap: () {
                                    final rec = filteredRecords[i];
                                    if (_isSelectionMode) {
                                      _toggleSelectedId(rec.id);
                                    } else {
                                      context.push('/records/${rec.id}');
                                    }
                                  },
                                  onLongPress: () =>
                                      _enterSelectionWith(filteredRecords[i].id),
                                  onMenuTap: () => showRecordQuickActionsSheet(
                                    context,
                                    ref,
                                    filteredRecords[i],
                                    onSelectRecord: () => _enterSelectionWith(
                                      filteredRecords[i].id,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              _EndOfCollectionFooter(subtleText: subtleText),
                            ],
                          ],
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

  Widget _buildRecordsGrid(
    List<MedicalRecord> records, {
    required int columns,
  }) {
    if (columns <= 1) {
      return Column(
        children: [
          for (int i = 0; i < records.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _AllRecordGridCard(
              record: records[i],
              isSelectionMode: _isSelectionMode,
              isSelected: _selectedIds.contains(records[i].id),
              onTap: () {
                final rec = records[i];
                if (_isSelectionMode) {
                  _toggleSelectedId(rec.id);
                } else {
                  context.push('/records/${rec.id}');
                }
              },
              onLongPress: () => _enterSelectionWith(records[i].id),
              onMenuTap: () => showRecordQuickActionsSheet(
                context,
                ref,
                records[i],
                onSelectRecord: () => _enterSelectionWith(records[i].id),
              ),
            ),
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
                        ? _AllRecordGridCard(
                            record: records[start + c],
                            isSelectionMode: _isSelectionMode,
                            isSelected:
                                _selectedIds.contains(records[start + c].id),
                            onTap: () {
                              final rec = records[start + c];
                              if (_isSelectionMode) {
                                _toggleSelectedId(rec.id);
                              } else {
                                context.push('/records/${rec.id}');
                              }
                            },
                            onLongPress: () =>
                                _enterSelectionWith(records[start + c].id),
                            onMenuTap: () => showRecordQuickActionsSheet(
                              context,
                              ref,
                              records[start + c],
                              onSelectRecord: () =>
                                  _enterSelectionWith(records[start + c].id),
                            ),
                          )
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

class _CollectionOverviewBanner extends StatelessWidget {
  const _CollectionOverviewBanner({
    required this.totalRecords,
    required this.documentCount,
    required this.storageLabel,
  });

  final int totalRecords;
  final int documentCount;
  final String storageLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final cardSurface = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = isDark ? AppColors.darkBorder : const Color(0xFFBDF2E9);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2B29) : const Color(0xFFE6F7F4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR HEALTH DOCUMENTS',
                      style: textTheme.labelSmall?.copyWith(
                        color: primaryColor,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your medical history, in one place.',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  LucideIcons.folderPlus,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _MiniSummaryChip(
                    surfaceColor: cardSurface,
                    text: '$totalRecords ${totalRecords == 1 ? 'Record' : 'Records'}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniSummaryChip(
                    surfaceColor: cardSurface,
                    text:
                        '$documentCount ${documentCount == 1 ? 'Document' : 'Documents'}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniSummaryChip(
                    surfaceColor: cardSurface,
                    text: '$storageLabel Storage',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniSummaryChip extends StatelessWidget {
  const _MiniSummaryChip({
    required this.surfaceColor,
    required this.text,
  });

  final Color surfaceColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _ToolbarActionButton extends StatelessWidget {
  const _ToolbarActionButton({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.isHighlighted = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int badgeCount;
  final bool isHighlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final active = isHighlighted || badgeCount > 0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active
              ? (isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1))
              : surfaceColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? primaryColor : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? primaryColor : null),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    color: active ? primaryColor : null,
                  ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.darkBackground : Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AllRecordListCard extends StatelessWidget {
  const _AllRecordListCard({
    required this.record,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.onMenuTap,
  });

  final MedicalRecord record;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(record.category, isDark: isDark);
    final mb = estimateRecordSizeMb(record).toStringAsFixed(1);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? primaryColor : borderColor,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          child: Row(
            children: [
              if (isSelectionMode) ...[
                Checkbox(
                  value: isSelected,
                  onChanged: (_) => onTap(),
                ),
                const SizedBox(width: 2),
              ],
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
                    Text(
                      record.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
                      record.facilityName.trim().isNotEmpty
                          ? record.facilityName
                          : record.providerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatRecordFileSummary(record)} • $mb MB',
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

class _AllRecordGridCard extends StatelessWidget {
  const _AllRecordGridCard({
    required this.record,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.onMenuTap,
  });

  final MedicalRecord record;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(record.category, isDark: isDark);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? primaryColor : borderColor,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      recordFileTypeLabel(record),
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  if (isSelectionMode)
                    Checkbox(
                      visualDensity: VisualDensity.compact,
                      value: isSelected,
                      onChanged: (_) => onTap(),
                    )
                  else
                    InkWell(
                      onTap: onMenuTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 18,
                          color: subtleText,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: visual.tint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(visual.icon, color: visual.accent, size: 22),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                record.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
              Text(
                '${DateFormatters.shortDate(record.recordedDate)} • 1 file',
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
      ),
    );
  }
}

class _BulkActionsBottomBar extends StatelessWidget {
  const _BulkActionsBottomBar({
    required this.selectedCount,
    required this.onDownload,
    required this.onShare,
    required this.onDelete,
  });

  final int selectedCount;
  final VoidCallback onDownload;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Text(
              '$selectedCount\nselected',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: onDownload,
              icon: const Icon(LucideIcons.download, size: 16),
              label: const Text('Download'),
            ),
            TextButton.icon(
              onPressed: onShare,
              icon: const Icon(LucideIcons.share2, size: 16),
              label: const Text('Share'),
            ),
            const SizedBox(width: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: onDelete,
              icon: const Icon(LucideIcons.trash2, size: 15),
              label: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCollectionBox extends StatelessWidget {
  const _EmptyCollectionBox({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    this.secondaryLabel,
    required this.onPrimary,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String primaryLabel;
  final String? secondaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: primaryColor, size: 24),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            minimumSize: const Size(180, 42),
          ),
          onPressed: onPrimary,
          child: Text(primaryLabel),
        ),
        if (secondaryLabel != null && onSecondary != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(180, 40)),
            onPressed: onSecondary,
            child: Text(secondaryLabel!),
          ),
        ],
      ],
    );
  }
}

class _EndOfCollectionFooter extends StatelessWidget {
  const _EndOfCollectionFooter({required this.subtleText});

  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.check_circle_outline_rounded, size: 15, color: subtleText),
        const SizedBox(width: 6),
        Text(
          "You're all caught up",
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: subtleText,
              ),
        ),
      ],
    );
  }
}

class _AllRecordsSkeletonView extends StatelessWidget {
  const _AllRecordsSkeletonView({required this.hPadding});

  final double hPadding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final blockColor =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    Widget box(double h, {double r = 14}) => Container(
          height: h,
          decoration: BoxDecoration(
            color: blockColor,
            borderRadius: BorderRadius.circular(r),
          ),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(hPadding, 8, hPadding, 32),
      children: [
        box(116, r: 18),
        const SizedBox(height: 14),
        box(46, r: 14),
        const SizedBox(height: 12),
        box(36, r: 18),
        const SizedBox(height: 14),
        box(88, r: 16),
        const SizedBox(height: 10),
        box(88, r: 16),
        const SizedBox(height: 10),
        box(88, r: 16),
      ],
    );
  }
}
