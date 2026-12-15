import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/file_save_helper.dart';
import 'package:mediconnect/features/records/presentation/preview_documents_helpers.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';
import 'package:mediconnect/features/records/presentation/share_download_sheet_and_modals.dart';

class ShareDownloadScreen extends ConsumerStatefulWidget {
  const ShareDownloadScreen({
    super.key,
    required this.recordId,
    this.initialMode = ShareDownloadMode.share,
    this.initialDocName,
  });

  final String recordId;
  final ShareDownloadMode initialMode;
  final String? initialDocName;

  @override
  ConsumerState<ShareDownloadScreen> createState() =>
      _ShareDownloadScreenState();
}

enum _ShareDownloadStage {
  configure,
  preparing,
  downloading,
  creatingZip,
  exportReady,
  downloadComplete,
  partialFailure,
  retryingFailed,
  exportFailure,
  insufficientStorage,
  expiredAccess,
  recordChanged,
  sessionExpired,
}

class _ShareDownloadScreenState extends ConsumerState<ShareDownloadScreen> {
  final _filenameController = TextEditingController();

  late ShareDownloadMode _mode;
  late ExportFileFormat _format;
  _ShareDownloadStage _stage = _ShareDownloadStage.configure;

  bool _initialized = false;
  bool _includeRecordSummary = false;
  bool _includeProviderInfo = false;
  bool _includePersonalNotes = false;
  bool _includeTags = false;

  List<UploadDraftFile> _documents = [];
  final Set<String> _selectedIds = {};
  final Set<String> _failedDocIds = {};
  Uint8List? _preparedZipBytes;

  String? _filenameError;
  String _selectedSaveLocation = 'Downloads';
  bool _showShareSuccessBanner = false;
  Timer? _shareSuccessTimer;

  // Progress animation fields
  double _progress = 0.2;
  int _prepareStep = 0; // 0: verifying, 1: downloading, 2: preparing
  int _activeDocIndex = 1;
  bool _cancelRequested = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _format = widget.initialMode == ShareDownloadMode.export
        ? ExportFileFormat.zip
        : ExportFileFormat.original;
    final now = DateTime.now();
    _filenameController.text =
        'healora-medical-record-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _shareSuccessTimer?.cancel();
    _filenameController.dispose();
    super.dispose();
  }

  void _initFromRecord(MedicalRecord record) {
    final docs = _extractDocuments(record);
    _documents = docs;
    _selectedIds.clear();

    if (widget.initialDocName != null && widget.initialDocName!.isNotEmpty) {
      final match = docs.where(
        (d) => d.name.toLowerCase() == widget.initialDocName!.toLowerCase(),
      );
      if (match.isNotEmpty) {
        _selectedIds.add(match.first.id);
      } else {
        _selectedIds.addAll(docs.map((e) => e.id));
      }
    } else {
      _selectedIds.addAll(docs.map((e) => e.id));
    }
    _initialized = true;
  }

  List<UploadDraftFile> _extractDocuments(MedicalRecord record) {
    if (record.attachments.isNotEmpty) {
      return record.attachments.map((att) {
        return UploadDraftFile(
          id: att.id,
          name: att.originalFilename,
          extensionLabel: att.extensionLabel,
          sizeMb: att.sizeMb.clamp(0.05, 50.0),
          pageCount: att.isPdf ? 2 : 1,
          sourceLabel: 'Record',
        );
      }).toList();
    }

    final raw = (record.attachmentLabel ?? '').trim();
    if (raw.isEmpty) {
      return [
        UploadDraftFile(
          id: 'doc-0',
          name: '${record.title.trim().replaceAll(' ', '_').toLowerCase()}.pdf',
          extensionLabel: 'PDF',
          sizeMb: 3.2,
          pageCount: 2,
          sourceLabel: 'Record',
        ),
      ];
    }

    final names = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return List.generate(names.length, (i) {
      final fileName = names[i];
      final dot = fileName.lastIndexOf('.');
      final ext = (dot == -1 || dot == fileName.length - 1)
          ? 'PDF'
          : fileName.substring(dot + 1).toUpperCase();
      final isPdf = ext == 'PDF';
      return UploadDraftFile(
        id: 'doc-$i-${fileName.hashCode}',
        name: fileName,
        extensionLabel: ext,
        sizeMb: isPdf ? 3.2 : 0.85,
        pageCount: isPdf ? 2 : 1,
        sourceLabel: 'Record',
      );
    });
  }

  List<UploadDraftFile> get _selectedDocuments =>
      _documents.where((d) => _selectedIds.contains(d.id)).toList();

  double get _totalAllMb =>
      _documents.fold<double>(0.0, (sum, d) => sum + d.sizeMb);

  double get _selectedTotalMb =>
      _selectedDocuments.fold<double>(0.0, (sum, d) => sum + d.sizeMb);

  String _formatSize(double mb) {
    if (mb <= 0) return '0 MB';
    if (mb < 1.0) return '${(mb * 1024).round()} KB';
    return '${mb.toStringAsFixed(2)} MB';
  }

  String _archiveEstimatedSize(double rawMb) {
    final zipped = (rawMb * 0.96).clamp(0.1, rawMb);
    return _formatSize(zipped);
  }

  bool get _allSelected =>
      _documents.isNotEmpty && _selectedIds.length == _documents.length;

  void _toggleSelectAll() {
    setState(() {
      if (_allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(_documents.map((d) => d.id));
      }
    });
  }

  void _toggleDoc(String docId) {
    setState(() {
      if (_selectedIds.contains(docId)) {
        _selectedIds.remove(docId);
      } else {
        _selectedIds.add(docId);
      }
    });
  }

  void _switchMode(ShareDownloadMode mode) {
    setState(() {
      _mode = mode;
      if (mode == ShareDownloadMode.export) {
        _format = ExportFileFormat.zip;
      }
    });
  }

  void _validateFilename(String raw) {
    final val = raw.trim();
    String? err;
    if (val.isEmpty) {
      err = 'File name cannot be empty.';
    } else if (RegExp(r'[/\\:*?"<>|]').hasMatch(val)) {
      err = 'File name cannot contain path separators (/ or \\).';
    }
    setState(() => _filenameError = err);
  }

  bool get _isFormValid {
    if (_selectedIds.isEmpty) return false;
    if (_format == ExportFileFormat.zip && _filenameError != null) return false;
    if (_format == ExportFileFormat.zip &&
        _filenameController.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  Future<void> _previewDoc(UploadDraftFile file) async {
    await showFullScreenDocumentPreview(context, file: file);
  }

  String _mimeTypeForDraft(UploadDraftFile d) {
    if (d.isPdf) return 'application/pdf';
    return switch (d.extensionLabel.toUpperCase()) {
      'PNG' => 'image/png',
      'WEBP' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  Future<Uint8List> _buildArchiveBytes(List<UploadDraftFile> docs) async {
    final ctrl = ref.read(recordsControllerProvider.notifier);
    final zipBytes = await ctrl.exportRecordZip(
      recordId: widget.recordId,
      attachmentIds: docs.map((e) => e.id).toList(),
      includeSummary: _includeRecordSummary,
      includeProvider: _includeProviderInfo,
      includeNotes: _includePersonalNotes,
      includeTags: _includeTags,
      fileName: _filenameController.text.trim(),
    );
    _preparedZipBytes = zipBytes;
    return zipBytes;
  }

  Future<void> _saveExportReadyToDevice(List<UploadDraftFile> docs) async {
    final folder = await showChooseSaveLocationSheet(context);
    if (!mounted || folder == null) return;
    _selectedSaveLocation = folder;
    try {
      final zipBytes = _preparedZipBytes ?? await _buildArchiveBytes(docs);
      await saveBytesToDevice(
        bytes: zipBytes,
        fileName: '${_filenameController.text.trim()}.zip',
        mimeType: 'application/zip',
      );
      if (!mounted) return;
      setState(() => _stage = _ShareDownloadStage.downloadComplete);
    } catch (_) {
      if (!mounted) return;
      setState(() => _stage = _ShareDownloadStage.exportFailure);
    }
  }

  Future<void> _handlePrimaryAction() async {
    FocusScope.of(context).unfocus();
    if (_format == ExportFileFormat.zip) {
      _validateFilename(_filenameController.text);
      if (_filenameError != null) return;
    }
    if (!_isFormValid) return;

    final docs = _selectedDocuments;
    final sizeStr = _formatSize(_selectedTotalMb);
    _preparedZipBytes = null;
    _failedDocIds.clear();

    if (_mode == ShareDownloadMode.share) {
      final confirmed = await showShareConfirmationDialog(
        context,
        documentCount: docs.length,
        totalSizeLabel: sizeStr,
        format: _format,
        includeSummary:
            _format == ExportFileFormat.zip && _includeRecordSummary,
      );
      if (!mounted || !confirmed) return;

      final ran = await _runPreparationSequence(
        targetStage: _format == ExportFileFormat.zip
            ? _ShareDownloadStage.creatingZip
            : _ShareDownloadStage.preparing,
      );
      if (!mounted || !ran) return;

      if (_format == ExportFileFormat.zip) {
        try {
          await _buildArchiveBytes(docs);
          if (!mounted) return;
          setState(() => _stage = _ShareDownloadStage.exportReady);
        } catch (_) {
          if (!mounted) return;
          setState(() => _stage = _ShareDownloadStage.exportFailure);
        }
      } else {
        await _openNativeShareSheet(docs, sizeStr);
      }
    } else if (_mode == ShareDownloadMode.download) {
      final confirmed = await showDownloadConfirmationDialog(
        context,
        documentCount: docs.length,
        totalSizeLabel: sizeStr,
        format: _format,
      );
      if (!mounted || !confirmed) return;

      final folder = await showChooseSaveLocationSheet(context);
      if (!mounted || folder == null) return;
      _selectedSaveLocation = folder;

      final ran = await _runPreparationSequence(
        targetStage: _format == ExportFileFormat.zip
            ? _ShareDownloadStage.creatingZip
            : _ShareDownloadStage.downloading,
      );
      if (!mounted || !ran) return;

      try {
        final ctrl = ref.read(recordsControllerProvider.notifier);
        if (_format == ExportFileFormat.zip) {
          final zipBytes = await _buildArchiveBytes(docs);
          await saveBytesToDevice(
            bytes: zipBytes,
            fileName: '${_filenameController.text.trim()}.zip',
            mimeType: 'application/zip',
          );
          if (!mounted) return;
          setState(() => _stage = _ShareDownloadStage.downloadComplete);
        } else {
          for (var i = 0; i < docs.length; i++) {
            if (!mounted || _cancelRequested) return;
            final d = docs[i];
            setState(() {
              _activeDocIndex = i + 1;
              _progress = (i + 1) / (docs.isEmpty ? 1 : docs.length);
            });
            try {
              final bytes = await ctrl.downloadAttachmentBytes(
                recordId: widget.recordId,
                attachmentId: d.id,
                purpose: 'download',
              );
              await saveBytesToDevice(
                bytes: bytes,
                fileName: d.name,
                mimeType: _mimeTypeForDraft(d),
              );
            } catch (_) {
              _failedDocIds.add(d.id);
            }
          }
          if (!mounted) return;
          setState(() {
            _stage = _failedDocIds.isEmpty
                ? _ShareDownloadStage.downloadComplete
                : _ShareDownloadStage.partialFailure;
          });
        }
      } catch (_) {
        if (!mounted) return;
        setState(() => _stage = _ShareDownloadStage.exportFailure);
      }
    } else {
      // Export mode
      final ran = await _runPreparationSequence(
        targetStage: _ShareDownloadStage.creatingZip,
      );
      if (!mounted || !ran) return;

      try {
        final zipBytes = await _buildArchiveBytes(docs);
        await saveBytesToDevice(
          bytes: zipBytes,
          fileName: '${_filenameController.text.trim()}.zip',
          mimeType: 'application/zip',
        );
        if (!mounted) return;
        setState(() => _stage = _ShareDownloadStage.exportReady);
      } catch (_) {
        if (!mounted) return;
        setState(() => _stage = _ShareDownloadStage.exportFailure);
      }
    }
  }

  Future<bool> _runPreparationSequence({
    required _ShareDownloadStage targetStage,
  }) async {
    _cancelRequested = false;
    final docs = _selectedDocuments;
    setState(() {
      _stage = targetStage;
      _progress = 0.18;
      _prepareStep = 0;
      _activeDocIndex = 1;
    });

    for (var step = 0; step < 3; step++) {
      await Future<void>.delayed(const Duration(milliseconds: 240));
      if (!mounted || _cancelRequested) return false;
      setState(() {
        _prepareStep = step;
        _activeDocIndex = (step + 1).clamp(1, docs.isEmpty ? 1 : docs.length);
        _progress = (step + 1) / 3.0;
      });
    }

    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted || _cancelRequested) return false;
    return true;
  }

  Future<void> _openNativeShareSheet(
    List<UploadDraftFile> docs,
    String sizeStr,
  ) async {
    final summaryText = _format == ExportFileFormat.zip
        ? '${_filenameController.text.trim()}.zip • ${_archiveEstimatedSize(_selectedTotalMb)}'
        : '${docs.length} ${docs.length == 1 ? 'file' : 'files'} ($sizeStr)';

    final chosen = await showNativeShareTargetSheet(
      context,
      files: docs,
      summaryText: summaryText,
    );
    if (!mounted) return;

    setState(() => _stage = _ShareDownloadStage.configure);
    if (chosen != null) {
      setState(() => _showShareSuccessBanner = true);
      _shareSuccessTimer?.cancel();
      _shareSuccessTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) {
          setState(() => _showShareSuccessBanner = false);
        }
      });
    }
  }

  Future<void> _handleCancelPreparation() async {
    final cancel = await showCancelPreparationConfirmDialog(context);
    if (!mounted || !cancel) return;
    _cancelRequested = true;
    setState(() => _stage = _ShareDownloadStage.configure);
  }

  Future<void> _retryFailedDocuments() async {
    _cancelRequested = false;
    final retryTargets = _documents
        .where((d) => _failedDocIds.contains(d.id))
        .toList();
    if (retryTargets.isEmpty) {
      setState(() => _stage = _ShareDownloadStage.downloadComplete);
      return;
    }

    setState(() {
      _stage = _ShareDownloadStage.retryingFailed;
      _progress = 0.2;
    });

    final ctrl = ref.read(recordsControllerProvider.notifier);
    for (var i = 0; i < retryTargets.length; i++) {
      if (!mounted || _cancelRequested) return;
      final d = retryTargets[i];
      setState(() {
        _activeDocIndex = i + 1;
        _progress = (i + 1) / retryTargets.length;
      });
      try {
        final bytes = await ctrl.downloadAttachmentBytes(
          recordId: widget.recordId,
          attachmentId: d.id,
          purpose: 'download',
        );
        await saveBytesToDevice(
          bytes: bytes,
          fileName: d.name,
          mimeType: _mimeTypeForDraft(d),
        );
        _failedDocIds.remove(d.id);
      } catch (_) {
        // Keep in _failedDocIds so user can retry again
      }
    }

    if (!mounted || _cancelRequested) return;
    setState(() {
      _stage = _failedDocIds.isEmpty
          ? _ShareDownloadStage.downloadComplete
          : _ShareDownloadStage.partialFailure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : const Color(0xFFF6F8FA);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final recordAsync = ref.watch(recordDetailProvider(widget.recordId));

    ref.listen<AsyncValue<MedicalRecord?>>(
      recordDetailProvider(widget.recordId),
      (prev, next) {
        final latest = next.value;
        final prevVal = prev?.value;
        if (latest != null &&
            prevVal != null &&
            _initialized &&
            (latest.attachmentLabel != prevVal.attachmentLabel ||
                latest.title != prevVal.title)) {
          setState(() => _stage = _ShareDownloadStage.recordChanged);
        }
      },
    );

    if (_stage == _ShareDownloadStage.sessionExpired) {
      return Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              _ShareDownloadHeader(
                onBack: () => context.pop(),
                onClose: () => context.pop(),
              ),
              Expanded(
                child: _CenteredStatusCard(
                  icon: LucideIcons.lockKeyhole,
                  iconBg: isDark
                      ? const Color(0xFF421C22)
                      : const Color(0xFFFEE2E2),
                  iconColor: const Color(0xFFDC2626),
                  title: 'Session expired',
                  subtitle:
                      'Your session has expired. Please sign in again to share or download documents.',
                  primaryLabel: 'Sign In Again',
                  onPrimary: () => context.go('/auth'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      body: recordAsync.when(
        loading: () => SafeArea(
          child: Column(
            children: [
              _ShareDownloadHeader(
                onBack: () => context.pop(),
                onClose: () => context.pop(),
              ),
              const Expanded(
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        ),
        error: (_, _) => SafeArea(
          child: Column(
            children: [
              _ShareDownloadHeader(
                onBack: () => context.pop(),
                onClose: () => context.pop(),
              ),
              Expanded(
                child: _CenteredStatusCard(
                  icon: LucideIcons.triangleAlert,
                  iconBg: isDark
                      ? const Color(0xFF421C22)
                      : const Color(0xFFFEE2E2),
                  iconColor: const Color(0xFFDC2626),
                  title: 'Medical record unavailable',
                  subtitle:
                      'This record may have been removed or is no longer accessible.',
                  primaryLabel: 'Back to Medical Records',
                  onPrimary: () => context.go('/records'),
                ),
              ),
            ],
          ),
        ),
        data: (record) {
          if (record == null) {
            return SafeArea(
              child: Column(
                children: [
                  _ShareDownloadHeader(
                    onBack: () => context.pop(),
                    onClose: () => context.pop(),
                  ),
                  Expanded(
                    child: _CenteredStatusCard(
                      icon: LucideIcons.triangleAlert,
                      iconBg: isDark
                          ? const Color(0xFF421C22)
                          : const Color(0xFFFEE2E2),
                      iconColor: const Color(0xFFDC2626),
                      title: 'Medical record unavailable',
                      subtitle:
                          'This record may have been removed or is no longer accessible.',
                      primaryLabel: 'Back to Medical Records',
                      onPrimary: () => context.go('/records'),
                    ),
                  ),
                ],
              ),
            );
          }

          if (!_initialized) {
            _initFromRecord(record);
          }

          if (_stage != _ShareDownloadStage.configure) {
            return SafeArea(
              child: Column(
                children: [
                  _ShareDownloadHeader(
                    onBack: () =>
                        setState(() => _stage = _ShareDownloadStage.configure),
                    onClose: () => context.pop(),
                  ),
                  Expanded(child: _buildStageView(context, record)),
                ],
              ),
            );
          }

          final size = MediaQuery.sizeOf(context);
          final isLandscape = size.width >= 600 && size.width > size.height;
          final isTablet = size.width >= 768 && !isLandscape;

          return SafeArea(
            child: Column(
              children: [
                _ShareDownloadHeader(
                  onBack: () => context.pop(),
                  onClose: () => context.pop(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isTablet || isLandscape ? 24 : 16,
                      8,
                      isTablet || isLandscape ? 24 : 16,
                      24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth:
                              isLandscape ? 1020 : (isTablet ? 740 : 540),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_showShareSuccessBanner) ...[
                              _ShareHandoffBanner(
                                onDismiss: () => setState(
                                    () => _showShareSuccessBanner = false),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (isLandscape)
                              _buildLandscapeBody(context, record)
                            else
                              _buildSingleColumnBody(context, record),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _ShareDownloadBottomBar(
                  mode: _mode,
                  selectedCount: _selectedIds.length,
                  selectedSizeLabel: _formatSize(_selectedTotalMb),
                  isOffline: isOffline,
                  canSubmit: _isFormValid && !isOffline,
                  onCancel: () => context.pop(),
                  onSubmit: _handlePrimaryAction,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSingleColumnBody(BuildContext context, MedicalRecord record) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RecordHeaderSummaryCard(
          record: record,
          documentCount: _documents.length,
          totalSizeLabel: _formatSize(_totalAllMb),
        ),
        const SizedBox(height: 14),
        _ModeSegmentedBar(
          selectedMode: _mode,
          onSelect: _switchMode,
        ),
        const SizedBox(height: 8),
        _ModeHelperCaption(mode: _mode),
        const SizedBox(height: 16),
        _buildSelectDocumentsSection(),
        const SizedBox(height: 18),
        _buildFileFormatSection(),
        if (_format == ExportFileFormat.zip) ...[
          const SizedBox(height: 18),
          _buildAdditionalInfoSection(),
          const SizedBox(height: 18),
          _buildFileNameSection(),
        ],
        const SizedBox(height: 18),
        _ExportSummaryCard(
          selectedCount: _selectedIds.length,
          rawSizeLabel: _formatSize(_selectedTotalMb),
          format: _format,
          summaryIncluded:
              _format == ExportFileFormat.zip && _includeRecordSummary,
        ),
        const SizedBox(height: 16),
        const _ControlPrivacyCard(),
      ],
    );
  }

  Widget _buildLandscapeBody(BuildContext context, MedicalRecord record) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RecordHeaderSummaryCard(
                record: record,
                documentCount: _documents.length,
                totalSizeLabel: _formatSize(_totalAllMb),
              ),
              const SizedBox(height: 14),
              _ModeSegmentedBar(
                selectedMode: _mode,
                onSelect: _switchMode,
              ),
              const SizedBox(height: 8),
              _ModeHelperCaption(mode: _mode),
              const SizedBox(height: 16),
              _buildFileFormatSection(),
              if (_format == ExportFileFormat.zip) ...[
                const SizedBox(height: 16),
                _buildAdditionalInfoSection(),
                const SizedBox(height: 16),
                _buildFileNameSection(),
              ],
            ],
          ),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSelectDocumentsSection(),
              const SizedBox(height: 16),
              _ExportSummaryCard(
                selectedCount: _selectedIds.length,
                rawSizeLabel: _formatSize(_selectedTotalMb),
                format: _format,
                summaryIncluded:
                    _format == ExportFileFormat.zip && _includeRecordSummary,
              ),
              const SizedBox(height: 16),
              const _ControlPrivacyCard(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSelectDocumentsSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select Documents',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Choose the files you want to include.',
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _toggleSelectAll,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                _allSelected ? 'Deselect All' : 'Select All',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${_selectedIds.length} selected • ${_formatSize(_selectedTotalMb)}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        if (_selectedIds.isEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF34181E) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF7F1D1D)
                    : const Color(0xFFFCA5A5),
              ),
            ),
            child: Text(
              'Select at least one document to continue.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFDC2626),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        ..._documents.map(
          (doc) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SelectableDocumentCard(
              file: doc,
              selected: _selectedIds.contains(doc.id),
              onToggle: () => _toggleDoc(doc.id),
              onPreview: () => _previewDoc(doc),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFileFormatSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'File Format',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        _FormatOptionCard(
          title: 'Original Files',
          subtitle: 'Keep the original document format and quality.',
          selected: _format == ExportFileFormat.original,
          onTap: () => setState(() => _format = ExportFileFormat.original),
        ),
        const SizedBox(height: 10),
        _FormatOptionCard(
          title: 'ZIP Archive',
          subtitle: 'Combine selected documents into one convenient file.',
          selected: _format == ExportFileFormat.zip,
          onTap: () => setState(() => _format = ExportFileFormat.zip),
        ),
        if (_format == ExportFileFormat.zip) ...[
          const SizedBox(height: 6),
          Text(
            'Archive size may differ from the original document size.',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
        ],
      ],
    );
  }

  Widget _buildAdditionalInfoSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Additional Information',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Include record summary',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Include record title, category, date, and selected document info.',
                      style: TextStyle(fontSize: 12, color: muted, height: 1.3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AppSwitch(
                value: _includeRecordSummary,
                onChanged: (v) => setState(() => _includeRecordSummary = v),
              ),
            ],
          ),
        ),
        if (_includeRecordSummary) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                _SummaryCheckboxRow(
                  label: 'Healthcare provider information',
                  value: _includeProviderInfo,
                  onChanged: (v) => setState(() => _includeProviderInfo = v),
                ),
                _SummaryCheckboxRow(
                  label: 'Personal notes',
                  value: _includePersonalNotes,
                  onChanged: (v) => setState(() => _includePersonalNotes = v),
                ),
                _SummaryCheckboxRow(
                  label: 'Tags',
                  value: _includeTags,
                  onChanged: (v) => setState(() => _includeTags = v),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFileNameSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final border = _filenameError != null
        ? const Color(0xFFEF4444)
        : (isDark ? AppColors.darkBorder : AppColors.border);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'File Name',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: border,
              width: _filenameError != null ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _filenameController,
                  onChanged: _validateFilename,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    hintText: 'Enter export file name',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text(
                  '.zip',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_filenameError != null) ...[
          const SizedBox(height: 6),
          Text(
            _filenameError!,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? const Color(0xFFFCA5A5)
                  : const Color(0xFFDC2626),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStageView(BuildContext context, MedicalRecord record) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final docs = _selectedDocuments;
    final totalStr = _formatSize(_selectedTotalMb);
    final zipName = '${_filenameController.text.trim()}.zip';

    return switch (_stage) {
      _ShareDownloadStage.preparing => _ProgressStageCard(
          icon: LucideIcons.refreshCw,
          title: 'Preparing your documents',
          subtitle: 'Please wait while your selected files are prepared.',
          progress: _progress,
          checklist: [
            ('Verifying access', _prepareStep >= 0),
            ('Downloading documents', _prepareStep >= 1),
            ('Preparing files for sharing', _prepareStep >= 2),
          ],
          onCancel: _handleCancelPreparation,
        ),
      _ShareDownloadStage.downloading => _ProgressStageCard(
          icon: LucideIcons.download,
          title:
              'Downloading document $_activeDocIndex of ${docs.isEmpty ? 1 : docs.length}',
          subtitle:
              '${_formatSize(_selectedTotalMb * _progress)} of $totalStr',
          progress: _progress,
          onCancel: _handleCancelPreparation,
        ),
      _ShareDownloadStage.creatingZip => _ProgressStageCard(
          icon: LucideIcons.folderUp,
          title: 'Creating your document archive',
          subtitle:
              'Your selected files are being packaged without changing their original contents.',
          progress: _progress,
          onCancel: _handleCancelPreparation,
        ),
      _ShareDownloadStage.retryingFailed => _ProgressStageCard(
          icon: LucideIcons.refreshCw,
          title:
              'Retrying ${docs.isNotEmpty ? docs.last.name : 'failed document'}',
          subtitle:
              '${_formatSize((docs.isNotEmpty ? docs.last.sizeMb : 0.8) * _progress)} of ${docs.isNotEmpty ? docs.last.sizeLabel : '850 KB'}',
          progress: _progress,
          onCancel: _handleCancelPreparation,
        ),
      _ShareDownloadStage.exportReady => _CenteredStatusCard(
          icon: LucideIcons.circleCheck,
          iconBg: isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
          iconColor: accent,
          title: 'Your export is ready',
          subtitle: 'Temporary archive available for this session.',
          summaryRows: [
            (zipName, ''),
            (
              'Documents',
              '${docs.length} ${docs.length == 1 ? 'file' : 'files'}',
            ),
            ('Archive size', _archiveEstimatedSize(_selectedTotalMb)),
            (
              'Record summary',
              _includeRecordSummary ? 'Included' : 'Not Included',
            ),
          ],
          primaryLabel: 'Share Export',
          onPrimary: () => _openNativeShareSheet(docs, totalStr),
          secondaryLabel: 'Save to Device',
          onSecondary: () => _saveExportReadyToDevice(docs),
        ),
      _ShareDownloadStage.downloadComplete => _CenteredStatusCard(
          icon: LucideIcons.circleCheck,
          iconBg: isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
          iconColor: accent,
          title: 'Download complete',
          subtitle:
              'Your selected documents have been saved to your chosen location.',
          summaryRows: [
            (
              'Files saved',
              '${docs.length} ${docs.length == 1 ? 'file' : 'files'} ($totalStr)',
            ),
            ('Destination', _selectedSaveLocation),
          ],
          primaryLabel: 'Done',
          onPrimary: () => context.pop(),
        ),
      _ShareDownloadStage.partialFailure => _PartialFailureStageCard(
          documents: docs,
          failedIds: _failedDocIds,
          onRetry: _retryFailedDocuments,
          onCancel: () => setState(() => _stage = _ShareDownloadStage.configure),
        ),
      _ShareDownloadStage.exportFailure => _CenteredStatusCard(
          icon: LucideIcons.triangleAlert,
          iconBg: isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
          iconColor: const Color(0xFFDC2626),
          title: "Couldn't prepare your documents",
          subtitle:
              'Your medical records have not been changed. Please try again.',
          primaryLabel: 'Try Again',
          onPrimary: _handlePrimaryAction,
          secondaryLabel: 'Cancel',
          onSecondary: () =>
              setState(() => _stage = _ShareDownloadStage.configure),
        ),
      _ShareDownloadStage.insufficientStorage => _CenteredStatusCard(
          icon: LucideIcons.triangleAlert,
          iconBg: isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
          iconColor: const Color(0xFFDC2626),
          title: 'Not enough device storage',
          subtitle:
              'Free up some space on your device or select fewer documents.',
          primaryLabel: 'Change Selection',
          onPrimary: () =>
              setState(() => _stage = _ShareDownloadStage.configure),
          secondaryLabel: 'Try Again',
          onSecondary: _handlePrimaryAction,
        ),
      _ShareDownloadStage.expiredAccess => _CenteredStatusCard(
          icon: LucideIcons.triangleAlert,
          iconBg: isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
          iconColor: const Color(0xFFDC2626),
          title: 'This document is no longer available',
          subtitle:
              'Temporary document access expired and could not be restored.',
          primaryLabel: 'Back to Record',
          onPrimary: () => context.pop(),
        ),
      _ShareDownloadStage.recordChanged => _CenteredStatusCard(
          icon: LucideIcons.refreshCw,
          iconBg: isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
          iconColor: const Color(0xFFDC2626),
          title: 'Your medical record has changed',
          subtitle: 'Review the latest documents before continuing.',
          primaryLabel: 'Refresh Documents',
          onPrimary: () {
            ref.invalidate(recordDetailProvider(widget.recordId));
            setState(() {
              _initialized = false;
              _stage = _ShareDownloadStage.configure;
            });
          },
        ),
      _ShareDownloadStage.sessionExpired || _ShareDownloadStage.configure =>
        const SizedBox.shrink(),
    };
  }
}

class _ShareDownloadHeader extends StatelessWidget {
  const _ShareDownloadHeader({required this.onBack, required this.onClose});

  final VoidCallback onBack;
  final VoidCallback onClose;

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
          _CircleIconBtn(
            icon: Icons.arrow_back_rounded,
            surface: surface,
            border: border,
            color: textPrimary,
            onTap: onBack,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Share & Download',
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
                  'Your documents, wherever you need them',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _CircleIconBtn(
            icon: Icons.close_rounded,
            surface: surface,
            border: border,
            color: textPrimary,
            onTap: onClose,
          ),
        ],
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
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

class _RecordHeaderSummaryCard extends StatelessWidget {
  const _RecordHeaderSummaryCard({
    required this.record,
    required this.documentCount,
    required this.totalSizeLabel,
  });

  final MedicalRecord record;
  final int documentCount;
  final String totalSizeLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0D3530) : const Color(0xFFD3F3ED);
    final border =
        isDark ? const Color(0xFF1A5A52) : const Color(0xFFB5E9DF);
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final sub = isDark ? const Color(0xFFB7DDD7) : const Color(0xFF285751);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(LucideIcons.folder, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: sub,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$documentCount ${documentCount == 1 ? 'document' : 'documents'} • $totalSizeLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accent,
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

class _ModeSegmentedBar extends StatelessWidget {
  const _ModeSegmentedBar({
    required this.selectedMode,
    required this.onSelect,
  });

  final ShareDownloadMode selectedMode;
  final ValueChanged<ShareDownloadMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
      ),
      child: Row(
        children: ShareDownloadMode.values.map((mode) {
          final isSelected = mode == selectedMode;
          return Expanded(
            child: InkWell(
              onTap: () => onSelect(mode),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  mode.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : muted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ModeHelperCaption extends StatelessWidget {
  const _ModeHelperCaption({required this.mode});

  final ShareDownloadMode mode;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final text = switch (mode) {
      ShareDownloadMode.share =>
        'Prepare selected documents for native sharing.',
      ShareDownloadMode.download =>
        'Download selected documents to your chosen device location.',
      ShareDownloadMode.export =>
        'Prepare a ZIP archive containing selected original documents and optional record information.',
    };

    return Text(
      text,
      style: TextStyle(fontSize: 12.5, color: muted, height: 1.35),
    );
  }
}

class _SelectableDocumentCard extends StatelessWidget {
  const _SelectableDocumentCard({
    required this.file,
    required this.selected,
    required this.onToggle,
    required this.onPreview,
  });

  final UploadDraftFile file;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final bg = selected
        ? (isDark ? const Color(0xFF0E3530) : const Color(0xFFD5F5EE))
        : (isDark ? AppColors.darkSurface : Colors.white);
    final border = selected
        ? accent.withValues(alpha: 0.65)
        : (isDark ? AppColors.darkBorder : AppColors.border);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final isPdf = file.isPdf;
    final iconBg = isPdf
        ? (isDark ? const Color(0xFF3B1A21) : const Color(0xFFFEE2E2))
        : (isDark ? const Color(0xFF103731) : const Color(0xFFCCFBF1));
    final iconColor = isPdf ? const Color(0xFFE11D48) : accent;

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: selected ? 1.3 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: selected ? accent : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: selected ? accent : muted.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isPdf ? LucideIcons.fileText : LucideIcons.image,
                size: 18,
                color: iconColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${file.extensionLabel} • ${file.sizeLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onPreview,
              icon: Icon(LucideIcons.eye, size: 18, color: muted),
              tooltip: 'Preview Document',
            ),
          ],
        ),
      ),
    );
  }
}

class _FormatOptionCard extends StatelessWidget {
  const _FormatOptionCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final bg = selected
        ? (isDark ? const Color(0xFF0E3530) : const Color(0xFFD5F5EE))
        : (isDark ? AppColors.darkSurface : Colors.white);
    final border = selected
        ? accent.withValues(alpha: 0.65)
        : (isDark ? AppColors.darkBorder : AppColors.border);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: selected ? 1.3 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? accent : muted.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: muted, height: 1.3),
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

class _SummaryCheckboxRow extends StatelessWidget {
  const _SummaryCheckboxRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: value ? accent : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: value ? accent : muted.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: value
                  ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportSummaryCard extends StatelessWidget {
  const _ExportSummaryCard({
    required this.selectedCount,
    required this.rawSizeLabel,
    required this.format,
    required this.summaryIncluded,
  });

  final int selectedCount;
  final String rawSizeLabel;
  final ExportFileFormat format;
  final bool summaryIncluded;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final rows = [
      ('Documents selected', '$selectedCount'),
      ('Original file size', rawSizeLabel),
      (
        'Export format',
        format == ExportFileFormat.original ? 'Original Files' : 'ZIP Archive',
      ),
      ('Record summary', summaryIncluded ? 'Included' : 'Not Included'),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        children: List.generate(rows.length, (idx) {
          final row = rows[idx];
          return Padding(
            padding: EdgeInsets.only(bottom: idx == rows.length - 1 ? 0 : 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    row.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _ControlPrivacyCard extends StatelessWidget {
  const _ControlPrivacyCard();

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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.shieldCheck, size: 17, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "You're in control of your documents",
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Only the documents and information you select will be included. Once a file is shared or saved outside Healora, other applications or recipients may retain a copy.',
                  style: TextStyle(fontSize: 12, color: muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareHandoffBanner extends StatelessWidget {
  const _ShareHandoffBanner({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1D2B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.circleCheck,
            size: 18,
            color: AppColors.secondary,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Documents handed off for sharing',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            child: const Icon(Icons.close_rounded, size: 16, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _ShareDownloadBottomBar extends StatelessWidget {
  const _ShareDownloadBottomBar({
    required this.mode,
    required this.selectedCount,
    required this.selectedSizeLabel,
    required this.isOffline,
    required this.canSubmit,
    required this.onCancel,
    required this.onSubmit,
  });

  final ShareDownloadMode mode;
  final int selectedCount;
  final String selectedSizeLabel;
  final bool isOffline;
  final bool canSubmit;
  final VoidCallback onCancel;
  final VoidCallback onSubmit;

  String get _ctaLabel {
    final unit = selectedCount == 1 ? 'Document' : 'Documents';
    return switch (mode) {
      ShareDownloadMode.share => 'Share $selectedCount $unit',
      ShareDownloadMode.download => 'Download $selectedCount $unit',
      ShareDownloadMode.export => 'Create Export',
    };
  }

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
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  isOffline
                      ? "You're offline. Connect to the internet to prepare files."
                      : '$selectedCount ${selectedCount == 1 ? 'document' : 'documents'} • $selectedSizeLabel',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isOffline
                        ? (isDark
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFB45309))
                        : muted,
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: onCancel,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          side: BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        key: const Key('shareDownloadPrimaryButton'),
                        onPressed: canSubmit ? onSubmit : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: isDark
                              ? const Color(0xFF1F3837)
                              : const Color(0xFF9AC9C3),
                          disabledForegroundColor: Colors.white70,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _ctaLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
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

class _ProgressStageCard extends StatelessWidget {
  const _ProgressStageCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.progress,
    this.checklist = const [],
    required this.onCancel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final double progress;
  final List<(String, bool)> checklist;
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

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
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
                        ? const Color(0xFF0E3832)
                        : const Color(0xFFD5F5EE),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor:
                        isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                    color: accent,
                  ),
                ),
                if (checklist.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  ...checklist.map(
                    (step) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            step.$2
                                ? LucideIcons.circleCheck
                                : Icons.radio_button_unchecked_rounded,
                            size: 15,
                            color: step.$2 ? accent : muted,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            step.$1,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: step.$2
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: step.$2 ? textPrimary : muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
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

class _PartialFailureStageCard extends StatelessWidget {
  const _PartialFailureStageCard({
    required this.documents,
    required this.failedIds,
    required this.onRetry,
    required this.onCancel,
  });

  final List<UploadDraftFile> documents;
  final Set<String> failedIds;
  final VoidCallback onRetry;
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

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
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
                  "Some documents couldn't be downloaded",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Retry the failed files or cancel without creating an incomplete bundle.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
                ),
                const SizedBox(height: 14),
                ...documents.map((doc) {
                  final failed = failedIds.contains(doc.id);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: failed ? const Color(0xFFEF4444) : border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            doc.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          failed ? 'Failed' : 'Prepared',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color:
                                failed ? const Color(0xFFDC2626) : accent,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Retry Failed Files',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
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

class _CenteredStatusCard extends StatelessWidget {
  const _CenteredStatusCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.summaryRows = const [],
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final List<(String, String)> summaryRows;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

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
          constraints: const BoxConstraints(maxWidth: 420),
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
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
                ),
                if (summaryRows.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkBackground
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: List.generate(summaryRows.length, (i) {
                        final row = summaryRows[i];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: i == summaryRows.length - 1 ? 0 : 6,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  row.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: row.$2.isEmpty
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color:
                                        row.$2.isEmpty ? textPrimary : muted,
                                  ),
                                ),
                              ),
                              if (row.$2.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  row.$2,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: onPrimary,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      primaryLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                if (secondaryLabel != null && onSecondary != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      onPressed: onSecondary,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        secondaryLabel!,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
