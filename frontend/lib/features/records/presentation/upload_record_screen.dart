import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/preview_documents_helpers.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

class UploadRecordScreen extends ConsumerStatefulWidget {
  const UploadRecordScreen({
    super.key,
    this.initialSource = 'device',
    this.initialCategory,
  });

  final String initialSource;
  final RecordCategory? initialCategory;

  @override
  ConsumerState<UploadRecordScreen> createState() => _UploadRecordScreenState();
}

enum _SavePhase {
  review,
  preparing,
  uploading,
  paused,
  resuming,
  waitingConnection,
  transferred,
  verifying,
  finalizing,
  failed,
  cancelling,
  signInRequired,
}

class _UploadRecordScreenState extends ConsumerState<UploadRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  final _facilityController = TextEditingController();
  final _specialtyController = TextEditingController();
  final _notesController = TextEditingController();
  final _tagInputController = TextEditingController();

  int _step = 1; // 1: Documents, 2: Information, 3: Review/Save, 4: Complete
  _SavePhase _savePhase = _SavePhase.review;
  final List<UploadDraftFile> _files = [];
  bool _cameraDenied = false;
  int _previewDocIndex = 0;
  int _previewPage = 1;
  bool _previewZoomed = false;
  bool _previewLoading = false;

  bool _attachmentsExpanded = false;
  bool _reviewSummaryExpanded = false;
  bool _step2ValidationAttempted = false;
  bool _preparingUpload = false;
  String? _tagError;
  String? _dateError;

  late RecordCategory _category;
  DateTime _recordedDate = DateTime.now();
  final List<String> _tags = [];

  double _uploadProgress = 0.0;
  bool _uploadPaused = false;
  bool _uploadCancelled = false;
  String? _networkNotice;
  DateTime? _savedAt;
  MedicalRecord? _uploadedRecord;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory ?? RecordCategory.labResult;
    if (widget.initialSource == 'camera') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleTakePhoto();
      });
    } else if (widget.initialSource == 'gallery') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handlePhotoGallery();
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    _facilityController.dispose();
    _specialtyController.dispose();
    _notesController.dispose();
    _tagInputController.dispose();
    super.dispose();
  }

  bool get _hasDraftChanges =>
      _files.isNotEmpty ||
      _titleController.text.trim().isNotEmpty ||
      _providerController.text.trim().isNotEmpty ||
      _facilityController.text.trim().isNotEmpty ||
      _specialtyController.text.trim().isNotEmpty ||
      _notesController.text.trim().isNotEmpty;

  bool get _hasInvalidFile => _files.any((f) => f.hasValidationError);
  bool get _canContinueFromStep1 => _files.isNotEmpty && !_hasInvalidFile;
  double get _totalSizeMb =>
      _files.fold<double>(0.0, (sum, f) => sum + f.sizeMb);

  void _addDraftFiles(List<UploadDraftFile> incoming) {
    setState(() {
      for (final item in incoming) {
        if (_files.length >= 5) break;
        final validated = validateDraftFile(item, existing: _files);
        _files.add(validated);
      }
      if (_titleController.text.trim().isEmpty && _files.isNotEmpty) {
        final first = _files.first;
        if (!first.hasValidationError) {
          _titleController.text =
              _category == RecordCategory.prescription
                  ? 'General Consultation Prescription'
                  : 'Annual Blood Panel';
        }
      }
    });
  }

  Future<void> _openSourceSheet({
    required bool isAddMore,
    AddDocumentsStartMode startMode = AddDocumentsStartMode.selector,
  }) async {
    final isOffline = ref.read(dashboardOfflineProvider);
    final result = await showAddDocumentsSheet(
      context,
      existingFiles: _files,
      isOffline: isOffline,
      isCameraDenied: _cameraDenied,
      startMode: startMode,
    );
    if (!mounted || result == null) return;
    setState(() => _cameraDenied = result.cameraDenied);
    if (result.signInRequested) {
      context.go('/welcome');
      return;
    }
    if (result.acceptedFiles.isNotEmpty) {
      _addDraftFiles(result.acceptedFiles);
    }
  }

  Future<void> _handleBrowseFiles() => _openSourceSheet(
        isAddMore: _files.isNotEmpty,
        startMode: AddDocumentsStartMode.files,
      );

  Future<void> _handleTakePhoto() => _openSourceSheet(
        isAddMore: _files.isNotEmpty,
        startMode: AddDocumentsStartMode.camera,
      );

  Future<void> _handlePhotoGallery() => _openSourceSheet(
        isAddMore: _files.isNotEmpty,
        startMode: AddDocumentsStartMode.gallery,
      );

  Future<void> _removeFileAt(int index) async {
    final target = _files[index];
    if (!target.hasValidationError) {
      final confirmed = await showRemoveDocumentConfirmSheet(
        context,
        fileName: target.name,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() {
      _files.removeAt(index);
      if (_previewDocIndex >= _files.length) {
        _previewDocIndex = (_files.length - 1).clamp(0, 4);
      }
      _previewPage = 1;
      _previewZoomed = false;
    });
  }

  Future<void> _openAddMoreQuickFlow() async {
    if (_files.length >= 5) {
      await _openSourceSheet(isAddMore: true);
      return;
    }
    final mode = await showAddMoreQuickSheet(
      context,
      remainingSlots: (5 - _files.length).clamp(0, 5),
    );
    if (!mounted || mode == null) return;
    await _openSourceSheet(isAddMore: true, startMode: mode);
  }

  Future<void> _openManageAttachmentsFlow() async {
    final updated = await showManageAttachmentsSheet(context, files: _files);
    if (updated != null && mounted) {
      setState(() {
        _files
          ..clear()
          ..addAll(updated);
        _previewDocIndex = _files.isEmpty
            ? 0
            : _previewDocIndex.clamp(0, _files.length - 1);
        _previewPage = 1;
        _previewZoomed = false;
      });
    }
  }

  Future<void> _renameActivePreviewFile() async {
    if (_files.isEmpty) return;
    final idx = _previewDocIndex.clamp(0, _files.length - 1);
    final newName = await showRenameDocumentSheet(
      context,
      file: _files[idx],
      siblingFiles: _files,
    );
    if (newName != null && mounted) {
      setState(() {
        _files[idx] = validateDraftFile(
          _files[idx].copyWith(name: newName),
          existing: [
            for (var i = 0; i < _files.length; i++)
              if (i != idx) _files[i],
          ],
        );
      });
    }
  }

  Future<void> _rotateActivePreviewFile() async {
    if (_files.isEmpty) return;
    final idx = _previewDocIndex.clamp(0, _files.length - 1);
    final updatedTurns = await showRotateDocumentEditor(
      context,
      file: _files[idx],
    );
    if (updatedTurns != null && mounted) {
      setState(() {
        _files[idx] = _files[idx].copyWith(rotationTurns: updatedTurns);
      });
    }
  }

  Future<void> _cropActivePreviewFile() async {
    if (_files.isEmpty) return;
    final idx = _previewDocIndex.clamp(0, _files.length - 1);
    final updatedCrop = await showCropDocumentEditor(
      context,
      file: _files[idx],
    );
    if (updatedCrop != null && mounted) {
      setState(() {
        _files[idx] = _files[idx].copyWith(cropAspect: updatedCrop);
      });
    }
  }

  Future<void> _openFullScreenPreview() async {
    if (_files.isEmpty) return;
    final idx = _previewDocIndex.clamp(0, _files.length - 1);
    final updatedTurns = await showFullScreenDocumentPreview(
      context,
      file: _files[idx],
      initialPage: _previewPage,
    );
    if (updatedTurns != null && mounted) {
      setState(() {
        _files[idx] = _files[idx].copyWith(rotationTurns: updatedTurns);
      });
    }
  }

  Future<void> _startSave({
    bool isRetry = false,
    int? singleRetryIndex,
  }) async {
    final banner = ref.read(recordUploadBannerProvider.notifier);
    final docTitle = _titleController.text.trim().isEmpty
        ? 'Medical Record'
        : _titleController.text.trim();

    if (ref.read(dashboardOfflineProvider)) {
      setState(() {
        _savePhase = _SavePhase.waitingConnection;
        _networkNotice = null;
      });
      return;
    }

    setState(() {
      _uploadCancelled = false;
      _uploadPaused = false;
      _networkNotice = isRetry ? 'Connection restored' : null;
      _savePhase = isRetry ? _SavePhase.resuming : _SavePhase.preparing;
      if (!isRetry) {
        _uploadProgress = 0.0;
        for (int i = 0; i < _files.length; i++) {
          _files[i] = _files[i].copyWith(
            state: UploadFileState.ready,
            progress: 0.0,
            clearError: true,
          );
        }
      } else {
        for (int i = 0; i < _files.length; i++) {
          if (singleRetryIndex == null || i == singleRetryIndex) {
            if (_files[i].state == UploadFileState.failed) {
              _files[i] = _files[i].copyWith(
                state: UploadFileState.ready,
                progress: 0.0,
                clearError: true,
              );
            }
          }
        }
      }
    });

    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (!mounted || _uploadCancelled || _uploadPaused) return;

    setState(() => _savePhase = _SavePhase.uploading);

    final totalCount = _files.isEmpty ? 1 : _files.length;
    for (int i = 0; i < _files.length; i++) {
      if (_uploadCancelled) return;
      if (singleRetryIndex != null && i != singleRetryIndex &&
          _files[i].state == UploadFileState.uploaded) {
        continue;
      }
      if (_files[i].state == UploadFileState.uploaded) {
        continue;
      }

      if (ref.read(dashboardOfflineProvider)) {
        if (!mounted) return;
        setState(() => _savePhase = _SavePhase.waitingConnection);
        return;
      }

      while (_uploadPaused) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        if (!mounted || _uploadCancelled) return;
      }

      for (final stepPct in const [0.35, 0.72, 1.0]) {
        if (!mounted || _uploadCancelled) return;
        while (_uploadPaused) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          if (!mounted || _uploadCancelled) return;
        }
        setState(() {
          _files[i] = _files[i].copyWith(
            state: stepPct >= 1.0
                ? UploadFileState.uploaded
                : UploadFileState.uploading,
            progress: stepPct,
          );
          final overall =
              _files.fold<double>(0.0, (sum, f) => sum + f.progress) /
                  totalCount;
          _uploadProgress = overall.clamp(0.0, 1.0);
        });
        banner.setUploading(
          title: docTitle,
          progress: _uploadProgress,
          sizeSummary:
              '${_files.length} files • ${_totalSizeMb.toStringAsFixed(1)} MB',
        );
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    }

    if (!mounted || _uploadCancelled) return;

    setState(() {
      _savePhase = _SavePhase.transferred;
      _uploadProgress = 1.0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted || _uploadCancelled) return;

    setState(() => _savePhase = _SavePhase.verifying);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted || _uploadCancelled) return;

    setState(() => _savePhase = _SavePhase.finalizing);

    try {
      final notesText = _notesController.text.trim();
      final specialtyText = _specialtyController.text.trim();
      final specPrefix =
          specialtyText.isEmpty ? '' : '[$specialtyText] ';
      final tagSuffix = _tags.isEmpty ? '' : ' • Tags: ${_tags.join(', ')}';
      final finalSummary = (notesText.length >= 5
              ? '$specPrefix$notesText$tagSuffix'
              : '${specPrefix}Uploaded ${_files.map((f) => f.name).join(', ')}$tagSuffix')
          .trim();

      final created = await ref.read(recordsControllerProvider.notifier).addRecord(
            title: docTitle.length < 3 ? '$docTitle Record' : docTitle,
            category: _category,
            providerName: _providerController.text.trim().isEmpty
                ? 'Self Uploaded'
                : _providerController.text.trim(),
            facilityName: _facilityController.text.trim().isEmpty
                ? 'Patient Uploaded'
                : _facilityController.text.trim(),
            recordedDate: _recordedDate,
            summary: finalSummary,
            attachmentLabel: _files.isNotEmpty ? _files.first.name : null,
          );
      banner.dismiss();
      if (!mounted) return;
      setState(() {
        _uploadedRecord = created;
        _savedAt = DateTime.now();
        _uploadProgress = 1.0;
        _step = 4;
      });
    } on AppException catch (e) {
      if (e.type == AppErrorType.unauthorized && mounted) {
        banner.dismiss();
        setState(() => _savePhase = _SavePhase.signInRequired);
        return;
      }
      banner.setFailed(title: docTitle, errorMessage: e.message);
      if (!mounted) return;
      setState(() {
        _savePhase = _SavePhase.failed;
        if (_files.isNotEmpty) {
          _files[_files.length - 1] = _files.last.copyWith(
            state: UploadFileState.failed,
            errorMessage: "Upload couldn't be completed.",
          );
        }
      });
    }
  }

  void _pauseUpload() {
    setState(() {
      _uploadPaused = true;
      _savePhase = _SavePhase.paused;
    });
  }

  void _resumeUpload() {
    setState(() {
      _uploadPaused = false;
      _savePhase = _SavePhase.resuming;
    });
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted && !_uploadCancelled && !_uploadPaused) {
        setState(() => _savePhase = _SavePhase.uploading);
      }
    });
  }

  Future<void> _promptCancelUpload() async {
    final wasPaused = _uploadPaused;
    setState(() => _uploadPaused = true);
    final cancelConfirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(sheetCtx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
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
                    LucideIcons.triangleAlert,
                    color: AppColors.error,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Cancel this upload?',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your medical record has not been saved. Uploaded temporary files will be released on cancellation. Your original documents will not be deleted.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.error,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(true),
                    child: const Text('Cancel Upload'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: borderColor),
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                    child: const Text('Continue Uploading'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) return;
    if (cancelConfirmed == true) {
      ref.read(recordUploadBannerProvider.notifier).dismiss();
      setState(() {
        _uploadCancelled = true;
        _uploadPaused = false;
        _savePhase = _SavePhase.cancelling;
      });
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (!mounted) return;
      setState(() {
        _savePhase = _SavePhase.review;
        _step = 2;
      });
    } else if (!wasPaused) {
      setState(() {
        _uploadPaused = false;
        if (_savePhase == _SavePhase.paused) {
          _savePhase = _SavePhase.uploading;
        }
      });
    }
  }

  Future<void> _handleClose() async {
    if (_step == 4 || !_hasDraftChanges) {
      _exitFlow();
      return;
    }
    final discard = await showDiscardDraftConfirmSheet(context);
    if (discard && mounted) {
      _exitFlow();
    }
  }

  void _exitFlow() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/records');
    }
  }

  void _goBack() {
    if (_step == 3 && _savePhase != _SavePhase.review) return;
    if (_step > 1 && _step < 4) {
      setState(() => _step -= 1);
      return;
    }
    _handleClose();
  }

  void _resetForAnother() {
    setState(() {
      _step = 1;
      _savePhase = _SavePhase.review;
      _files.clear();
      _titleController.clear();
      _providerController.clear();
      _facilityController.clear();
      _specialtyController.clear();
      _notesController.clear();
      _tagInputController.clear();
      _tags.clear();
      _recordedDate = DateTime.now();
      _uploadedRecord = null;
      _savedAt = null;
      _uploadProgress = 0.0;
      _cameraDenied = false;
      _attachmentsExpanded = false;
      _reviewSummaryExpanded = false;
      _step2ValidationAttempted = false;
      _preparingUpload = false;
      _tagError = null;
      _dateError = null;
    });
  }

  void _submitInlineTag([String? rawInput]) {
    final clean = (rawInput ?? _tagInputController.text).trim();
    if (clean.isEmpty) return;
    if (_tags.length >= 10) {
      setState(() => _tagError = 'Maximum 10 tags allowed.');
      return;
    }
    if (_tags.any((t) => t.toLowerCase() == clean.toLowerCase())) {
      setState(() => _tagError = 'This tag has already been added.');
      return;
    }
    setState(() {
      _tags.add(clean);
      _tagInputController.clear();
      _tagError = null;
    });
  }

  Future<void> _submitStep2AndUpload() async {
    setState(() => _step2ValidationAttempted = true);
    final validTitle = _formKey.currentState?.validate() ?? false;
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final normalizedRec =
        DateTime(_recordedDate.year, _recordedDate.month, _recordedDate.day);
    final isFuture = normalizedRec.isAfter(normalizedToday);
    if (isFuture) {
      setState(() => _dateError = 'Record date cannot be in the future.');
    }
    if (!validTitle || isFuture || _hasInvalidFile) {
      return;
    }

    setState(() => _preparingUpload = true);
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (!mounted) return;
    setState(() {
      _preparingUpload = false;
      _savePhase = _SavePhase.review;
      _step = 3;
    });
    await _startSave();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final textTheme = Theme.of(context).textTheme;

    final isPreviewing = _step == 1 && _files.isNotEmpty;
    final isStep2Info = _step == 2;
    final isStep3Upload = _step == 3 && _savePhase != _SavePhase.review;
    final headerTitle = switch (_step) {
      1 => isPreviewing ? 'Preview Documents' : 'Add Medical Record',
      2 => 'Record Information',
      3 => isStep3Upload ? 'Uploading Record' : 'Add Medical Record',
      4 => 'Upload Complete',
      _ => 'Add Medical Record',
    };

    return PopScope(
      canPop: _step == 4 || (!_hasDraftChanges && _step == 1),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isTablet = constraints.maxWidth >= 768;
              final hPadding = isTablet ? 28.0 : 20.0;

              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPadding, 10, hPadding, 8),
                    child: Row(
                      children: [
                        if (_step == 4)
                          const SizedBox(width: 38)
                        else
                          InkWell(
                            key: const Key('bookingBackButton'),
                            onTap: _goBack,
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
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                headerTitle,
                                textAlign: TextAlign.center,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (isPreviewing || isStep2Info || isStep3Upload)
                                Text(
                                  isPreviewing
                                      ? 'Review before uploading'
                                      : isStep2Info
                                          ? 'Add details to your documents'
                                          : 'Saving your medical documents',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (isPreviewing || isStep2Info || isStep3Upload)
                          PopupMenuButton<String>(
                            tooltip: 'Options',
                            onSelected: (choice) {
                              switch (choice) {
                                case 'manage':
                                  _openManageAttachmentsFlow();
                                case 'review':
                                  setState(() => _step = 1);
                                case 'pause':
                                  _uploadPaused ? _resumeUpload() : _pauseUpload();
                                case 'cancel_upload':
                                  _promptCancelUpload();
                                case 'discard':
                                  _handleClose();
                              }
                            },
                            itemBuilder: (_) => [
                              if (isPreviewing)
                                const PopupMenuItem(
                                  value: 'manage',
                                  child: Text('Manage Attachments'),
                                ),
                              if (isStep2Info)
                                const PopupMenuItem(
                                  value: 'review',
                                  child: Text('Review Documents'),
                                ),
                              if (isStep3Upload) ...[
                                PopupMenuItem(
                                  value: 'pause',
                                  child: Text(
                                    _uploadPaused ? 'Resume Upload' : 'Pause Upload',
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'cancel_upload',
                                  child: Text('Cancel Upload'),
                                ),
                              ] else
                                const PopupMenuItem(
                                  value: 'discard',
                                  child: Text('Discard Draft'),
                                ),
                            ],
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: const Icon(
                                Icons.more_vert_rounded,
                                size: 18,
                              ),
                            ),
                          )
                        else
                          InkWell(
                            onTap: _handleClose,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _UploadStepperBar(
                    currentStep: _step,
                    hPadding: hPadding,
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isTablet ? 920 : 540,
                        ),
                        child: switch (_step) {
                          1 => _buildStep1Documents(context, isTablet: isTablet),
                          2 => _buildStep2Information(context, isTablet: isTablet),
                          3 => _buildStep3ReviewOrSave(context, isTablet: isTablet),
                          4 => _buildStep4Complete(context, isTablet: isTablet),
                          _ => const SizedBox.shrink(),
                        },
                      ),
                    ),
                  ),
                  if (_step < 4) _buildBottomBar(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Documents(
    BuildContext context, {
    required bool isTablet,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final largeScale = MediaQuery.textScalerOf(context).scale(1.0) >= 1.25;
    if (_files.isNotEmpty) {
      return _buildPreviewDocumentsWorkspace(
        context,
        isTablet: isTablet,
      );
    }

    final infoBanner = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.folderPlus,
              color: primaryColor,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keep your health records together.',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Upload your medical documents and access them whenever you need them.',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final dropzone = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2B29) : const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.45),
          width: 1.4,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.cloudUpload,
              color: primaryColor,
              size: 23,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Upload Medical Documents',
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            'Choose files from your device',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
              minimumSize: const Size(170, 42),
            ),
            onPressed: () => _openSourceSheet(isAddMore: false),
            icon: const Icon(LucideIcons.folderUp, size: 17),
            label: const Text('Browse Files'),
          ),
          const SizedBox(height: 10),
          Text(
            'PDF, JPG, JPEG, PNG or WEBP\nUp to 10 MB per file',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );

    final otherWaysSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Other ways to add documents',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (largeScale)
          Column(
            children: [
              _SourceTileCard(
                icon: LucideIcons.camera,
                iconBg:
                    isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
                iconColor: primaryColor,
                title: 'Take a Photo',
                subtitle: 'Capture a medical document.',
                onTap: _handleTakePhoto,
              ),
              const SizedBox(height: 10),
              _SourceTileCard(
                icon: LucideIcons.image,
                iconBg:
                    isDark ? const Color(0xFF13263E) : const Color(0xFFDBEAFE),
                iconColor:
                    isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
                title: 'Photo Gallery',
                subtitle: 'Select existing images.',
                onTap: _handlePhotoGallery,
              ),
            ],
          )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SourceTileCard(
                    icon: LucideIcons.camera,
                    iconBg: isDark
                        ? const Color(0xFF103132)
                        : const Color(0xFFCCFBF1),
                    iconColor: primaryColor,
                    title: 'Take a Photo',
                    subtitle: 'Capture a medical document.',
                    onTap: _handleTakePhoto,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SourceTileCard(
                    icon: LucideIcons.image,
                    iconBg: isDark
                        ? const Color(0xFF13263E)
                        : const Color(0xFFDBEAFE),
                    iconColor: isDark
                        ? const Color(0xFF60A5FA)
                        : const Color(0xFF2563EB),
                    title: 'Photo Gallery',
                    subtitle: 'Select existing images.',
                    onTap: _handlePhotoGallery,
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    final whatCanUploadSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'What can you upload?',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in browseDocumentCategories)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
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
                      recordCategoryVisual(cat, isDark: isDark).icon,
                      size: 14,
                      color: recordCategoryVisual(cat, isDark: isDark).accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      cat.label,
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );

    final selectedDocumentsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Selected Documents',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${_files.length} of 5 files • ${_totalSizeMb.toStringAsFixed(1)} MB',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: () => _openSourceSheet(isAddMore: true),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add More'),
            ),
          ],
        ),
        if (_files.length >= 5) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF31240C) : AppColors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: AppColors.warningText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Maximum of 5 attachments per record reached. Remove a file to add another.',
                    style: textTheme.bodySmall?.copyWith(
                      color: isDark
                          ? const Color(0xFFFDE68A)
                          : AppColors.warningText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        for (int i = 0; i < _files.length; i++)
          _SelectedDraftFileCard(
            file: _files[i],
            onPreview: () => showAttachmentPreviewModal(context, _files[i]),
            onRemove: () => _removeFileAt(i),
          ),
      ],
    );

    final privacyNoteCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldCheck, size: 18, color: primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your documents stay private.',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Medical records are intended for your account only. You control the documents you add. Use sample documents only.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isTablet) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
        children: [
          if (_cameraDenied) ...[
            _CameraDeniedBanner(onRetry: _handleTakePhoto),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBanner,
                    const SizedBox(height: 14),
                    dropzone,
                    const SizedBox(height: 18),
                    otherWaysSection,
                  ],
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_files.isNotEmpty) ...[
                      selectedDocumentsSection,
                      const SizedBox(height: 16),
                    ],
                    whatCanUploadSection,
                    const SizedBox(height: 16),
                    privacyNoteCard,
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        if (_cameraDenied) ...[
          _CameraDeniedBanner(onRetry: _handleTakePhoto),
          const SizedBox(height: 12),
        ],
        infoBanner,
        const SizedBox(height: 14),
        if (_files.isEmpty) ...[
          dropzone,
          const SizedBox(height: 18),
          otherWaysSection,
          const SizedBox(height: 18),
          whatCanUploadSection,
        ] else ...[
          selectedDocumentsSection,
          const SizedBox(height: 16),
          otherWaysSection,
        ],
        const SizedBox(height: 16),
        privacyNoteCard,
      ],
    );
  }

  Widget _buildPreviewDocumentsWorkspace(
    BuildContext context, {
    required bool isTablet,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = ref.watch(dashboardOfflineProvider);

    final safeIdx = _previewDocIndex.clamp(0, _files.length - 1);
    final activeFile = _files[safeIdx];
    final safePage = _previewPage.clamp(1, activeFile.pageCount);
    final remainingSlots = (5 - _files.length).clamp(0, 5);

    final summaryCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6FAF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_files.length} document${_files.length == 1 ? '' : 's'} added',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFF99F6E4)
                        : const Color(0xFF0F5149),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  remainingSlots == 0
                      ? '${_totalSizeMb.toStringAsFixed(1)} MB total · Maximum 5 attachments reached'
                      : '${_totalSizeMb.toStringAsFixed(1)} MB total · $remainingSlots attachment slot${remainingSlots == 1 ? '' : 's'} available',
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: isDark
                        ? const Color(0xFFCCFBF1).withValues(alpha: 0.85)
                        : const Color(0xFF115E59),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: _openAddMoreQuickFlow,
            child: const Text('Add More'),
          ),
        ],
      ),
    );

    final canvasCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: activeFile.isPdf
                      ? (isDark
                          ? const Color(0xFF103132)
                          : const Color(0xFFCCFBF1))
                      : (isDark
                          ? const Color(0xFF13263E)
                          : const Color(0xFFDBEAFE)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  activeFile.extensionLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: activeFile.isPdf
                        ? primaryColor
                        : (isDark
                            ? const Color(0xFF60A5FA)
                            : const Color(0xFF2563EB)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  activeFile.isPasswordProtected
                      ? 'Encrypted PDF'
                      : activeFile.isPdf
                          ? 'Page $safePage of ${activeFile.pageCount}${_previewZoomed ? ' · 125%' : ''}'
                          : '${activeFile.dimensionsLabel}${_previewZoomed ? ' · 125%' : ''}',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Full screen preview',
                onPressed: _openFullScreenPreview,
                icon: const Icon(Icons.fullscreen_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_previewLoading)
            Container(
              height: 180,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F1B2D) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(strokeWidth: 2.5, color: primaryColor),
                  const SizedBox(height: 10),
                  Text(
                    'Preparing preview...',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            )
          else if (activeFile.isPasswordProtected)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F1B2D) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(
                    LucideIcons.lockKeyhole,
                    color: AppColors.error,
                    size: 28,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Password-protected document',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'This PDF cannot be previewed in the current version of Healora.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                          minimumSize: const Size(0, 34),
                        ),
                        onPressed: () => _openAddMoreQuickFlow(),
                        child: const Text('Choose Another File'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => _removeFileAt(safeIdx),
                        child: const Text('Remove'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else if (activeFile.previewFailed)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F1B2D) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.error,
                    size: 28,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Unable to preview document',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                          minimumSize: const Size(0, 34),
                        ),
                        onPressed: () => setState(() {
                          _files[safeIdx] =
                              activeFile.copyWith(previewFailed: false);
                        }),
                        child: const Text('Try Again'),
                      ),
                      OutlinedButton(
                        onPressed: _renameActivePreviewFile,
                        child: const Text('Rename Document'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            GestureDetector(
              onTap: () => setState(() => _previewZoomed = !_previewZoomed),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AnimatedScale(
                  scale: _previewZoomed ? 1.15 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  child: buildDocumentSimulatedPage(
                    file: activeFile,
                    page: safePage,
                    isDark: isDark,
                  ),
                ),
              ),
            ),
          if (activeFile.isPdf && activeFile.pageCount > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: safePage > 1
                      ? () => setState(() => _previewPage = safePage - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded, size: 19),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Page $safePage of ${activeFile.pageCount}',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: safePage < activeFile.pageCount
                      ? () => setState(() => _previewPage = safePage + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded, size: 19),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    final docPagerRow = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: safeIdx > 0
                ? () => setState(() {
                      _previewDocIndex = safeIdx - 1;
                      _previewPage = 1;
                      _previewZoomed = false;
                    })
                : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 18),
            label: const Text('Previous'),
          ),
          Text(
            'Document ${safeIdx + 1} of ${_files.length}',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: safeIdx < _files.length - 1
                ? () => setState(() {
                      _previewDocIndex = safeIdx + 1;
                      _previewPage = 1;
                      _previewZoomed = false;
                    })
                : null,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right_rounded, size: 18),
            label: const Text('Next'),
          ),
        ],
      ),
    );

    Widget actionButton({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: primaryColor),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final actionToolbar = Row(
      children: [
        if (!activeFile.isPdf) ...[
          actionButton(
            icon: LucideIcons.rotateCw,
            label: 'Rotate',
            onTap: _rotateActivePreviewFile,
          ),
          const SizedBox(width: 8),
          actionButton(
            icon: Icons.crop_rounded,
            label: 'Crop',
            onTap: _cropActivePreviewFile,
          ),
          const SizedBox(width: 8),
        ],
        actionButton(
          icon: Icons.edit_outlined,
          label: 'Rename',
          onTap: _renameActivePreviewFile,
        ),
        const SizedBox(width: 8),
        actionButton(
          icon: Icons.fullscreen_rounded,
          label: 'Full Screen',
          onTap: _openFullScreenPreview,
        ),
        const SizedBox(width: 8),
        if (activeFile.isPdf) ...[
          actionButton(
            icon: Icons.zoom_out_map_rounded,
            label: _previewZoomed ? 'Reset Zoom' : 'Zoom',
            onTap: () => setState(() => _previewZoomed = !_previewZoomed),
          ),
          const SizedBox(width: 8),
        ],
        actionButton(
          icon: Icons.more_horiz_rounded,
          label: 'More',
          onTap: _openManageAttachmentsFlow,
        ),
      ],
    );

    final thumbnailStrip = SizedBox(
      height: 62,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < _files.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => setState(() {
                  _previewDocIndex = i;
                  _previewPage = 1;
                  _previewZoomed = false;
                }),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 58,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: i == safeIdx
                        ? (isDark
                            ? const Color(0xFF103132)
                            : const Color(0xFFE6FAF5))
                        : surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: i == safeIdx
                          ? primaryColor
                          : (_files[i].hasValidationError
                              ? AppColors.error
                              : borderColor),
                      width: i == safeIdx ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${i + 1}',
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: i == safeIdx ? primaryColor : subtleText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _files[i].extensionLabel,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_files.length < 5)
            InkWell(
              onTap: _openAddMoreQuickFlow,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 58,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: primaryColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_rounded, size: 18, color: primaryColor),
                    Text(
                      'Add',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    final fileDetailCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeFile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  activeFile.isPdf
                      ? '${activeFile.extensionLabel} document · ${activeFile.sizeLabel} · ${activeFile.pageCount} page${activeFile.pageCount == 1 ? '' : 's'} · Source: ${activeFile.sourceLabel}'
                      : '${activeFile.extensionLabel} image · ${activeFile.sizeLabel} · ${activeFile.dimensionsLabel} · Source: ${activeFile.sourceLabel}',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                  ),
                ),
                if (activeFile.rotationTurns % 4 != 0 ||
                    activeFile.cropAspect != 'Original') ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (activeFile.rotationTurns % 4 != 0)
                        _miniBadge(
                          'Rotated ${(activeFile.rotationTurns % 4) * 90}°',
                          primaryColor,
                        ),
                      if (activeFile.cropAspect != 'Original')
                        _miniBadge(
                          'Crop: ${activeFile.cropAspect}',
                          primaryColor,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove attachment',
            onPressed: () => _removeFileAt(safeIdx),
            icon: Icon(LucideIcons.trash2, size: 18, color: subtleText),
          ),
        ],
      ),
    );

    final validationCard = _hasInvalidFile
        ? Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF35181C) : AppColors.errorBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.triangleAlert,
                  color: AppColors.error,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Some documents need attention',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : AppColors.errorText,
                        ),
                      ),
                      Text(
                        _files.firstWhere((f) => f.hasValidationError).errorMessage ??
                            'Remove or replace invalid attachments to continue.',
                        style: textTheme.bodySmall?.copyWith(
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : AppColors.errorText,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _files.removeWhere((f) => f.hasValidationError);
                      _previewDocIndex = 0;
                    });
                  },
                  child: const Text('Remove'),
                ),
              ],
            ),
          )
        : Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 19,
                  color: primaryColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Documents ready',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'All attachments meet the file requirements.',
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

    final offlineCard = isOffline
        ? Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF31240C) : AppColors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 16,
                  color: AppColors.warningText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Offline mode active — you can continue editing offline.',
                    style: textTheme.bodySmall?.copyWith(
                      color: isDark
                          ? const Color(0xFFFDE68A)
                          : AppColors.warningText,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    if (isTablet) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
        children: [
          offlineCard,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    canvasCard,
                    const SizedBox(height: 12),
                    docPagerRow,
                    const SizedBox(height: 12),
                    actionToolbar,
                  ],
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                flex: 8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    summaryCard,
                    const SizedBox(height: 14),
                    thumbnailStrip,
                    const SizedBox(height: 14),
                    fileDetailCard,
                    const SizedBox(height: 12),
                    validationCard,
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        offlineCard,
        summaryCard,
        const SizedBox(height: 14),
        canvasCard,
        const SizedBox(height: 12),
        docPagerRow,
        const SizedBox(height: 12),
        actionToolbar,
        const SizedBox(height: 14),
        thumbnailStrip,
        const SizedBox(height: 14),
        fileDetailCard,
        const SizedBox(height: 12),
        validationCard,
      ],
    );
  }

  Widget _miniBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStep2Information(
    BuildContext context, {
    required bool isTablet,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final catVisual = recordCategoryVisual(_category, isDark: isDark);
    final isOffline = ref.watch(dashboardOfflineProvider);

    final extSummary = _files.map((f) => f.extensionLabel).toSet().join(', ');
    final hPad = isTablet ? 28.0 : 20.0;
    const specialties = [
      'General Medicine',
      'Pathology',
      'Cardiology',
      'Radiology',
    ];

    final insufficientStorage = _totalSizeMb > 50.0;

    return Form(
      key: _formKey,
      child: ListView(
        padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 28),
        children: [
          Text(
            'Tell us about your record',
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 21,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add a few details to make your medical documents easier to find and manage later.',
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          if (isOffline) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF31240C) : AppColors.warningBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 18,
                    color: AppColors.warningText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'You are offline',
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFFFDE68A)
                                : AppColors.warningText,
                          ),
                        ),
                        Text(
                          "You can continue editing your record. Connect to the internet when you're ready to upload.",
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: isDark
                                ? const Color(0xFFFDE68A)
                                : AppColors.warningText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_hasInvalidFile || insufficientStorage) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF35181C) : AppColors.errorBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.triangleAlert,
                        size: 18,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          insufficientStorage
                              ? 'Insufficient storage'
                              : 'To save, open your documents',
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFFFCA5A5)
                                : AppColors.errorText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    insufficientStorage
                        ? 'Your selected documents exceed the 50 MB record storage allowance.'
                        : 'One or more documents need attention before you can upload this record.',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: isDark
                          ? const Color(0xFFFCA5A5)
                          : AppColors.errorText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => setState(() => _step = 1),
                    child: const Text('Review Documents'),
                  ),
                ],
              ),
            ),
          ],
          InkWell(
            onTap: () =>
                setState(() => _attachmentsExpanded = !_attachmentsExpanded),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF0E3330) : const Color(0xFFE6FAF5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.fileText,
                        size: 19,
                        color: primaryColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_files.length} document${_files.length == 1 ? '' : 's'} ready',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? const Color(0xFF99F6E4)
                                    : const Color(0xFF0F5149),
                              ),
                            ),
                            Text(
                              '${_totalSizeMb.toStringAsFixed(1)} MB total · $extSummary',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: isDark
                                    ? const Color(0xFFCCFBF1)
                                        .withValues(alpha: 0.85)
                                    : const Color(0xFF115E59),
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: () => setState(() => _step = 1),
                        child: const Text('Review'),
                      ),
                    ],
                  ),
                  if (_attachmentsExpanded && _files.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: primaryColor.withValues(alpha: 0.25),
                    ),
                    const SizedBox(height: 8),
                    for (final f in _files)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                f.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? const Color(0xFFCCFBF1)
                                      : const Color(0xFF0F5149),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              f.sizeLabel,
                              style: textTheme.labelSmall?.copyWith(
                                color: isDark
                                    ? const Color(0xFF99F6E4)
                                    : const Color(0xFF115E59),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Icons.sd_storage_outlined, size: 16, color: subtleText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_totalSizeMb.toStringAsFixed(1)} MB will be added to your medical records (412 MB available).',
                    style: textTheme.bodySmall?.copyWith(
                      color: subtleText,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Record Details',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'Required information about your medical record.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Record Title *',
                style:
                    textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '${_titleController.text.length} / 150',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('uploadRecordTitleField'),
            controller: _titleController,
            maxLength: 150,
            autovalidateMode: _step2ValidationAttempted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'e.g. Complete Blood Count Report',
              prefixIcon: Icon(LucideIcons.fileText, size: 17),
              counterText: '',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter a record title';
              if (v.trim().length < 3) return 'Enter at least 3 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Record Category *',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final picked = await showSelectRecordCategorySheet(
                context,
                current: _category,
              );
              if (picked != null && mounted) {
                setState(() => _category = picked);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(catVisual.icon, color: catVisual.accent, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _category.label,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, color: subtleText),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Record Date *',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final picked = await showSelectRecordDateSheet(
                context,
                initialDate: _recordedDate,
              );
              if (picked != null && mounted) {
                final today = DateTime.now();
                final normalizedToday =
                    DateTime(today.year, today.month, today.day);
                final normalizedPicked =
                    DateTime(picked.year, picked.month, picked.day);
                setState(() {
                  _recordedDate = picked;
                  _dateError = normalizedPicked.isAfter(normalizedToday)
                      ? 'Record date cannot be in the future.'
                      : null;
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _dateError != null ? AppColors.error : borderColor,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.calendar,
                    size: 17,
                    color: _dateError != null ? AppColors.error : subtleText,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      DateFormatters.shortDate(_recordedDate),
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, color: subtleText),
                ],
              ),
            ),
          ),
          if (_dateError != null) ...[
            const SizedBox(height: 5),
            Text(
              _dateError!,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Healthcare Provider',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'Optional information about where you received care.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (isTablet)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Doctor Name',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('uploadRecordProviderField'),
                        controller: _providerController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'e.g. Dr. Arjun Mehta',
                          prefixIcon: Icon(Icons.person_outline_rounded, size: 17),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hospital / Clinic / Diagnostic Centre',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _facilityController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'e.g. Nova Diagnostics',
                          prefixIcon: Icon(
                            Icons.local_hospital_outlined,
                            size: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else ...[
            Text(
              'Doctor Name',
              style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('uploadRecordProviderField'),
              controller: _providerController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'e.g. Dr. Arjun Mehta',
                prefixIcon: Icon(Icons.person_outline_rounded, size: 17),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Hospital / Clinic / Diagnostic Centre',
              style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _facilityController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'e.g. Nova Diagnostics',
                prefixIcon: Icon(Icons.local_hospital_outlined, size: 17),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Department / Specialty',
            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _specialtyController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'e.g. General Medicine',
              prefixIcon: Icon(Icons.medical_services_outlined, size: 17),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final spec in specialties)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(spec, style: const TextStyle(fontSize: 11.5)),
                  onPressed: () =>
                      setState(() => _specialtyController.text = spec),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Tags',
                style:
                    textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '${_tags.length} / 10',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Add keywords to find this record more easily.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _tagInputController,
                  onSubmitted: _submitInlineTag,
                  onChanged: (_) {
                    if (_tagError != null) setState(() => _tagError = null);
                  },
                  decoration: const InputDecoration(
                    hintText: 'Add a tag',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor:
                      isDark ? AppColors.darkBackground : Colors.white,
                  minimumSize: const Size(64, 46),
                ),
                onPressed: _tags.length >= 10 ? null : _submitInlineTag,
                child: const Text('Add'),
              ),
            ],
          ),
          if (_tagError != null) ...[
            const SizedBox(height: 5),
            Text(
              _tagError!,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (_tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in _tags)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: isDark
                        ? const Color(0xFF103132)
                        : const Color(0xFFCCFBF1),
                    label: Text(
                      tag,
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onDeleted: () => setState(() {
                      _tags.remove(tag);
                      _tagError = null;
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Additional Notes',
                style:
                    textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '${_notesController.text.length} / 2,000',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('uploadRecordNotesField'),
            controller: _notesController,
            maxLines: 3,
            maxLength: 2000,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText:
                  'Add any information you would like to remember about this record...',
              counterText: '',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Optional. These notes are for your personal reference.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 11.5),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () => setState(
                    () => _reviewSummaryExpanded = !_reviewSummaryExpanded,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Review Your Record',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          _reviewSummaryExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: subtleText,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_reviewSummaryExpanded) ...[
                  Divider(height: 1, color: borderColor),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _MiniReviewRow(
                          label: 'Title',
                          value: _titleController.text.trim().isEmpty
                              ? 'Untitled Record'
                              : _titleController.text.trim(),
                        ),
                        _MiniReviewRow(label: 'Category', value: _category.label),
                        _MiniReviewRow(
                          label: 'Date',
                          value: DateFormatters.shortDate(_recordedDate),
                        ),
                        if (_providerController.text.trim().isNotEmpty)
                          _MiniReviewRow(
                            label: 'Doctor',
                            value: _providerController.text.trim(),
                          ),
                        if (_facilityController.text.trim().isNotEmpty)
                          _MiniReviewRow(
                            label: 'Facility',
                            value: _facilityController.text.trim(),
                          ),
                        _MiniReviewRow(
                          label: 'Attachments',
                          value:
                              '${_files.length} file${_files.length == 1 ? '' : 's'} (${_totalSizeMb.toStringAsFixed(1)} MB)',
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () =>
                                  setState(() => _reviewSummaryExpanded = false),
                              child: const Text('Edit Details'),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _step = 1),
                              child: const Text('Review Documents'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.lockKeyhole, size: 17, color: primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your records stay private',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your medical documents are stored in your personal health locker. They are not automatically shared with doctors or other users.',
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11.5,
                          height: 1.35,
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

  Widget _buildStep3ReviewOrSave(
    BuildContext context, {
    required bool isTablet,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = ref.watch(dashboardOfflineProvider);
    final catVisual = recordCategoryVisual(_category, isDark: isDark);

    if (_savePhase != _SavePhase.review) {
      final isFailed = _savePhase == _SavePhase.failed ||
          _savePhase == _SavePhase.signInRequired;
      final isPaused = _savePhase == _SavePhase.paused;
      final isWaitingConn = _savePhase == _SavePhase.waitingConnection;
      final isCancelling = _savePhase == _SavePhase.cancelling;

      final completedCount =
          _files.where((f) => f.state == UploadFileState.uploaded).length;
      final uploadedMb = (_totalSizeMb * _uploadProgress).clamp(0.0, _totalSizeMb);
      final pct = (_uploadProgress * 100).round().clamp(0, 100);
      final docTitle = _titleController.text.trim().isEmpty
          ? 'Complete Blood Count Report'
          : _titleController.text.trim();

      final (heroTitle, heroSub, ringSub) = switch (_savePhase) {
        _SavePhase.preparing => (
            'Preparing your upload',
            'Validating your selected documents and creating a secure upload session.',
            'Preparing',
          ),
        _SavePhase.uploading => (
            'Uploading your medical record',
            "We're securely transferring your documents to your personal health locker.",
            'Uploading',
          ),
        _SavePhase.paused => (
            'Upload paused',
            "Resume whenever you're ready. Your completed documents remain saved in this session.",
            'Paused',
          ),
        _SavePhase.resuming => (
            'Resuming upload',
            'Reconnecting your upload session and continuing remaining documents.',
            'Resuming',
          ),
        _SavePhase.waitingConnection => (
            'Waiting for connection',
            'No internet connection was detected. Your completed uploads have been retained.',
            'Waiting',
          ),
        _SavePhase.transferred => (
            'All documents transferred',
            'Preparing server-side verification before saving your medical record.',
            'Transferred',
          ),
        _SavePhase.verifying => (
            'Verifying your documents',
            "We're checking your uploaded files before saving your medical record.",
            'Verifying',
          ),
        _SavePhase.finalizing => (
            'Saving your medical record',
            "Almost done. We're organizing your documents in your health locker.",
            'Saving',
          ),
        _SavePhase.failed => (
            'Upload needs attention',
            'One document could not be uploaded. Your completed uploads are safe.',
            'Needs attention',
          ),
        _SavePhase.cancelling => (
            'Cancelling upload...',
            'Stopping active transfers and cleaning up the upload session.',
            'Cancelling',
          ),
        _SavePhase.signInRequired => (
            'Sign-in required',
            'Please sign in again to continue managing your medical documents.',
            'Sign in',
          ),
        _SavePhase.review => ('', '', ''),
      };

      final ringColor = isFailed
          ? AppColors.error
          : (isWaitingConn || isPaused ? AppColors.warning : primaryColor);

      final progressHero = Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: isTablet
            ? BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor),
              )
            : null,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isFailed
                    ? (isDark
                        ? const Color(0xFF35181C)
                        : AppColors.errorBg)
                    : (isDark
                        ? const Color(0xFF103132)
                        : const Color(0xFFCCFBF1)),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isFailed
                    ? LucideIcons.triangleAlert
                    : LucideIcons.cloudUpload,
                color: isFailed ? AppColors.error : primaryColor,
                size: 26,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              heroTitle,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              heroSub,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: subtleText,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 112,
              height: 112,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 112,
                    height: 112,
                    child: CircularProgressIndicator(
                      value: (_savePhase == _SavePhase.preparing ||
                              _savePhase == _SavePhase.verifying ||
                              _savePhase == _SavePhase.finalizing ||
                              _savePhase == _SavePhase.cancelling)
                          ? null
                          : _uploadProgress.clamp(0.02, 1.0),
                      strokeWidth: 7,
                      backgroundColor: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFE2E8F0),
                      color: ringColor,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_savePhase == _SavePhase.preparing ||
                          _savePhase == _SavePhase.verifying ||
                          _savePhase == _SavePhase.finalizing ||
                          _savePhase == _SavePhase.cancelling)
                        Icon(
                          LucideIcons.upload,
                          size: 20,
                          color: primaryColor,
                        )
                      else
                        Text(
                          '$pct%',
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      Text(
                        ringSub,
                        style: textTheme.bodySmall?.copyWith(
                          color: isFailed ? AppColors.error : subtleText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );

      final statsStrip = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Uploaded',
                      style: textTheme.labelSmall?.copyWith(
                        color: subtleText,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${uploadedMb.toStringAsFixed(1)} MB / ${_totalSizeMb.toStringAsFixed(1)} MB',
                      textAlign: TextAlign.center,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              VerticalDivider(color: borderColor, width: 16),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Speed',
                      style: textTheme.labelSmall?.copyWith(
                        color: subtleText,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _savePhase == _SavePhase.preparing ||
                              isPaused ||
                              isFailed ||
                              isWaitingConn
                          ? '—'
                          : (_uploadProgress >= 1.0
                              ? 'Complete'
                              : '1.2 MB/s'),
                      textAlign: TextAlign.center,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              VerticalDivider(color: borderColor, width: 16),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Time Left',
                      style: textTheme.labelSmall?.copyWith(
                        color: subtleText,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPaused
                          ? 'Paused'
                          : (isFailed || isWaitingConn
                              ? '—'
                              : (_uploadProgress >= 1.0
                                  ? 'Done'
                                  : 'About ${(4 * (1.0 - _uploadProgress)).ceil().clamp(1, 10)} sec')),
                      textAlign: TextAlign.center,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      final metadataCard = Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: catVisual.tint,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(catVisual.icon, color: catVisual.accent, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    docTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${_category.label} · ${DateFormatters.shortDate(_recordedDate)}\n${_files.length} document${_files.length == 1 ? '' : 's'} · ${_totalSizeMb.toStringAsFixed(1)} MB',
                    style: textTheme.bodySmall?.copyWith(
                      color: subtleText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

      final documentsListSection = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Uploading Documents',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '$completedCount of ${_files.length} completed',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _files.length; i++)
            _buildUploadingFileCard(
              index: i,
              file: _files[i],
              isDark: isDark,
              primaryColor: primaryColor,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              subtleText: subtleText,
              textTheme: textTheme,
            ),
        ],
      );

      final stepIdx = switch (_savePhase) {
        _SavePhase.preparing => 0,
        _SavePhase.uploading ||
        _SavePhase.paused ||
        _SavePhase.resuming ||
        _SavePhase.waitingConnection ||
        _SavePhase.failed =>
          1,
        _SavePhase.transferred || _SavePhase.verifying => 2,
        _SavePhase.finalizing => 3,
        _ => 3,
      };

      final processCard = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Upload Process',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final item in const [
              (0, 'Preparing documents'),
              (1, 'Transferring files'),
              (2, 'Verifying documents'),
              (3, 'Saving medical record'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    _processStepBadge(
                      step: item.$1,
                      activeStep: stepIdx,
                      hasError: isFailed && item.$1 == stepIdx,
                      primaryColor: primaryColor,
                      borderColor: borderColor,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.$2,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: item.$1 <= stepIdx
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isFailed && item.$1 == stepIdx
                                  ? AppColors.error
                                  : (item.$1 <= stepIdx
                                      ? null
                                      : subtleText),
                            ),
                          ),
                          if (isFailed && item.$1 == stepIdx)
                            const Text(
                              '1 document failed to transfer.',
                              style: TextStyle(
                                color: AppColors.error,
                                fontSize: 11,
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

      final privacyBox = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6FAF5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(LucideIcons.shieldCheck, size: 18, color: primaryColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your documents stay private',
                    style: textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFF99F6E4)
                          : const Color(0xFF0F5149),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Your files are stored in your personal health locker and are not automatically shared with doctors or other users.',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      height: 1.35,
                      color: isDark
                          ? const Color(0xFFCCFBF1).withValues(alpha: 0.85)
                          : const Color(0xFF115E59),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

      final noticeBanner = (_networkNotice != null || isWaitingConn)
          ? Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isWaitingConn
                    ? (isDark ? const Color(0xFF31240C) : AppColors.warningBg)
                    : surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isWaitingConn
                      ? AppColors.warning.withValues(alpha: 0.45)
                      : borderColor,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isWaitingConn
                        ? Icons.wifi_off_rounded
                        : Icons.wifi_rounded,
                    size: 17,
                    color:
                        isWaitingConn ? AppColors.warningText : primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isWaitingConn
                          ? 'Waiting for connection. Completed uploads have been retained.'
                          : _networkNotice!,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink();

      if (isTablet) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
          children: [
            noticeBanner,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      progressHero,
                      const SizedBox(height: 12),
                      statsStrip,
                      const SizedBox(height: 12),
                      metadataCard,
                    ],
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(
                  flex: 11,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!isCancelling) ...[
                        documentsListSection,
                        const SizedBox(height: 14),
                        processCard,
                        const SizedBox(height: 14),
                      ],
                      privacyBox,
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          noticeBanner,
          progressHero,
          const SizedBox(height: 14),
          statsStrip,
          const SizedBox(height: 12),
          metadataCard,
          const SizedBox(height: 16),
          if (!isCancelling) ...[
            documentsListSection,
            const SizedBox(height: 14),
            processCard,
            const SizedBox(height: 14),
          ],
          privacyBox,
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        if (isOffline) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF31240C) : AppColors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.45),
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
                    "You're offline. Connect to the internet to save your record.",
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
        ],
        Container(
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Documents (${_files.length})',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _step = 1),
                    child: const Text('Edit'),
                  ),
                ],
              ),
              for (final f in _files)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        f.sizeLabel,
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                    ],
                  ),
                ),
              Divider(height: 16, color: borderColor),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total attachment size',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  Text(
                    '${_totalSizeMb.toStringAsFixed(2)} MB',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Record Information',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _step = 2),
                    child: const Text('Edit'),
                  ),
                ],
              ),
              _ReviewInfoRow(
                label: 'Record Title',
                value: _titleController.text.trim(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ReviewInfoRow(
                      label: 'Category',
                      value: _category.label,
                    ),
                  ),
                  Expanded(
                    child: _ReviewInfoRow(
                      label: 'Record Date',
                      value: DateFormatters.shortDate(_recordedDate),
                    ),
                  ),
                ],
              ),
              if (_providerController.text.trim().isNotEmpty ||
                  _facilityController.text.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (_providerController.text.trim().isNotEmpty)
                      Expanded(
                        child: _ReviewInfoRow(
                          label: 'Doctor',
                          value: _providerController.text.trim(),
                        ),
                      ),
                    if (_facilityController.text.trim().isNotEmpty)
                      Expanded(
                        child: _ReviewInfoRow(
                          label: 'Facility',
                          value: _facilityController.text.trim(),
                        ),
                      ),
                  ],
                ),
              ],
              if (_notesController.text.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _ReviewInfoRow(
                  label: 'Notes',
                  value: _notesController.text.trim(),
                ),
              ],
              if (_tags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in _tags)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF103132)
                              : const Color(0xFFCCFBF1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tag,
                          style: textTheme.labelSmall?.copyWith(
                            color: primaryColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUploadingFileCard({
    required int index,
    required UploadDraftFile file,
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final isFailed = file.state == UploadFileState.failed;
    final isUploaded = file.state == UploadFileState.uploaded;
    final isUploading = file.state == UploadFileState.uploading;
    final uploadedMb = file.sizeMb * file.progress.clamp(0.0, 1.0);
    final pct = (file.progress * 100).round().clamp(0, 100);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isFailed
            ? (isDark ? const Color(0xFF35181C) : AppColors.errorBg)
            : surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isFailed
              ? AppColors.error.withValues(alpha: 0.45)
              : (isUploading
                  ? primaryColor.withValues(alpha: 0.45)
                  : borderColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isFailed
                      ? AppColors.error.withValues(alpha: 0.14)
                      : (isUploading || isUploaded
                          ? primaryColor.withValues(alpha: 0.14)
                          : (isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF1F5F9))),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  file.isPdf ? LucideIcons.fileText : LucideIcons.image,
                  size: 17,
                  color: isFailed
                      ? AppColors.error
                      : (isUploading || isUploaded
                          ? primaryColor
                          : subtleText),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      isFailed
                          ? 'Upload failed'
                          : isUploaded
                              ? 'Uploaded · ${file.sizeLabel} · 100%'
                              : isUploading
                                  ? 'Uploading · ${uploadedMb.toStringAsFixed(1)} MB of ${file.sizeLabel}'
                                  : 'Waiting · ${file.sizeLabel}',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: isFailed ? AppColors.error : subtleText,
                      ),
                    ),
                  ],
                ),
              ),
              if (isFailed)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                    minimumSize: const Size(54, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () =>
                      _startSave(isRetry: true, singleRetryIndex: index),
                  child: const Text('Retry', style: TextStyle(fontSize: 11.5)),
                )
              else if (isUploaded)
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: primaryColor,
                )
              else if (isUploading)
                Text(
                  '$pct%',
                  style: textTheme.labelSmall?.copyWith(
                    color: primaryColor,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                Icon(Icons.schedule_rounded, size: 17, color: subtleText),
            ],
          ),
          if (isUploading || isUploaded) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: file.progress.clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFE2E8F0),
                color: primaryColor,
              ),
            ),
          ],
          if (isFailed) ...[
            const SizedBox(height: 6),
            const Text(
              'Connection interrupted. Try uploading this document again.',
              style: TextStyle(color: AppColors.error, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _processStepBadge({
    required int step,
    required int activeStep,
    required bool hasError,
    required Color primaryColor,
    required Color borderColor,
    required bool isDark,
  }) {
    if (hasError) {
      return Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.error,
          shape: BoxShape.circle,
        ),
        child: const Text(
          '!',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      );
    }
    if (step < activeStep) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: primaryColor, shape: BoxShape.circle),
        child: Icon(
          Icons.check_rounded,
          size: 14,
          color: isDark ? AppColors.darkBackground : Colors.white,
        ),
      );
    }
    if (step == activeStep) {
      return Container(
        width: 24,
        height: 24,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: primaryColor, width: 2),
        ),
        child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor),
      );
    }
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor),
      ),
      child: Text(
        '${step + 1}',
        style: TextStyle(
          fontSize: 11,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStep4Complete(
    BuildContext context, {
    required bool isTablet,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = ref.watch(dashboardOfflineProvider);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final catVisual = recordCategoryVisual(_category, isDark: isDark);

    final created = _uploadedRecord;
    final savedDt = _savedAt ?? DateTime.now();
    final hour12 = savedDt.hour % 12 == 0 ? 12 : savedDt.hour % 12;
    final amPm = savedDt.hour >= 12 ? 'PM' : 'AM';
    final savedTimeLabel =
        'Saved today at $hour12:${savedDt.minute.toString().padLeft(2, '0')} $amPm';
    final docTitle = (created?.title ?? _titleController.text.trim()).isEmpty
        ? 'Medical Record'
        : (created?.title ?? _titleController.text.trim());
    final catLabel = created?.category.label ?? _category.label;
    final recDateLabel = DateFormatters.shortDate(
      created?.recordedDate ?? _recordedDate,
    );
    final hPad = isTablet ? 28.0 : 20.0;

    final heroEmblem = TweenAnimationBuilder<double>(
      tween: Tween(begin: reducedMotion ? 1.0 : 0.85, end: 1.0),
      duration: Duration(milliseconds: reducedMotion ? 0 : 280),
      curve: Curves.easeOutBack,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3330) : const Color(0xFFDDF7F0),
              shape: BoxShape.circle,
              border: Border.all(
                color: primaryColor.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  LucideIcons.folderPlus,
                  color: primaryColor,
                  size: 24,
                ),
              ),
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? AppColors.darkBackground : Colors.white,
                  width: 2.5,
                ),
              ),
              child: Icon(
                Icons.check_rounded,
                size: 16,
                color: isDark ? AppColors.darkBackground : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    final heroSection = Container(
      padding: isTablet ? const EdgeInsets.all(20) : EdgeInsets.zero,
      decoration: isTablet
          ? BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            )
          : null,
      child: Column(
        children: [
          heroEmblem,
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3330)
                  : const Color(0xFFE6FAF5),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 14,
                  color: primaryColor,
                ),
                const SizedBox(width: 5),
                Text(
                  'Upload successful',
                  style: textTheme.labelSmall?.copyWith(
                    color: primaryColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Medical record saved!',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 23,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your documents have been uploaded successfully and are now available in your personal health locker.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              height: 1.35,
            ),
          ),
        ],
      ),
    );

    final summaryCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'SAVED MEDICAL RECORD',
                  style: textTheme.labelSmall?.copyWith(
                    color: subtleText,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: catVisual.tint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  catLabel,
                  style: TextStyle(
                    color: catVisual.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: catVisual.tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(catVisual.icon, color: catVisual.accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  docTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: borderColor),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _CompleteMetaTile(
                  icon: LucideIcons.calendar,
                  label: 'Record Date',
                  value: recDateLabel,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CompleteMetaTile(
                  icon: LucideIcons.fileText,
                  label: 'Attachments',
                  value:
                      '${_files.length} document${_files.length == 1 ? '' : 's'}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _CompleteMetaTile(
                  icon: Icons.sd_storage_outlined,
                  label: 'Total Size',
                  value: '${_totalSizeMb.toStringAsFixed(1)} MB',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CompleteMetaTile(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Status',
                  value: 'Saved',
                  valueColor: primaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final documentsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Uploaded Documents',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              '${_files.length} file${_files.length == 1 ? '' : 's'}',
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final f in _files)
          InkWell(
            onTap: () => showFullScreenDocumentPreview(context, file: f),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: f.isPdf
                          ? (isDark
                              ? const Color(0xFF35181C)
                              : AppColors.errorBg)
                          : (isDark
                              ? const Color(0xFF103132)
                              : const Color(0xFFCCFBF1)),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      f.isPdf ? LucideIcons.fileText : LucideIcons.image,
                      color: f.isPdf ? AppColors.error : primaryColor,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${f.extensionLabel} · ${f.sizeLabel}',
                          style: textTheme.labelSmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                    color: primaryColor,
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    final timestampTile = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(Icons.event_available_outlined, size: 16, color: subtleText),
          const SizedBox(width: 8),
          Text(
            savedTimeLabel,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
        ],
      ),
    );

    final privacyCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6FAF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldCheck, size: 18, color: primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your health information stays private',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF99F6E4)
                        : const Color(0xFF0F5149),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Your documents are stored in your personal health locker and are not automatically shared with doctors or other users.',
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    height: 1.35,
                    color: isDark
                        ? const Color(0xFFCCFBF1).withValues(alpha: 0.85)
                        : const Color(0xFF115E59),
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () => context.push('/profile/settings'),
                  child: Text(
                    'Privacy Settings',
                    style: textTheme.labelSmall?.copyWith(
                      color: primaryColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final actionsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (created != null)
          FilledButton.icon(
            key: const Key('viewUploadedRecordButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: () => context.go('/records/${created.id}'),
            icon: const Icon(LucideIcons.fileText, size: 17),
            label: const Text('View Medical Record'),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          onPressed: _resetForAnother,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Upload Another Record'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => context.go('/records'),
          child: const Text('Back to Medical Records'),
        ),
      ],
    );

    final offlineBanner = isOffline
        ? Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF31240C) : AppColors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 17,
                  color: AppColors.warningText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "You're offline",
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : AppColors.warningText,
                        ),
                      ),
                      Text(
                        'Your record was saved before your connection dropped. Opening full document may require an internet connection.',
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : AppColors.warningText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    if (isTablet) {
      return ListView(
        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 28),
        children: [
          offlineBanner,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 10, child: heroSection),
              const SizedBox(width: 22),
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    summaryCard,
                    const SizedBox(height: 12),
                    timestampTile,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          documentsSection,
          const SizedBox(height: 10),
          privacyCard,
          const SizedBox(height: 20),
          actionsSection,
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, 18, hPad, 28),
      children: [
        offlineBanner,
        heroSection,
        const SizedBox(height: 18),
        summaryCard,
        const SizedBox(height: 16),
        documentsSection,
        const SizedBox(height: 8),
        timestampTile,
        const SizedBox(height: 14),
        privacyCard,
        const SizedBox(height: 20),
        actionsSection,
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final fg = isDark ? AppColors.darkBackground : Colors.white;
    final isOffline = ref.watch(dashboardOfflineProvider);

    switch (_step) {
      case 1:
        return BookingPinnedBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('uploadStep1ContinueButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: fg,
                ),
                onPressed: _canContinueFromStep1
                    ? () => setState(() => _step = 2)
                    : null,
                child: Text(
                  _files.isEmpty ? 'Continue' : 'Continue to Record Details',
                ),
              ),
              if (_hasInvalidFile) ...[
                const SizedBox(height: 6),
                const Text(
                  'Remove or replace invalid files to continue',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.error, fontSize: 11),
                ),
              ] else if (_files.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Your documents have not been uploaded yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        );
      case 2:
        final readyToUpload = !_preparingUpload &&
            !isOffline &&
            !_hasInvalidFile &&
            _totalSizeMb <= 50.0 &&
            _titleController.text.trim().length >= 3 &&
            _dateError == null;
        return BookingPinnedBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const Key('uploadStep2ContinueButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: fg,
                ),
                onPressed: _preparingUpload || isOffline
                    ? null
                    : _submitStep2AndUpload,
                icon: _preparingUpload
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        LucideIcons.cloudUpload,
                        size: 18,
                        color: readyToUpload ? fg : null,
                      ),
                label: Text(
                  _preparingUpload
                      ? 'Preparing Upload...'
                      : 'Save & Upload Record',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your documents will be uploaded when you continue.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        );
      case 3:
        if (_savePhase == _SavePhase.signInRequired) {
          return BookingPinnedBottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: fg,
                  ),
                  onPressed: () => context.go('/welcome'),
                  child: const Text('Sign In Again'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _promptCancelUpload,
                  child: const Text('Cancel Upload'),
                ),
              ],
            ),
          );
        }
        if (_savePhase == _SavePhase.failed) {
          return BookingPinnedBottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  key: const Key('retryUploadButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: fg,
                  ),
                  onPressed: () => _startSave(isRetry: true),
                  child: const Text('Retry Failed Document'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _promptCancelUpload,
                  child: const Text('Cancel Upload'),
                ),
                const SizedBox(height: 6),
                Text(
                  'Only the failed document will be re-uploaded.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        }
        if (_savePhase == _SavePhase.waitingConnection) {
          return BookingPinnedBottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: fg,
                  ),
                  onPressed: () => _startSave(isRetry: true),
                  child: const Text('Retry Connection'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _promptCancelUpload,
                  child: const Text('Cancel Upload'),
                ),
              ],
            ),
          );
        }
        if (_savePhase != _SavePhase.review) {
          final isPaused = _savePhase == _SavePhase.paused;
          final isLockedPhase = _savePhase == _SavePhase.verifying ||
              _savePhase == _SavePhase.finalizing ||
              _savePhase == _SavePhase.cancelling;
          return BookingPinnedBottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isLockedPhase)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: fg,
                    ),
                    onPressed: null,
                    child: Text(
                      _savePhase == _SavePhase.verifying
                          ? 'Verifying documents...'
                          : _savePhase == _SavePhase.cancelling
                              ? 'Cancelling upload...'
                              : 'Saving medical record...',
                    ),
                  )
                else ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: fg,
                    ),
                    onPressed: isPaused ? _resumeUpload : _pauseUpload,
                    child: Text(isPaused ? 'Resume Upload' : 'Pause Upload'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _promptCancelUpload,
                    child: const Text('Cancel Upload'),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  isPaused
                      ? 'Interrupted attachments will restart cleanly when resumed.'
                      : 'Keep Healora open while your documents are uploading.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          );
        }
        return BookingPinnedBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('uploadStep3SaveButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: fg,
                ),
                onPressed: isOffline ? null : () => _startSave(),
                child: const Text('Save Medical Record'),
              ),
              const SizedBox(height: 6),
              Text(
                'Review your information before saving',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _UploadStepperBar extends StatelessWidget {
  const _UploadStepperBar({
    required this.currentStep,
    required this.hPadding,
  });

  final int currentStep;
  final double hPadding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    const labels = ['Documents', 'Information', 'Review', 'Complete'];

    return Padding(
      padding: EdgeInsets.fromLTRB(hPadding, 4, hPadding, 8),
      child: Column(
        children: [
          Row(
            children: [
              for (int i = 1; i <= 4; i++) ...[
                if (i > 1)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i <= currentStep ? primaryColor : borderColor,
                    ),
                  ),
                Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: i <= currentStep
                            ? primaryColor
                            : (isDark
                                ? AppColors.darkSurface
                                : Colors.white),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i <= currentStep ? primaryColor : borderColor,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: (i < currentStep || currentStep == 4)
                          ? Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: isDark
                                  ? AppColors.darkBackground
                                  : Colors.white,
                            )
                          : Text(
                              '$i',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: i == currentStep
                                    ? (isDark
                                        ? AppColors.darkBackground
                                        : Colors.white)
                                    : subtleText,
                              ),
                            ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      labels[i - 1],
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        fontWeight: i == currentStep
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: i == currentStep ? primaryColor : subtleText,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Step $currentStep of 4',
                style: textTheme.labelSmall?.copyWith(color: subtleText),
              ),
              Text(
                labels[currentStep - 1],
                style: textTheme.labelSmall?.copyWith(
                  color: primaryColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SourceTileCard extends StatelessWidget {
  const _SourceTileCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: iconColor, size: 17),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: textTheme.bodySmall?.copyWith(
                color: subtleText,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedDraftFileCard extends StatelessWidget {
  const _SelectedDraftFileCard({
    required this.file,
    required this.onPreview,
    required this.onRemove,
  });

  final UploadDraftFile file;
  final VoidCallback onPreview;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isError = file.hasValidationError;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isError ? AppColors.error.withValues(alpha: 0.55) : borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isError
                  ? (isDark ? const Color(0xFF3E181B) : AppColors.errorBg)
                  : (file.isPdf
                      ? (isDark
                          ? const Color(0xFF361529)
                          : const Color(0xFFFCE7F3))
                      : (isDark
                          ? const Color(0xFF13263E)
                          : const Color(0xFFDBEAFE))),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isError
                  ? Icons.error_outline_rounded
                  : (file.isPdf
                      ? Icons.picture_as_pdf_outlined
                      : LucideIcons.image),
              color: isError
                  ? AppColors.error
                  : (file.isPdf
                      ? const Color(0xFFDB2777)
                      : const Color(0xFF2563EB)),
              size: 19,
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
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${file.extensionLabel} • ${file.sizeLabel}',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 2),
                Text(
                  isError ? (file.errorMessage ?? 'Invalid file') : 'Ready to upload',
                  style: textTheme.bodySmall?.copyWith(
                    color: isError ? AppColors.error : primaryColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (!isError)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Preview',
              onPressed: onPreview,
              icon: Icon(LucideIcons.eye, size: 17, color: subtleText),
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: Icon(Icons.close_rounded, size: 18, color: subtleText),
          ),
        ],
      ),
    );
  }
}

class _CameraDeniedBanner extends StatelessWidget {
  const _CameraDeniedBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF33181A) : AppColors.errorBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.cameraOff,
                color: AppColors.error,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Camera access is turned off',
                style: textTheme.titleSmall?.copyWith(
                  color: isDark ? const Color(0xFFFCA5A5) : AppColors.errorText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'You can still upload documents using Browse Files or Photo Gallery, or enable camera access.',
            style: textTheme.bodySmall?.copyWith(
              color: isDark ? const Color(0xFFFECACA) : AppColors.errorText,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
            ),
            onPressed: onRetry,
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}

class _ReviewInfoRow extends StatelessWidget {
  const _ReviewInfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: subtleText,
                fontSize: 11,
              ),
        ),
        Text(
          value.isEmpty ? 'Not specified' : value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _MiniReviewRow extends StatelessWidget {
  const _MiniReviewRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompleteMetaTile extends StatelessWidget {
  const _CompleteMetaTile({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: valueColor ?? subtleText),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: subtleText,
                  fontSize: 10.5,
                ),
              ),
              Text(
                value,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
