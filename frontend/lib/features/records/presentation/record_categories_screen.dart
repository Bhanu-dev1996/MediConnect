import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

class RecordCategoriesScreen extends ConsumerStatefulWidget {
  const RecordCategoriesScreen({super.key});

  @override
  ConsumerState<RecordCategoriesScreen> createState() =>
      _RecordCategoriesScreenState();
}

class _RecordCategoriesScreenState
    extends ConsumerState<RecordCategoriesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _query = '';
  bool _isListView = false;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openAddForCategory(
    RecordCategory? category, {
    required bool isOffline,
  }) {
    if (isOffline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reconnect to the internet to add a medical record.'),
        ),
      );
      return;
    }
    if (category == null) {
      context.push('/records/upload');
    } else {
      context.push('/records/upload?category=${recordCategoryToApi(category)}');
    }
  }

  void _showOrganizationTipsSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keeping Your Records Organized',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 12),
                for (final tip in const [
                  'Pick the exact document type (Prescription, Lab Report, or Radiology) so specialists find context immediately.',
                  'Include the clinic or lab name and clear dates when scanning paper documents.',
                  'Use the + button directly on any category card to preselect it during upload.',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: primaryColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tip)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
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

    final q = _query.trim().toLowerCase();
    final filteredCategories = browseDocumentCategories.where((category) {
      if (q.isEmpty) return true;
      final desc = recordCategoryVisual(category, isDark: isDark).description;
      return category.label.toLowerCase().contains(q) ||
          desc.toLowerCase().contains(q);
    }).toList();

    final isLoadingInitial =
        allRecordsAsync.isLoading && !allRecordsAsync.hasValue;
    final hasCountError = allRecordsAsync.hasError && !allRecordsAsync.hasValue;
    final records = allRecordsAsync.value ?? const <MedicalRecord>[];
    final countsUnavailable = hasCountError || isOffline;

    int countForCategory(RecordCategory category) {
      if (category == RecordCategory.healthCheckup) {
        return records
            .where(
              (r) =>
                  r.category == RecordCategory.healthCheckup ||
                  r.category == RecordCategory.vitals,
            )
            .length;
      }
      return records.where((r) => r.category == category).length;
    }

    final usedCategoriesCount = countsUnavailable
        ? 0
        : browseDocumentCategories.where((c) => countForCategory(c) > 0).length;
    final emptyCategoriesCount = countsUnavailable
        ? 0
        : browseDocumentCategories.length - usedCategoriesCount;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('categoriesAddRecordFab'),
        backgroundColor: isOffline
            ? primaryColor.withValues(alpha: 0.55)
            : primaryColor,
        foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
        onPressed: () => _openAddForCategory(null, isOffline: isOffline),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Add Record'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 768;
            final hPadding = isTablet ? 28.0 : 20.0;
            final largeScale =
                MediaQuery.textScalerOf(context).scale(1.0) >= 1.25;
            final gridColumns = isTablet ? 3 : (largeScale ? 1 : 2);

            final heroCard = _LibraryHeroCard(
              totalLabel: allRecordsAsync.isLoading
                  ? '— Records'
                  : (countsUnavailable
                      ? '— Records'
                      : '${records.length} ${records.length == 1 ? 'Record' : 'Records'}'),
              usedLabel: allRecordsAsync.isLoading
                  ? '— of ${browseDocumentCategories.length} Categories Used'
                  : (countsUnavailable
                      ? '— of ${browseDocumentCategories.length} Categories Used'
                      : '$usedCategoriesCount of ${browseDocumentCategories.length} Categories Used'),
            );

            final searchBox = Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                key: const Key('categoriesSearchField'),
                controller: _searchController,
                focusNode: _searchFocusNode,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Find a category',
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
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            );

            final organizationCard = _DocumentOrganizationCard(
              usedCount: usedCategoriesCount,
              emptyCount: emptyCategoriesCount,
              totalCategories: browseDocumentCategories.length,
              totalRecords: records.length,
              countsUnavailable: countsUnavailable,
            );

            final keepOrganizedCard = _KeepOrganizedInfoCard(
              onLearnMoreTap: _showOrganizationTipsSheet,
            );

            final viewAllButton = OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: surfaceColor,
                side: BorderSide(color: borderColor),
                minimumSize: const Size(double.infinity, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => context.push('/records/all'),
              icon: Icon(LucideIcons.folderOpen, size: 18, color: primaryColor),
              label: const Text(
                'View All Medical Records',
                style: TextStyle(fontWeight: FontWeight.w700),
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
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 18),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Record Categories',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Organize your health documents.',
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
                        onTap: () => _searchFocusNode.requestFocus(),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(LucideIcons.search, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: isLoadingInitial
                      ? _CategoriesSkeletonView(hPadding: hPadding)
                      : RefreshIndicator(
                          onRefresh: () => ref
                              .read(allPatientRecordsProvider.notifier)
                              .refresh(),
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              hPadding,
                              4,
                              hPadding,
                              96,
                            ),
                            children: [
                              if (hasCountError) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF33181A)
                                        : AppColors.errorBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color:
                                          AppColors.error.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        color: AppColors.error,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          "Couldn't load your record counts.",
                                          style: textTheme.bodySmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? const Color(0xFFFCA5A5)
                                                : AppColors.errorText,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.error,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 32),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                        ),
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
                                const SizedBox(height: 12),
                              ] else if (isOffline) ...[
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
                                      color: AppColors.warning
                                          .withValues(alpha: 0.45),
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
                                          "You're offline. Record counts may be unavailable.",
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
                                const SizedBox(height: 12),
                              ],
                              if (isTablet && !hasCountError && !isOffline)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 11,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          heroCard,
                                          const SizedBox(height: 14),
                                          searchBox,
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 18),
                                    Expanded(
                                      flex: 9,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          organizationCard,
                                          const SizedBox(height: 12),
                                          keepOrganizedCard,
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                if (!hasCountError && !isOffline) ...[
                                  heroCard,
                                  const SizedBox(height: 14),
                                ],
                                if (records.isEmpty &&
                                    !hasCountError &&
                                    !isOffline) ...[
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: surfaceColor,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          'Start your health library.',
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Upload your first prescription, report or medical document.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: primaryColor,
                                            foregroundColor: isDark
                                                ? AppColors.darkBackground
                                                : Colors.white,
                                          ),
                                          onPressed: () => _openAddForCategory(
                                            null,
                                            isOffline: isOffline,
                                          ),
                                          icon: const Icon(
                                            Icons.add_rounded,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Add Medical Record',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                searchBox,
                              ],
                              const SizedBox(height: 18),
                              if (filteredCategories.isEmpty) ...[
                                const SizedBox(height: 36),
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
                                        child: Icon(
                                          LucideIcons.searchX,
                                          color: primaryColor,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        'No categories found.',
                                        style: textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Try another keyword or browse all categories.',
                                        textAlign: TextAlign.center,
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
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _query = '');
                                        },
                                        child: const Text('Clear Search'),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            q.isEmpty
                                                ? 'Browse Categories'
                                                : 'Matching Categories',
                                            style: textTheme.titleMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            q.isEmpty
                                                ? '${browseDocumentCategories.length} medical document categories'
                                                : '${filteredCategories.length} matching ${filteredCategories.length == 1 ? 'category' : 'categories'} for "${_query.trim()}"',
                                            style: textTheme.bodySmall?.copyWith(
                                              color: subtleText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Tooltip(
                                      message: _isListView
                                          ? 'Grid View'
                                          : 'List View',
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => _isListView = !_isListView,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: surfaceColor,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border:
                                                Border.all(color: borderColor),
                                          ),
                                          child: Icon(
                                            _isListView
                                                ? LucideIcons.layoutGrid
                                                : LucideIcons.list,
                                            size: 17,
                                            color: subtleText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (_isListView && !isTablet)
                                  for (int i = 0;
                                      i < filteredCategories.length;
                                      i++) ...[
                                    if (i > 0) const SizedBox(height: 10),
                                    _CategoryListCard(
                                      category: filteredCategories[i],
                                      count: countsUnavailable
                                          ? null
                                          : countForCategory(
                                              filteredCategories[i],
                                            ),
                                      onTap: () => context.push(
                                        '/records/all?category=${recordCategoryToApi(filteredCategories[i])}',
                                      ),
                                      onAddTap: () => _openAddForCategory(
                                        filteredCategories[i],
                                        isOffline: isOffline,
                                      ),
                                    ),
                                  ]
                                else
                                  for (int start = 0;
                                      start < filteredCategories.length;
                                      start += gridColumns) ...[
                                    if (start > 0) const SizedBox(height: 10),
                                    IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          for (int c = 0;
                                              c < gridColumns;
                                              c++) ...[
                                            if (c > 0)
                                              const SizedBox(width: 10),
                                            Expanded(
                                              child: start + c <
                                                      filteredCategories.length
                                                  ? _CategoryGridCard(
                                                      category:
                                                          filteredCategories[
                                                              start + c],
                                                      count: countsUnavailable
                                                          ? null
                                                          : countForCategory(
                                                              filteredCategories[
                                                                  start + c],
                                                            ),
                                                      onTap: () => context.push(
                                                        '/records/all?category=${recordCategoryToApi(filteredCategories[start + c])}',
                                                      ),
                                                      onAddTap: () =>
                                                          _openAddForCategory(
                                                        filteredCategories[
                                                            start + c],
                                                        isOffline: isOffline,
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
                              if (!isTablet &&
                                  !countsUnavailable &&
                                  records.isNotEmpty &&
                                  q.isEmpty) ...[
                                const SizedBox(height: 18),
                                organizationCard,
                                const SizedBox(height: 12),
                                keepOrganizedCard,
                              ],
                              if (records.isNotEmpty &&
                                  !countsUnavailable &&
                                  q.isEmpty) ...[
                                const SizedBox(height: 14),
                                viewAllButton,
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LibraryHeroCard extends StatelessWidget {
  const _LibraryHeroCard({
    required this.totalLabel,
    required this.usedLabel,
  });

  final String totalLabel;
  final String usedLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF076E64), Color(0xFF0A8578)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR HEALTH LIBRARY',
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Everything in its right place.',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.18,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Find your medical documents, organized by category.',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroMetricPill(text: totalLabel),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroMetricPill(text: usedLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetricPill extends StatelessWidget {
  const _HeroMetricPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _CategoryGridCard extends StatelessWidget {
  const _CategoryGridCard({
    required this.category,
    required this.count,
    required this.onTap,
    required this.onAddTap,
  });

  final RecordCategory category;
  final int? count;
  final VoidCallback onTap;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(category, isDark: isDark);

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
                  Tooltip(
                    message: 'Add to ${category.label}',
                    child: InkWell(
                      onTap: onAddTap,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceAlt
                              : const Color(0xFFF0FDFA),
                          shape: BoxShape.circle,
                          border: Border.all(color: borderColor),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                category.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  visual.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: borderColor),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    count == null
                        ? '—'
                        : '$count ${count == 1 ? 'record' : 'records'}',
                    style: textTheme.labelSmall?.copyWith(
                      color: subtleText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: subtleText,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryListCard extends StatelessWidget {
  const _CategoryListCard({
    required this.category,
    required this.count,
    required this.onTap,
    required this.onAddTap,
  });

  final RecordCategory category;
  final int? count;
  final VoidCallback onTap;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(category, isDark: isDark);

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
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: visual.tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(visual.icon, color: visual.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.label,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      visual.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      count == null
                          ? '—'
                          : '$count ${count == 1 ? 'record' : 'records'}',
                      style: textTheme.labelSmall?.copyWith(
                        color: primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onAddTap,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF0FDFA),
                    shape: BoxShape.circle,
                    border: Border.all(color: borderColor),
                  ),
                  child: Icon(Icons.add_rounded, size: 17, color: primaryColor),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentOrganizationCard extends StatelessWidget {
  const _DocumentOrganizationCard({
    required this.usedCount,
    required this.emptyCount,
    required this.totalCategories,
    required this.totalRecords,
    required this.countsUnavailable,
  });

  final int usedCount;
  final int emptyCount;
  final int totalCategories;
  final int totalRecords;
  final bool countsUnavailable;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final surfaceAlt =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final fraction = totalCategories == 0 || countsUnavailable
        ? 0.0
        : (usedCount / totalCategories).clamp(0.0, 1.0);

    Widget statChip(String val, String label) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Text(
              val,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: subtleText,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your document organization',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                countsUnavailable
                    ? '—'
                    : '$usedCount of $totalCategories categories used',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 7,
              backgroundColor:
                  isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: statChip(countsUnavailable ? '—' : '$usedCount', 'Used'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child:
                    statChip(countsUnavailable ? '—' : '$emptyCount', 'Empty'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: statChip(
                  countsUnavailable ? '—' : '$totalRecords',
                  'Total records',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KeepOrganizedInfoCard extends StatelessWidget {
  const _KeepOrganizedInfoCard({required this.onLearnMoreTap});

  final VoidCallback onLearnMoreTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.lightbulb,
              size: 19,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keep your records organized.',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose the most relevant category when uploading a document so you can find it easily later.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: onLearnMoreTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Learn More',
                        style: textTheme.labelMedium?.copyWith(
                          color: primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: primaryColor,
                      ),
                    ],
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

class _CategoriesSkeletonView extends StatelessWidget {
  const _CategoriesSkeletonView({required this.hPadding});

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
      padding: EdgeInsets.fromLTRB(hPadding, 6, hPadding, 32),
      children: [
        box(160, r: 20),
        const SizedBox(height: 14),
        box(46, r: 14),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: box(142, r: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(142, r: 16)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: box(142, r: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(142, r: 16)),
          ],
        ),
      ],
    );
  }
}
