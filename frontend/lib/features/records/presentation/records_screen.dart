import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/notifications/controllers/notifications_controller.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_widgets.dart';

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();
  bool _showBrowseFilesCard = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(recordsFilterProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openAddFlow(BuildContext context, RecordStorageSummary storage) {
    final isOffline = ref.read(dashboardOfflineProvider);
    if (isOffline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reconnect to the internet to upload medical records.'),
        ),
      );
      return;
    }
    if (storage.isLimitReached) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Storage limit reached. Free up space in Manage Storage first.',
          ),
        ),
      );
      return;
    }
    context.push('/records/upload');
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(recordsFilterProvider);
    final allRecordsAsync = ref.watch(allPatientRecordsProvider);
    final filteredAsync = ref.watch(recordsControllerProvider);
    final uploadBanner = ref.watch(recordUploadBannerProvider);
    final partialError = ref.watch(recordsPartialRefreshErrorProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final patient = ref.watch(authControllerProvider).value;

    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 768;
            final hPadding = isTablet ? 28.0 : 20.0;

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(hPadding, 14, hPadding, 10),
                  child: RecordsHeader(
                    unreadCount: unreadCount,
                    onHistoryTap: () => showMedicalHistorySheet(context, ref),
                    onNotificationsTap: () => context.push('/notifications'),
                  ),
                ),
                Expanded(
                  child: allRecordsAsync.when(
                    loading: () => const RecordsSkeletonView(),
                    error: (_, _) => RecordsFullErrorView(
                      onRetry: () =>
                          ref.read(allPatientRecordsProvider.notifier).refresh(),
                    ),
                    data: (allRecords) {
                      final now = DateTime.now();
                      final thisMonthCount = allRecords
                          .where(
                            (r) =>
                                r.recordedDate.year == now.year &&
                                r.recordedDate.month == now.month,
                          )
                          .length;
                      final categoriesInUse =
                          allRecords.map((r) => r.category).toSet().length;
                      final storage = computeRecordStorage(allRecords);
                      final filteredRecords =
                          filteredAsync.value ?? allRecords;
                      final hasDemoData =
                          (patient?.email.contains('mediconnect.demo') ??
                                  false) ||
                              allRecords.any((r) => r.id.startsWith('rec-0'));
                      final isEmptyLocker =
                          allRecords.isEmpty && !filter.hasActiveFilters;

                      final searchBar = RecordsSearchBar(
                        controller: _searchController,
                        filter: filter,
                        onSearchTap: () => context.push('/records/search'),
                        onQueryChanged: (value) => ref
                            .read(recordsFilterProvider.notifier)
                            .setQuery(value),
                        onClearQuery: () {
                          _searchController.clear();
                          ref.read(recordsFilterProvider.notifier).setQuery('');
                        },
                        onFilterTap: () => showRecordFilterSheet(context, ref),
                        onResetFilters: () {
                          _searchController.clear();
                          ref.read(recordsFilterProvider.notifier).reset();
                        },
                      );

                      final heroWidget = isEmptyLocker && !isOffline
                          ? EmptyLockerCard(
                              onAddRecordTap: () =>
                                  _openAddFlow(context, storage),
                              onExploreCategoriesTap: () =>
                                  context.push('/records/categories'),
                            )
                          : DigitalHealthLockerHero(
                              isDisabled: isOffline || storage.isLimitReached,
                              onAddRecordTap: () =>
                                  _openAddFlow(context, storage),
                            );

                      final statsSection = RecordStatsSection(
                        totalCount: allRecords.length,
                        thisMonthCount: thisMonthCount,
                        categoriesCount: categoriesInUse,
                        forceVertical: isTablet,
                        activeTimeframe: filter.timeframe,
                        onTotalTap: () {
                          _searchController.clear();
                          ref.read(recordsFilterProvider.notifier).reset();
                        },
                        onThisMonthTap: () {
                          final next =
                              filter.timeframe == RecordsTimeframe.thisMonth
                                  ? RecordsTimeframe.all
                                  : RecordsTimeframe.thisMonth;
                          ref
                              .read(recordsFilterProvider.notifier)
                              .setTimeframe(next);
                        },
                        onCategoriesTap: () =>
                            context.push('/records/categories'),
                        onInfoTap: () => showStatSummaryDetailsSheet(context),
                      );

                      final quickActionsSection = QuickActionsSection(
                        isDisabled: isOffline,
                        showBrowseFilesCard: _showBrowseFilesCard,
                        onUploadTap: () => setState(
                          () => _showBrowseFilesCard = !_showBrowseFilesCard,
                        ),
                        onBrowseFilesTap: () => _openAddFlow(context, storage),
                        onScanTap: () {
                          if (storage.isLimitReached) {
                            _openAddFlow(context, storage);
                            return;
                          }
                          context.push('/records/upload?source=camera');
                        },
                        onTimelineTap: () =>
                            context.push('/records/timeline'),
                        onStorageTap: () => context.push('/records/storage'),
                      );

                      final categoriesSection = BrowseCategoriesSection(
                        allRecords: allRecords,
                        selectedCategory: filter.category,
                        onCategoryTap: (cat) => ref
                            .read(recordsFilterProvider.notifier)
                            .setCategory(cat),
                        onViewAllTap: () =>
                            context.push('/records/categories'),
                      );

                      final storageCard = DocumentStorageCard(
                        storage: storage,
                        onManageTap: () => context.push('/records/storage'),
                      );

                      final privacyOrOfflineCard = isOffline
                          ? const OfflinePrivateNoticeCard()
                          : PrivacySecurityCard(
                              onPrivacySettingsTap: () =>
                                  context.push('/profile/privacy-security'),
                            );

                      final recentRecordsSection = RecentRecordsSection(
                        records: filteredRecords,
                        hasDemoData: hasDemoData,
                        partialError: partialError,
                        hasActiveFilters: filter.hasActiveFilters,
                        onViewAllTap: () {
                          if (filter.hasActiveFilters) {
                            _searchController.clear();
                            ref.read(recordsFilterProvider.notifier).reset();
                          } else {
                            context.push('/records/all');
                          }
                        },
                        onRetryPartial: () => ref
                            .read(allPatientRecordsProvider.notifier)
                            .refresh(preserveOnError: true),
                        onRecordTap: (record) =>
                            context.push('/records/${record.id}'),
                        onRecordMenuTap: (record) =>
                            showRecordQuickActionsSheet(context, ref, record),
                      );

                      return RefreshIndicator(
                        onRefresh: () async {
                          await Future.wait([
                            ref
                                .read(allPatientRecordsProvider.notifier)
                                .refresh(preserveOnError: true),
                            ref
                                .read(notificationsControllerProvider.notifier)
                                .refresh(),
                          ]);
                        },
                        child: ListView(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            4,
                            hPadding,
                            36,
                          ),
                          children: [
                            if (isOffline) ...[
                              const OfflineRecordsBanner(),
                              const SizedBox(height: 12),
                            ],
                            if (uploadBanner.status ==
                                    RecordUploadBannerStatus.uploading ||
                                uploadBanner.status ==
                                    RecordUploadBannerStatus.failed) ...[
                              UploadStatusBannerCard(
                                banner: uploadBanner,
                                onViewUpload: () =>
                                    context.push('/records/upload'),
                                onRetryUpload: () {
                                  ref
                                      .read(recordUploadBannerProvider.notifier)
                                      .dismiss();
                                  context.push('/records/upload');
                                },
                                onDismiss: () => ref
                                    .read(recordUploadBannerProvider.notifier)
                                    .dismiss(),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (isTablet) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 12,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        searchBar,
                                        const SizedBox(height: 14),
                                        heroWidget,
                                        const SizedBox(height: 20),
                                        categoriesSection,
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 20),
                                  Expanded(
                                    flex: 9,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        statsSection,
                                        const SizedBox(height: 18),
                                        quickActionsSection,
                                        const SizedBox(height: 18),
                                        storageCard,
                                        const SizedBox(height: 14),
                                        privacyOrOfflineCard,
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (!isEmptyLocker && !isOffline) ...[
                                const SizedBox(height: 22),
                                recentRecordsSection,
                              ],
                            ] else ...[
                              searchBar,
                              const SizedBox(height: 14),
                              heroWidget,
                              const SizedBox(height: 14),
                              statsSection,
                              if (!isEmptyLocker) ...[
                                const SizedBox(height: 18),
                                quickActionsSection,
                              ],
                              const SizedBox(height: 20),
                              categoriesSection,
                              if (!isEmptyLocker && !isOffline) ...[
                                const SizedBox(height: 20),
                                recentRecordsSection,
                              ],
                              if (!isEmptyLocker && !isOffline) ...[
                                const SizedBox(height: 18),
                                storageCard,
                              ],
                              const SizedBox(height: 14),
                              privacyOrOfflineCard,
                            ],
                            const SizedBox(height: 22),
                            Text(
                              'Portfolio Demo — Use fictional medical documents only.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                fontSize: 11,
                              ),
                            ),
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
}
