import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';
import 'package:mediconnect/features/records/presentation/storage_documents_sheets.dart';

enum _BreakdownMode { category, fileType }

enum _CleanupStage { pending, processing, delayed, completed }

class StorageDocumentsScreen extends ConsumerStatefulWidget {
  const StorageDocumentsScreen({super.key});

  @override
  ConsumerState<StorageDocumentsScreen> createState() =>
      _StorageDocumentsScreenState();
}

class _StorageDocumentsScreenState
    extends ConsumerState<StorageDocumentsScreen> {
  static const double _cloudLimitMb = 250.0;

  _BreakdownMode _breakdownMode = _BreakdownMode.category;
  bool _showAllCategories = false;
  bool _showTipsCard = false;

  _CleanupStage _cleanupStage = _CleanupStage.pending;
  double _deviceCacheMb = 6.4;
  bool _tempFilesClearedBanner = false;
  bool _cancellingIncomplete = false;

  final _pendingKey = GlobalKey();
  final _incompleteKey = GlobalKey();

  List<StorageDocumentEntry> _extractDocs(List<MedicalRecord> records) {
    final list = <StorageDocumentEntry>[];
    for (final r in records) {
      if (r.attachments.isNotEmpty) {
        for (final att in r.attachments) {
          list.add(
            StorageDocumentEntry(
              id: att.id,
              fileName: att.originalFilename,
              record: r,
              extensionLabel: att.extensionLabel,
              sizeMb: att.sizeMb.clamp(0.01, 100.0),
            ),
          );
        }
        continue;
      }
      final raw = (r.attachmentLabel ?? '').trim();
      final totalMb = estimateRecordSizeMb(r);
      if (raw.isEmpty) {
        final base = r.title.trim().replaceAll(' ', '_');
        list.add(
          StorageDocumentEntry(
            id: '${r.id}-0',
            fileName: '$base.pdf',
            record: r,
            extensionLabel: 'PDF',
            sizeMb: totalMb,
          ),
        );
      } else {
        final names = raw
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        final each = names.isEmpty ? totalMb : (totalMb / names.length);
        for (var i = 0; i < names.length; i++) {
          final fn = names[i];
          final dot = fn.lastIndexOf('.');
          final ext = (dot == -1 || dot == fn.length - 1)
              ? 'PDF'
              : fn.substring(dot + 1).toUpperCase();
          list.add(
            StorageDocumentEntry(
              id: '${r.id}-$i',
              fileName: fn,
              record: r,
              extensionLabel: ext,
              sizeMb: each,
            ),
          );
        }
      }
    }
    list.sort((a, b) => b.sizeMb.compareTo(a.sizeMb));
    return list;
  }

  Future<void> _openLargeDocuments(List<StorageDocumentEntry> docs) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LargeDocumentsScreen(documents: docs),
      ),
    );
  }

  Future<void> _handleClearTempFiles() async {
    if (_deviceCacheMb <= 0) return;
    final confirmed = await showClearTempFilesConfirmSheet(
      context,
      estimatedMb: _deviceCacheMb,
    );
    if (!mounted || !confirmed) return;
    setState(() {
      _deviceCacheMb = 0.0;
      _tempFilesClearedBanner = true;
    });
  }

  Future<void> _handleCheckCleanupStatus(
    List<DeletionRequestStatus> deletions,
  ) async {
    final pending = deletions.where((d) => d.status != 'completed').toList();
    if (pending.isEmpty) return;
    setState(() => _cleanupStage = _CleanupStage.processing);
    try {
      for (final d in pending) {
        await ref
            .read(recordsControllerProvider.notifier)
            .reconcileDeletionRequest(d.requestId);
      }
      if (!mounted) return;
      setState(() => _cleanupStage = _CleanupStage.completed);
    } catch (_) {
      if (!mounted) return;
      setState(() => _cleanupStage = _CleanupStage.delayed);
    }
  }

  Future<void> _openCleanupDetails(
    List<DeletionRequestStatus> deletions,
    double pendingCleanupMb,
  ) async {
    final latest = deletions.isNotEmpty ? deletions.first : null;
    final statusLabel = latest != null
        ? (latest.status[0].toUpperCase() + latest.status.substring(1))
        : switch (_cleanupStage) {
            _CleanupStage.pending => 'Pending',
            _CleanupStage.processing => 'Processing',
            _CleanupStage.delayed => 'Delayed',
            _CleanupStage.completed => 'Completed',
          };
    final refresh = await showCleanupDetailsSheet(
      context,
      statusLabel: statusLabel,
      stagedDocuments: latest?.stagedDocuments ?? 0,
      deletedDocuments: latest?.deletedDocuments ?? 0,
      remainingDocuments: latest?.remainingDocuments ?? 0,
      releasedMb: (latest?.releasedBytes ?? 0) / 1000000.0,
      remainingMb: pendingCleanupMb,
    );
    if (refresh && mounted) {
      await _handleCheckCleanupStatus(deletions);
    }
  }

  Future<void> _handleCancelIncompleteUpload(
    List<IncompleteUploadSession> sessions,
  ) async {
    if (sessions.isEmpty) return;
    final confirmed = await showCancelIncompleteUploadSheet(context);
    if (!mounted || !confirmed) return;
    setState(() => _cancellingIncomplete = true);
    try {
      for (final s in sessions) {
        await ref
            .read(recordsControllerProvider.notifier)
            .cancelUploadSession(s.id);
      }
    } finally {
      if (mounted) {
        setState(() => _cancellingIncomplete = false);
      }
    }
  }

  Future<void> _openFreeUpSpace({
    required List<StorageDocumentEntry> docs,
    required int recordsCount,
    required bool hasIncompleteUpload,
    required double pendingCleanupMb,
    required List<DeletionRequestStatus> deletions,
  }) async {
    final largeDocs = docs.take(5).toList();
    final largeMb = largeDocs.fold<double>(0.0, (s, d) => s + d.sizeMb);
    final action = await showFreeUpSpaceSheet(
      context,
      largeCount: docs.length,
      largeMb: largeMb,
      activeRecordsCount: recordsCount,
      hasIncompleteUploads: hasIncompleteUpload,
      pendingCleanupMb: pendingCleanupMb,
      deviceCacheMb: _deviceCacheMb,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case FreeUpSpaceAction.reviewLargeDocuments:
        await _openLargeDocuments(docs);
      case FreeUpSpaceAction.reviewRecords:
        context.push('/records/all');
      case FreeUpSpaceAction.manageIncompleteUploads:
        if (_incompleteKey.currentContext != null) {
          Scrollable.ensureVisible(
            _incompleteKey.currentContext!,
            duration: const Duration(milliseconds: 280),
          );
        }
      case FreeUpSpaceAction.checkPendingCleanup:
        if (_pendingKey.currentContext != null) {
          Scrollable.ensureVisible(
            _pendingKey.currentContext!,
            duration: const Duration(milliseconds: 280),
          );
        } else {
          await _openCleanupDetails(deletions, pendingCleanupMb);
        }
      case FreeUpSpaceAction.clearTemporaryFiles:
        await _handleClearTempFiles();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : const Color(0xFFF6F8FA);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final recordsAsync = ref.watch(allPatientRecordsProvider);
    final summaryAsync = ref.watch(storageSummaryProvider);
    final cleanupAsync = ref.watch(pendingCleanupProvider);
    final incompleteAsync = ref.watch(incompleteUploadSessionsProvider);

    final liveSummary = summaryAsync.value;
    final liveDeletions = cleanupAsync.value ?? const [];
    final liveIncomplete = incompleteAsync.value ?? const [];
    final pendingCleanupMb =
        (liveSummary?.pendingCleanupBytes ?? 0) / 1000000.0;
    final hasIncompleteUpload = liveIncomplete.isNotEmpty;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            recordsAsync.when(
              data: (records) {
                final storage = computeRecordStorage(records);
                final activeMb = liveSummary != null
                    ? (liveSummary.activeDocumentBytes / 1000000.0)
                    : storage.usedMb;
                final available = liveSummary != null
                    ? (liveSummary.availableBytes / 1000000.0)
                    : (_cloudLimitMb - activeMb - pendingCleanupMb)
                        .clamp(0.0, _cloudLimitMb);
                return _StorageHeaderBar(
                  onBack: () => context.pop(),
                  onInfo: () => showAboutYourStorageSheet(
                    context,
                    activeMb: activeMb,
                    pendingCleanupMb: pendingCleanupMb,
                    availableMb: available,
                    deviceCacheMb: _deviceCacheMb,
                  ),
                );
              },
              loading: () => _StorageHeaderBar(
                onBack: () => context.pop(),
                onInfo: () {},
              ),
              error: (_, _) => _StorageHeaderBar(
                onBack: () => context.pop(),
                onInfo: () {},
              ),
            ),
            Expanded(
              child: recordsAsync.when(
                loading: () => const _StorageSkeletonView(),
                error: (_, _) => _StorageErrorView(
                  onRetry: () => ref
                      .read(allPatientRecordsProvider.notifier)
                      .refresh(),
                ),
                data: (records) {
                  final docs = _extractDocs(records);
                  final storage = computeRecordStorage(records);
                  final activeMb = liveSummary != null
                      ? (liveSummary.activeDocumentBytes / 1000000.0)
                      : storage.usedMb;
                  final totalUsed = liveSummary != null
                      ? (liveSummary.usedBytes / 1000000.0)
                      : (activeMb + pendingCleanupMb).clamp(0.0, 999.0);
                  final available = liveSummary != null
                      ? (liveSummary.availableBytes / 1000000.0)
                      : (_cloudLimitMb - totalUsed).clamp(0.0, _cloudLimitMb);

                  if (records.isEmpty && pendingCleanupMb == 0) {
                    return _buildEmptyState(
                      context,
                      available: _cloudLimitMb,
                    );
                  }

                  final size = MediaQuery.sizeOf(context);
                  final isTwoCol = size.width >= 600;

                  if (isTwoCol) {
                    return _buildTwoColumnLayout(
                      context,
                      records: records,
                      docs: docs,
                      activeMb: activeMb,
                      pendingCleanupMb: pendingCleanupMb,
                      hasIncompleteUpload: hasIncompleteUpload,
                      deletions: liveDeletions,
                      incompleteSessions: liveIncomplete,
                      totalUsed: totalUsed,
                      available: available,
                      isOffline: isOffline,
                    );
                  }

                  return _buildSingleColumnLayout(
                    context,
                    records: records,
                    docs: docs,
                    activeMb: activeMb,
                    pendingCleanupMb: pendingCleanupMb,
                    hasIncompleteUpload: hasIncompleteUpload,
                    deletions: liveDeletions,
                    incompleteSessions: liveIncomplete,
                    totalUsed: totalUsed,
                    available: available,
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

  Widget _buildEmptyState(BuildContext context, {required double available}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StorageHeroCard(
                activeMb: 0,
                pendingMb: 0,
                limitMb: _cloudLimitMb,
                availableMb: available,
              ),
              const SizedBox(height: 14),
              _SummaryStatGrid(
                recordCount: 0,
                docCount: 0,
                availableMb: available,
                pendingMb: 0,
                onRecordsTap: () => context.push('/records/all'),
                onDocsTap: () {},
                onPendingTap: () {},
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3832)
                            : const Color(0xFFD5F5EE),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.cloudUpload,
                        color: accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Your health storage is ready.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Upload your first medical document to keep your health records organized.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton(
                        onPressed: () => context.push('/records/upload'),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSingleColumnLayout(
    BuildContext context, {
    required List<MedicalRecord> records,
    required List<StorageDocumentEntry> docs,
    required double activeMb,
    required double pendingCleanupMb,
    required bool hasIncompleteUpload,
    required List<DeletionRequestStatus> deletions,
    required List<IncompleteUploadSession> incompleteSessions,
    required double totalUsed,
    required double available,
    required bool isOffline,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOffline) ...[
                const _OfflineStorageBanner(),
                const SizedBox(height: 12),
              ],
              _StorageHeroCard(
                activeMb: activeMb,
                pendingMb: pendingCleanupMb,
                limitMb: _cloudLimitMb,
                availableMb: available,
              ),
              if (totalUsed >= _cloudLimitMb) ...[
                const SizedBox(height: 12),
                const _StorageLimitReachedBanner(),
              ],
              const SizedBox(height: 14),
              _SummaryStatGrid(
                recordCount: records.length,
                docCount: docs.length,
                availableMb: available,
                pendingMb: pendingCleanupMb,
                onRecordsTap: () => context.push('/records/all'),
                onDocsTap: () => _openLargeDocuments(docs),
                onPendingTap: () =>
                    _openCleanupDetails(deletions, pendingCleanupMb),
              ),
              const SizedBox(height: 12),
              _QuickManagementGrid(
                onAllRecords: () => context.push('/records/all'),
                onLargeDocs: () => _openLargeDocuments(docs),
                onRecentUploads: () => context.push('/records/all'),
                onFreeUpSpace: () => _openFreeUpSpace(
                  docs: docs,
                  recordsCount: records.length,
                  hasIncompleteUpload: hasIncompleteUpload,
                  pendingCleanupMb: pendingCleanupMb,
                  deletions: deletions,
                ),
              ),
              const SizedBox(height: 16),
              _StorageBreakdownCard(
                records: records,
                docs: docs,
                activeMb: activeMb,
                mode: _breakdownMode,
                showAllCategories: _showAllCategories,
                onModeChanged: (m) => setState(() => _breakdownMode = m),
                onToggleShowAll: () =>
                    setState(() => _showAllCategories = !_showAllCategories),
                onCategoryTap: (cat) =>
                    context.push('/records/all?category=${cat.name}'),
              ),
              const SizedBox(height: 16),
              _LargeDocumentsPreviewCard(
                docs: docs,
                onViewAll: () => _openLargeDocuments(docs),
              ),
              const SizedBox(height: 16),
              _RecentUploadsCard(
                records: records,
                onViewAll: () => context.push('/records/all'),
                onRecordTap: (r) => context.push('/records/${r.id}'),
              ),
              if (pendingCleanupMb > 0 ||
                  _cleanupStage == _CleanupStage.completed) ...[
                const SizedBox(height: 16),
                _PendingCleanupCard(
                  key: _pendingKey,
                  stage: pendingCleanupMb > 0
                      ? _CleanupStage.pending
                      : _cleanupStage,
                  pendingMb: pendingCleanupMb,
                  onCheckStatus: () => _handleCheckCleanupStatus(deletions),
                  onViewDetails: () =>
                      _openCleanupDetails(deletions, pendingCleanupMb),
                ),
              ],
              if (hasIncompleteUpload) ...[
                const SizedBox(height: 16),
                _IncompleteUploadsCard(
                  key: _incompleteKey,
                  cancelling: _cancellingIncomplete,
                  onResume: () => context.push('/records/upload'),
                  onCancel: () =>
                      _handleCancelIncompleteUpload(incompleteSessions),
                ),
              ],
              const SizedBox(height: 16),
              _DeviceStorageCard(
                cacheMb: _deviceCacheMb,
                clearedBanner: _tempFilesClearedBanner,
                onClear: _handleClearTempFiles,
              ),
              if (_showTipsCard) ...[
                const SizedBox(height: 14),
                const _StorageTipsCard(),
              ],
              const SizedBox(height: 14),
              _StoragePrivacyCard(
                onToggleTips: () =>
                    setState(() => _showTipsCard = !_showTipsCard),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTwoColumnLayout(
    BuildContext context, {
    required List<MedicalRecord> records,
    required List<StorageDocumentEntry> docs,
    required double activeMb,
    required double pendingCleanupMb,
    required bool hasIncompleteUpload,
    required List<DeletionRequestStatus> deletions,
    required List<IncompleteUploadSession> incompleteSessions,
    required double totalUsed,
    required double available,
    required bool isOffline,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1020),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOffline) ...[
                const _OfflineStorageBanner(),
                const SizedBox(height: 12),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StorageHeroCard(
                          activeMb: activeMb,
                          pendingMb: pendingCleanupMb,
                          limitMb: _cloudLimitMb,
                          availableMb: available,
                        ),
                        if (totalUsed >= _cloudLimitMb) ...[
                          const SizedBox(height: 12),
                          const _StorageLimitReachedBanner(),
                        ],
                        const SizedBox(height: 16),
                        _StorageBreakdownCard(
                          records: records,
                          docs: docs,
                          activeMb: activeMb,
                          mode: _breakdownMode,
                          showAllCategories: _showAllCategories,
                          onModeChanged: (m) =>
                              setState(() => _breakdownMode = m),
                          onToggleShowAll: () => setState(
                              () => _showAllCategories = !_showAllCategories),
                          onCategoryTap: (cat) => context
                              .push('/records/all?category=${cat.name}'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SummaryStatGrid(
                          recordCount: records.length,
                          docCount: docs.length,
                          availableMb: available,
                          pendingMb: pendingCleanupMb,
                          onRecordsTap: () => context.push('/records/all'),
                          onDocsTap: () => _openLargeDocuments(docs),
                          onPendingTap: () =>
                              _openCleanupDetails(deletions, pendingCleanupMb),
                        ),
                        const SizedBox(height: 12),
                        _QuickManagementGrid(
                          onAllRecords: () => context.push('/records/all'),
                          onLargeDocs: () => _openLargeDocuments(docs),
                          onRecentUploads: () => context.push('/records/all'),
                          onFreeUpSpace: () => _openFreeUpSpace(
                            docs: docs,
                            recordsCount: records.length,
                            hasIncompleteUpload: hasIncompleteUpload,
                            pendingCleanupMb: pendingCleanupMb,
                            deletions: deletions,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _LargeDocumentsPreviewCard(
                          docs: docs,
                          onViewAll: () => _openLargeDocuments(docs),
                        ),
                        const SizedBox(height: 16),
                        _RecentUploadsCard(
                          records: records,
                          onViewAll: () => context.push('/records/all'),
                          onRecordTap: (r) =>
                              context.push('/records/${r.id}'),
                        ),
                        if (pendingCleanupMb > 0 ||
                            _cleanupStage == _CleanupStage.completed) ...[
                          const SizedBox(height: 16),
                          _PendingCleanupCard(
                            key: _pendingKey,
                            stage: pendingCleanupMb > 0
                                ? _CleanupStage.pending
                                : _cleanupStage,
                            pendingMb: pendingCleanupMb,
                            onCheckStatus: () =>
                                _handleCheckCleanupStatus(deletions),
                            onViewDetails: () =>
                                _openCleanupDetails(deletions, pendingCleanupMb),
                          ),
                        ],
                        if (hasIncompleteUpload) ...[
                          const SizedBox(height: 16),
                          _IncompleteUploadsCard(
                            key: _incompleteKey,
                            cancelling: _cancellingIncomplete,
                            onResume: () => context.push('/records/upload'),
                            onCancel: () =>
                                _handleCancelIncompleteUpload(incompleteSessions),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _DeviceStorageCard(
                          cacheMb: _deviceCacheMb,
                          clearedBanner: _tempFilesClearedBanner,
                          onClear: _handleClearTempFiles,
                        ),
                        const SizedBox(height: 14),
                        _StoragePrivacyCard(
                          onToggleTips: () =>
                              setState(() => _showTipsCard = !_showTipsCard),
                        ),
                      ],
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
}

class _StorageHeaderBar extends StatelessWidget {
  const _StorageHeaderBar({required this.onBack, required this.onInfo});

  final VoidCallback onBack;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          InkWell(
            onTap: onBack,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: surface,
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                size: 18,
                color: textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Storage & Documents',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                Text(
                  'Manage your medical document storage',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onInfo,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: surface,
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Icon(
                Icons.info_outline_rounded,
                size: 19,
                color: textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageHeroCard extends StatelessWidget {
  const _StorageHeroCard({
    required this.activeMb,
    required this.pendingMb,
    required this.limitMb,
    required this.availableMb,
  });

  final double activeMb;
  final double pendingMb;
  final double limitMb;
  final double availableMb;

  @override
  Widget build(BuildContext context) {
    final totalUsed = (activeMb + pendingMb).clamp(0.0, limitMb * 2);
    final pct = ((totalUsed / limitMb) * 100).clamp(0.0, 100.0);
    final activeFrac = (activeMb / limitMb).clamp(0.0, 1.0);
    final pendingFrac = (pendingMb / limitMb).clamp(0.0, 1.0 - activeFrac);

    final isFull = pct >= 100;
    final isAlmost = pct >= 95 && !isFull;
    final isWarning = pct >= 80 && !isAlmost && !isFull;

    final statusTitle = isFull
        ? 'Storage limit reached.'
        : (isAlmost
            ? 'Almost out of storage.'
            : (isWarning ? 'Storage is filling up.' : 'Storage available.'));
    final statusBody = isFull
        ? 'Free up space before uploading additional documents.'
        : (isAlmost || isWarning
            ? 'Review large documents to free up space.'
            : 'You have enough space for more medical documents.');

    final barColor = isFull
        ? const Color(0xFFEF4444)
        : (isAlmost || isWarning
            ? const Color(0xFFF59E0B)
            : const Color(0xFF2DD4BF));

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
                      'YOUR HEALTH STORAGE',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: Color(0xFFA7F3D0),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Your documents,\nsecurely stored.',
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.cloudUpload,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(color: Colors.white),
                    children: [
                      TextSpan(
                        text: totalUsed == totalUsed.roundToDouble()
                            ? '${totalUsed.toInt()} MB '
                            : '${totalUsed.toStringAsFixed(1)} MB ',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: 'of ${limitMb.toInt()} MB',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${pct.toStringAsFixed(1)}% used',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 7,
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  final w = constraints.maxWidth;
                  return Stack(
                    children: [
                      Container(color: Colors.white.withValues(alpha: 0.18)),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: (w * activeFrac).clamp(activeMb > 0 ? 6.0 : 0.0, w),
                        child: Container(color: barColor),
                      ),
                      if (pendingMb > 0)
                        Positioned(
                          left: w * activeFrac,
                          top: 0,
                          bottom: 0,
                          width: (w * pendingFrac).clamp(4.0, w),
                          child: Container(color: const Color(0xFFFBBF24)),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Available: ${availableMb.toStringAsFixed(0)} MB',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
              Text(
                'Active + Pending cleanup',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isFull || isAlmost || isWarning
                      ? LucideIcons.triangleAlert
                      : LucideIcons.circleCheck,
                  size: 16,
                  color: isFull || isAlmost || isWarning
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFF6EE7B7),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusTitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        statusBody,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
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

class _SummaryStatGrid extends StatelessWidget {
  const _SummaryStatGrid({
    required this.recordCount,
    required this.docCount,
    required this.availableMb,
    required this.pendingMb,
    required this.onRecordsTap,
    required this.onDocsTap,
    required this.onPendingTap,
  });

  final int recordCount;
  final int docCount;
  final double availableMb;
  final double pendingMb;
  final VoidCallback onRecordsTap;
  final VoidCallback onDocsTap;
  final VoidCallback onPendingTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: LucideIcons.folder,
                value: '$recordCount',
                label: 'Medical Records',
                onTap: onRecordsTap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: LucideIcons.fileText,
                value: '$docCount',
                label: 'Active Documents',
                onTap: onDocsTap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: LucideIcons.cloudUpload,
                value: '${availableMb.toStringAsFixed(0)} MB',
                label: 'Available Storage',
                onTap: null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: LucideIcons.clock,
                value: '${pendingMb.toStringAsFixed(1)} MB',
                label: 'Pending Cleanup',
                iconColor: const Color(0xFFD97706),
                onTap: onPendingTap,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = iconColor ?? (isDark ? AppColors.secondary : AppColors.primary);

    return InkWell(
      onTap: onTap,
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
            Icon(icon, size: 17, color: accent),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickManagementGrid extends StatelessWidget {
  const _QuickManagementGrid({
    required this.onAllRecords,
    required this.onLargeDocs,
    required this.onRecentUploads,
    required this.onFreeUpSpace,
  });

  final VoidCallback onAllRecords;
  final VoidCallback onLargeDocs;
  final VoidCallback onRecentUploads;
  final VoidCallback onFreeUpSpace;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickManageTile(
                icon: LucideIcons.folder,
                label: 'All Records',
                onTap: onAllRecords,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickManageTile(
                icon: LucideIcons.fileText,
                label: 'Large Documents',
                onTap: onLargeDocs,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickManageTile(
                icon: LucideIcons.clock,
                label: 'Recent Uploads',
                onTap: onRecentUploads,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickManageTile(
                icon: LucideIcons.trash2,
                label: 'Free Up Space',
                onTap: onFreeUpSpace,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickManageTile extends StatelessWidget {
  const _QuickManageTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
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
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3832)
                    : const Color(0xFFD5F5EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: accent),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorageBreakdownCard extends StatelessWidget {
  const _StorageBreakdownCard({
    required this.records,
    required this.docs,
    required this.activeMb,
    required this.mode,
    required this.showAllCategories,
    required this.onModeChanged,
    required this.onToggleShowAll,
    required this.onCategoryTap,
  });

  final List<MedicalRecord> records;
  final List<StorageDocumentEntry> docs;
  final double activeMb;
  final _BreakdownMode mode;
  final bool showAllCategories;
  final ValueChanged<_BreakdownMode> onModeChanged;
  final VoidCallback onToggleShowAll;
  final ValueChanged<RecordCategory> onCategoryTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final catTotals = <RecordCategory, double>{
      for (final c in browseDocumentCategories) c: 0.0,
    };
    for (final r in records) {
      catTotals[r.category] =
          (catTotals[r.category] ?? 0.0) + estimateRecordSizeMb(r);
    }
    final sortedCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final displayedCats =
        showAllCategories ? sortedCats : sortedCats.take(5).toList();

    final fileTypeTotals = <String, double>{
      'PDF': 0.0,
      'JPEG': 0.0,
      'PNG': 0.0,
      'WEBP': 0.0,
    };
    for (final d in docs) {
      final ext = d.extensionLabel.toUpperCase();
      final key = (ext == 'JPG' || ext == 'JPEG')
          ? 'JPEG'
          : (fileTypeTotals.containsKey(ext) ? ext : 'PDF');
      fileTypeTotals[key] = (fileTypeTotals[key] ?? 0.0) + d.sizeMb;
    }

    final safeTotal = activeMb <= 0 ? 1.0 : activeMb;
    final segments = mode == _BreakdownMode.category
        ? sortedCats
            .where((e) => e.value > 0)
            .map(
              (e) => (
                color: recordCategoryVisual(e.key, isDark: isDark).accent,
                fraction: (e.value / safeTotal).clamp(0.0, 1.0),
              ),
            )
            .toList()
        : [
            (color: const Color(0xFF087F72), fraction: (fileTypeTotals['PDF']! / safeTotal)),
            (color: const Color(0xFF2563EB), fraction: (fileTypeTotals['JPEG']! / safeTotal)),
            (color: const Color(0xFF7C3AED), fraction: (fileTypeTotals['PNG']! / safeTotal)),
            (color: const Color(0xFFF59E0B), fraction: (fileTypeTotals['WEBP']! / safeTotal)),
          ].where((e) => e.fraction > 0).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Storage Breakdown',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => onModeChanged(_BreakdownMode.category),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: mode == _BreakdownMode.category
                            ? accent
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        'By Category',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: mode == _BreakdownMode.category
                              ? Colors.white
                              : muted,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => onModeChanged(_BreakdownMode.fileType),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: mode == _BreakdownMode.fileType
                            ? accent
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        'By File Type',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: mode == _BreakdownMode.fileType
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
          const SizedBox(height: 18),
          Center(
            child: SizedBox(
              width: 118,
              height: 118,
              child: CustomPaint(
                painter: _StorageDonutPainter(
                  segments: segments,
                  trackColor:
                      isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${activeMb.toStringAsFixed(1)} MB',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        'Active docs',
                        style: TextStyle(fontSize: 10.5, color: muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (mode == _BreakdownMode.category) ...[
            ...displayedCats.map((entry) {
              final visual = recordCategoryVisual(entry.key, isDark: isDark);
              final pct = ((entry.value / safeTotal) * 100).clamp(0.0, 100.0);
              return InkWell(
                onTap: () => onCategoryTap(entry.key),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: visual.tint,
                          shape: BoxShape.circle,
                        ),
                        child:
                            Icon(visual.icon, size: 15, color: visual.accent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.key.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${entry.value.toStringAsFixed(1)} MB • ${pct.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (pct / 100).clamp(0.0, 1.0),
                                minHeight: 4.5,
                                backgroundColor: isDark
                                    ? AppColors.darkBorder
                                    : const Color(0xFFE2E8F0),
                                color: visual.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.chevron_right_rounded, size: 17, color: muted),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: onToggleShowAll,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: Text(
                  showAllCategories
                      ? 'Show Fewer Categories ^'
                      : 'View All Categories v',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ] else ...[
            ...[
              ('PDF', fileTypeTotals['PDF']!, const Color(0xFF087F72), LucideIcons.fileText),
              ('JPEG', fileTypeTotals['JPEG']!, const Color(0xFF2563EB), LucideIcons.image),
              ('PNG', fileTypeTotals['PNG']!, const Color(0xFF7C3AED), LucideIcons.image),
              ('WEBP', fileTypeTotals['WEBP']!, const Color(0xFFF59E0B), LucideIcons.image),
            ].map((row) {
              final pct = ((row.$2 / safeTotal) * 100).clamp(0.0, 100.0);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: row.$3.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(row.$4, size: 15, color: row.$3),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  row.$1,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${row.$2.toStringAsFixed(1)} MB • ${pct.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (pct / 100).clamp(0.0, 1.0),
                              minHeight: 4.5,
                              backgroundColor: isDark
                                  ? AppColors.darkBorder
                                  : const Color(0xFFE2E8F0),
                              color: row.$3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 8),
            Text(
              'Summary records may include metadata files.',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _StorageDonutPainter extends CustomPainter {
  _StorageDonutPainter({required this.segments, required this.trackColor});

  final List<({Color color, double fraction})> segments;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 13.0;
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    var start = -math.pi / 2;
    for (final seg in segments) {
      final sweep = seg.fraction * math.pi * 2;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _StorageDonutPainter oldDelegate) =>
      oldDelegate.segments != segments || oldDelegate.trackColor != trackColor;
}

class _LargeDocumentsPreviewCard extends StatelessWidget {
  const _LargeDocumentsPreviewCard({
    required this.docs,
    required this.onViewAll,
  });

  final List<StorageDocumentEntry> docs;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final topDocs = docs.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Large Documents',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      'Documents using the most storage.',
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onViewAll,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text(
                  'View All',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...topDocs.map(
            (d) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3832)
                          : const Color(0xFFD5F5EE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      d.isPdf ? LucideIcons.fileText : LucideIcons.image,
                      size: 16,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          '${d.record.title} • ${d.extensionLabel} • ${d.sizeLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        showStorageDocumentOptionsSheet(context, d),
                    icon: Icon(Icons.more_vert_rounded, size: 18, color: muted),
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

class _RecentUploadsCard extends StatelessWidget {
  const _RecentUploadsCard({
    required this.records,
    required this.onViewAll,
    required this.onRecordTap,
  });

  final List<MedicalRecord> records;
  final VoidCallback onViewAll;
  final ValueChanged<MedicalRecord> onRecordTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final sorted = List<MedicalRecord>.from(records)
      ..sort((a, b) => b.recordedDate.compareTo(a.recordedDate));
    final top = sorted.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent Uploads',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAll,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text(
                  'View All',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...top.map((r) {
            final visual = recordCategoryVisual(r.category, isDark: isDark);
            final size = estimateRecordSizeMb(r);
            return InkWell(
              onTap: () => onRecordTap(r),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: visual.tint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(visual.icon, size: 16, color: visual.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            '${size.toStringAsFixed(1)} MB • Uploaded ${DateFormatters.shortDate(r.recordedDate)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 17, color: muted),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PendingCleanupCard extends StatelessWidget {
  const _PendingCleanupCard({
    super.key,
    required this.stage,
    required this.pendingMb,
    required this.onCheckStatus,
    required this.onViewDetails,
  });

  final _CleanupStage stage;
  final double pendingMb;
  final VoidCallback onCheckStatus;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final (badgeLabel, badgeBg, badgeFg) = switch (stage) {
      _CleanupStage.pending => (
          'Cleanup pending',
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
        ),
      _CleanupStage.processing => (
          'Cleanup processing',
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
        ),
      _CleanupStage.delayed => (
          'Cleanup delayed',
          const Color(0xFFFEE2E2),
          const Color(0xFFDC2626),
        ),
      _CleanupStage.completed => (
          'Completed',
          const Color(0xFFD5F5EE),
          const Color(0xFF047857),
        ),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.clock, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pending Cleanup',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            stage == _CleanupStage.completed
                ? 'Document cleanup completed.'
                : '1 record awaiting document cleanup.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            stage == _CleanupStage.completed
                ? 'Released storage has been returned to your cloud quota.'
                : '${pendingMb.toStringAsFixed(1)} MB pending release. These records have been removed from your active collection.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          if (stage != _CleanupStage.completed) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onCheckStatus,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Check Status',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onViewDetails,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'View Details',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _IncompleteUploadsCard extends StatelessWidget {
  const _IncompleteUploadsCard({
    super.key,
    required this.cancelling,
    required this.onResume,
    required this.onCancel,
  });

  final bool cancelling;
  final VoidCallback onResume;
  final VoidCallback onCancel;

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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.cloudUpload, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Incomplete Uploads',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Resume / cancel',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            cancelling
                ? 'Cancelling upload...'
                : '1 unfinished upload • 2.8 MB staged • Expires in 18 hrs',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: cancelling ? null : onResume,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Resume Upload',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: cancelling ? null : onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Cancel Upload',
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

class _DeviceStorageCard extends StatelessWidget {
  const _DeviceStorageCard({
    required this.cacheMb,
    required this.clearedBanner,
    required this.onClear,
  });

  final double cacheMb;
  final bool clearedBanner;
  final VoidCallback onClear;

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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Device Storage',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                cacheMb == 0
                    ? '0 MB'
                    : '${cacheMb.toStringAsFixed(1)} MB',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            clearedBanner
                ? 'Temporary files cleared • Unused cache removed'
                : 'Temporary document files • Calculated just now',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: clearedBanner ? accent : muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Temporary copies help you view documents. Clearing them does not remove your cloud medical records.',
            style: TextStyle(fontSize: 12, color: muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: OutlinedButton(
              onPressed: cacheMb == 0 ? null : onClear,
              style: OutlinedButton.styleFrom(
                foregroundColor: textPrimary,
                side: BorderSide(color: border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Clear Temporary Files',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageTipsCard extends StatelessWidget {
  const _StorageTipsCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final tips = [
      'Review documents you no longer need',
      'Download important documents before removing records',
      'Avoid uploading duplicate files',
      'Cancel abandoned uploads',
      'Clear unused temporary device files',
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Manage Your Storage Better',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          ...tips.map(
            (tip) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.circleCheck, size: 15, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tip,
                      style: TextStyle(fontSize: 12.5, color: textPrimary),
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

class _StoragePrivacyCard extends StatelessWidget {
  const _StoragePrivacyCard({required this.onToggleTips});

  final VoidCallback onToggleTips;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E3530) : const Color(0xFFD5F5EE);
    final border =
        isDark ? const Color(0xFF1A5A52) : const Color(0xFFB5E9DF);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? const Color(0xFFB7DDD7) : const Color(0xFF285751);
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldCheck, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your documents remain private.',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Your medical documents are stored in private storage. Healora requires authorized access to view or manage them.',
                  style: TextStyle(fontSize: 12, color: muted, height: 1.4),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: onToggleTips,
                  child: Text(
                    'Privacy & Storage Tips',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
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

class _OfflineStorageBanner extends StatelessWidget {
  const _OfflineStorageBanner();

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
              "You're offline. Showing cached storage data; cloud actions are paused.",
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

class _StorageLimitReachedBanner extends StatelessWidget {
  const _StorageLimitReachedBanner();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF34181E) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.triangleAlert,
            size: 17,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Storage limit reached',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFB91C1C),
                  ),
                ),
                Text(
                  'Your cloud storage limit is reached. You can still view, download, or delete existing records.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFDC2626),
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

class _StorageErrorView extends StatelessWidget {
  const _StorageErrorView({required this.onRetry});

  final VoidCallback onRetry;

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
                  'Storage information unavailable.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "We couldn't load your storage summary right now. Please try again.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Retry',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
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

class _StorageSkeletonView extends StatelessWidget {
  const _StorageSkeletonView();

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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        children: [
          box(180),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: box(82)),
              const SizedBox(width: 10),
              Expanded(child: box(82)),
            ],
          ),
          const SizedBox(height: 14),
          box(210),
        ],
      ),
    );
  }
}
