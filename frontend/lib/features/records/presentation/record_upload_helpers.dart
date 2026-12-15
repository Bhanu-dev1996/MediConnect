import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/presentation/document_scanner_screen.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

enum UploadFileState {
  ready,
  uploading,
  uploaded,
  failed,
  unsupported,
  oversize,
  duplicate,
}

class UploadDraftFile {
  const UploadDraftFile({
    required this.id,
    required this.name,
    required this.extensionLabel,
    required this.sizeMb,
    this.state = UploadFileState.ready,
    this.progress = 1.0,
    this.errorMessage,
    this.pageCount = 1,
    this.sourceLabel = 'Files',
    this.rotationTurns = 0,
    this.cropAspect = 'Original',
    this.dimensionsLabel = '1280 × 960 px',
    this.isPasswordProtected = false,
    this.previewFailed = false,
    this.bytes,
  });

  final String id;
  final String name;
  final String extensionLabel;
  final double sizeMb;
  final UploadFileState state;
  final double progress;
  final String? errorMessage;
  final int pageCount;
  final String sourceLabel;
  final int rotationTurns;
  final String cropAspect;
  final String dimensionsLabel;
  final bool isPasswordProtected;
  final bool previewFailed;
  final Uint8List? bytes;

  bool get isPdf => extensionLabel.toUpperCase() == 'PDF';
  bool get hasValidationError =>
      state == UploadFileState.unsupported ||
      state == UploadFileState.oversize ||
      state == UploadFileState.duplicate ||
      isPasswordProtected;

  String get sizeLabel => sizeMb < 1.0
      ? '${(sizeMb * 1024).round()} KB'
      : '${sizeMb.toStringAsFixed(1)} MB';

  UploadDraftFile copyWith({
    String? name,
    UploadFileState? state,
    double? progress,
    String? errorMessage,
    bool clearError = false,
    String? sourceLabel,
    int? rotationTurns,
    String? cropAspect,
    bool? previewFailed,
    Uint8List? bytes,
  }) {
    return UploadDraftFile(
      id: id,
      name: name ?? this.name,
      extensionLabel: extensionLabel,
      sizeMb: sizeMb,
      state: state ?? this.state,
      progress: progress ?? this.progress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pageCount: pageCount,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      rotationTurns: rotationTurns ?? this.rotationTurns,
      cropAspect: cropAspect ?? this.cropAspect,
      dimensionsLabel: dimensionsLabel,
      isPasswordProtected: isPasswordProtected,
      previewFailed: previewFailed ?? this.previewFailed,
      bytes: bytes ?? this.bytes,
    );
  }

  Uint8List resolveUploadBytes() {
    if (bytes != null && bytes!.isNotEmpty) return bytes!;
    if (isPdf) {
      final cleanTitle = name.replaceAll(RegExp(r'[()\\]'), '');
      return Uint8List.fromList(
        ('%PDF-1.4\n'
                '1 0 obj<< /Type /Catalog /Pages 2 0 R >>endobj\n'
                '2 0 obj<< /Type /Pages /Kids [3 0 R] /Count 1 >>endobj\n'
                '3 0 obj<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R >>endobj\n'
                '4 0 obj<< /Length 44 >>stream\nBT /F1 12 Tf 40 720 Td ($cleanTitle) Tj ET\nendstream\nendobj\n'
                'trailer<< /Root 1 0 R >>\n%%EOF\n')
            .codeUnits,
      );
    }
    return Uint8List.fromList(const [
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x60, 0x60, 0xF8,
      0x0F, 0x00, 0x01, 0x04, 0x01, 0x00, 0x94, 0xA9, 0xD3, 0xD4, 0x00, 0x00,
      0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);
  }
}

const List<UploadDraftFile> kSampleLibraryFiles = [
  UploadDraftFile(
    id: 'sample-1',
    name: 'blood_test_report.pdf',
    extensionLabel: 'PDF',
    sizeMb: 1.8,
    pageCount: 2,
  ),
  UploadDraftFile(
    id: 'sample-2',
    name: 'prescription.jpg',
    extensionLabel: 'JPG',
    sizeMb: 0.84,
  ),
  UploadDraftFile(
    id: 'sample-3',
    name: 'lipid_panel_dec2026.pdf',
    extensionLabel: 'PDF',
    sizeMb: 1.2,
    pageCount: 2,
  ),
  UploadDraftFile(
    id: 'sample-4',
    name: 'chest_xray_front.png',
    extensionLabel: 'PNG',
    sizeMb: 2.2,
  ),
  UploadDraftFile(
    id: 'sample-5',
    name: 'discharge_summary.pdf',
    extensionLabel: 'PDF',
    sizeMb: 1.5,
    pageCount: 3,
  ),
  UploadDraftFile(
    id: 'sample-6',
    name: 'vitals_summary_photo.jpg',
    extensionLabel: 'JPG',
    sizeMb: 0.9,
  ),
];

UploadDraftFile validateDraftFile(
  UploadDraftFile raw, {
  required List<UploadDraftFile> existing,
}) {
  final ext = raw.extensionLabel.trim().toUpperCase();
  const allowed = {'PDF', 'JPG', 'JPEG', 'PNG', 'WEBP'};
  if (!allowed.contains(ext)) {
    return raw.copyWith(
      state: UploadFileState.unsupported,
      errorMessage: 'Unsupported file format.',
    );
  }
  if (raw.sizeMb > 10.0) {
    return raw.copyWith(
      state: UploadFileState.oversize,
      errorMessage: 'File exceeds 10 MB limit.',
    );
  }
  final normName = raw.name.trim().toLowerCase();
  if (existing.any((e) => e.name.trim().toLowerCase() == normName)) {
    return raw.copyWith(
      state: UploadFileState.duplicate,
      errorMessage: 'This document has already been added.',
    );
  }
  return raw.copyWith(state: UploadFileState.ready, clearError: true);
}

enum AddDocumentsStartMode { selector, camera, gallery, files }

enum AddDocumentsBannerKind {
  none,
  offline,
  maxReached,
  cameraDenied,
  cameraPermanentlyDenied,
  cameraUnavailable,
  unsupportedFormat,
  fileTooLarge,
  duplicateFile,
  totalSizeExceeded,
  cloudError,
  storageError,
}

class AddDocumentsSheetResult {
  const AddDocumentsSheetResult({
    this.acceptedFiles = const [],
    this.cameraDenied = false,
    this.manageDocumentsRequested = false,
    this.signInRequested = false,
  });

  final List<UploadDraftFile> acceptedFiles;
  final bool cameraDenied;
  final bool manageDocumentsRequested;
  final bool signInRequested;
}

class _RejectedCandidate {
  const _RejectedCandidate({
    required this.file,
    required this.reason,
    required this.bannerKind,
  });

  final UploadDraftFile file;
  final String reason;
  final AddDocumentsBannerKind bannerKind;
}

enum _AddDocumentsPhase {
  selector,
  cameraPermissionPrompt,
  nativeCameraWaiting,
  cameraHandoff,
  galleryHandoff,
  filesHandoff,
  multiReview,
  validating,
  acceptedSummary,
  partialSummary,
  sessionExpired,
}

Future<AddDocumentsSheetResult?> showAddDocumentsSheet(
  BuildContext context, {
  required List<UploadDraftFile> existingFiles,
  bool isOffline = false,
  bool isCameraDenied = false,
  bool isSessionExpired = false,
  AddDocumentsStartMode startMode = AddDocumentsStartMode.selector,
}) {
  final size = MediaQuery.sizeOf(context);
  final isWide = size.width >= 600;
  return showModalBottomSheet<AddDocumentsSheetResult>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(maxWidth: isWide ? 700 : 540),
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF0F1B2D)
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _AddDocumentsBottomSheet(
      existingFiles: existingFiles,
      isOffline: isOffline,
      initialCameraDenied: isCameraDenied,
      isSessionExpired: isSessionExpired,
      startMode: startMode,
    ),
  );
}

class _AddDocumentsBottomSheet extends StatefulWidget {
  const _AddDocumentsBottomSheet({
    required this.existingFiles,
    required this.isOffline,
    required this.initialCameraDenied,
    required this.isSessionExpired,
    required this.startMode,
  });

  final List<UploadDraftFile> existingFiles;
  final bool isOffline;
  final bool initialCameraDenied;
  final bool isSessionExpired;
  final AddDocumentsStartMode startMode;

  @override
  State<_AddDocumentsBottomSheet> createState() =>
      _AddDocumentsBottomSheetState();
}

class _AddDocumentsBottomSheetState extends State<_AddDocumentsBottomSheet> {
  static const int _maxFiles = 5;
  static const double _maxTotalMb = 50.0;
  static const double _maxSingleMb = 10.0;

  late _AddDocumentsPhase _phase;
  late AddDocumentsBannerKind _bannerKind;
  late bool _cameraDenied;
  bool _cameraPermanentlyDenied = false;
  bool _disposed = false;

  String _bannerDetailFile = '';
  double _bannerDetailSizeMb = 0;

  final List<UploadDraftFile> _pendingCandidates = [];
  final List<UploadDraftFile> _newlyAccepted = [];
  final List<_RejectedCandidate> _rejected = [];

  int _validationIndex = 0;
  double _validationProgress = 0;
  String _validatingFileName = '';

  int get _totalSelectedCount =>
      widget.existingFiles.length + _newlyAccepted.length;

  int get _remainingSlots => (_maxFiles - _totalSelectedCount).clamp(0, 5);

  double get _usedSizeMb =>
      widget.existingFiles.fold<double>(0.0, (s, f) => s + f.sizeMb) +
      _newlyAccepted.fold<double>(0.0, (s, f) => s + f.sizeMb);

  bool get _atMaxLimit => _totalSelectedCount >= _maxFiles;

  @override
  void initState() {
    super.initState();
    _cameraDenied = widget.initialCameraDenied;
    if (widget.isSessionExpired) {
      _phase = _AddDocumentsPhase.sessionExpired;
      _bannerKind = AddDocumentsBannerKind.none;
      return;
    }

    _bannerKind = _deriveDefaultBanner();
    switch (widget.startMode) {
      case AddDocumentsStartMode.camera:
        _phase = _atMaxLimit
            ? _AddDocumentsPhase.selector
            : _AddDocumentsPhase.cameraPermissionPrompt;
      case AddDocumentsStartMode.gallery:
        _phase = _atMaxLimit
            ? _AddDocumentsPhase.selector
            : _AddDocumentsPhase.galleryHandoff;
        if (!_atMaxLimit) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_disposed) _runGalleryPicker();
          });
        }
      case AddDocumentsStartMode.files:
        _phase = _atMaxLimit
            ? _AddDocumentsPhase.selector
            : _AddDocumentsPhase.filesHandoff;
        if (!_atMaxLimit) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_disposed) _runFilesPicker();
          });
        }
      case AddDocumentsStartMode.selector:
        _phase = _AddDocumentsPhase.selector;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  AddDocumentsBannerKind _deriveDefaultBanner() {
    if (_atMaxLimit) return AddDocumentsBannerKind.maxReached;
    if (widget.isOffline) return AddDocumentsBannerKind.offline;
    if (_cameraPermanentlyDenied) {
      return AddDocumentsBannerKind.cameraPermanentlyDenied;
    }
    if (_cameraDenied) return AddDocumentsBannerKind.cameraDenied;
    return AddDocumentsBannerKind.none;
  }

  Future<void> _onTapCamera() async {
    if (_atMaxLimit) {
      setState(() => _bannerKind = AddDocumentsBannerKind.maxReached);
      return;
    }
    if (_cameraPermanentlyDenied) {
      setState(
        () => _bannerKind = AddDocumentsBannerKind.cameraPermanentlyDenied,
      );
      return;
    }
    setState(() {
      _bannerKind = AddDocumentsBannerKind.none;
      _phase = _AddDocumentsPhase.cameraPermissionPrompt;
    });
  }

  Future<void> _onAllowCameraContinue() async {
    setState(() => _phase = _AddDocumentsPhase.nativeCameraWaiting);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted ||
        _disposed ||
        _phase != _AddDocumentsPhase.nativeCameraWaiting) {
      return;
    }
    setState(() {
      _cameraDenied = false;
      _cameraPermanentlyDenied = false;
      _phase = _AddDocumentsPhase.cameraHandoff;
    });
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || _disposed || _phase != _AddDocumentsPhase.cameraHandoff) {
      return;
    }

    final combinedExisting = [...widget.existingFiles, ..._newlyAccepted];
    final result = await showDocumentScannerSheet(
      context,
      existingCount: combinedExisting.length,
      existingFiles: combinedExisting,
      isOffline: widget.isOffline,
    );
    if (!mounted || _disposed) return;
    if (result == null) {
      setState(() {
        _phase = _AddDocumentsPhase.selector;
        _bannerKind = _deriveDefaultBanner();
      });
      return;
    }
    if (result.cameraDenied) {
      _cameraDenied = true;
    }
    if (result.capturedFiles.isNotEmpty) {
      await _validateAndCommitCandidates(
        result.capturedFiles,
        skipMultiReview: true,
      );
      return;
    }
    if (result.switchToGallery) {
      await _onTapGallery();
      return;
    }
    if (result.switchToFiles) {
      await _onTapBrowseFiles();
      return;
    }
    setState(() {
      _phase = _AddDocumentsPhase.selector;
      _bannerKind = _deriveDefaultBanner();
    });
  }

  void _onDenyCamera() {
    setState(() {
      if (_cameraDenied) {
        _cameraPermanentlyDenied = true;
        _bannerKind = AddDocumentsBannerKind.cameraPermanentlyDenied;
      } else {
        _cameraDenied = true;
        _bannerKind = AddDocumentsBannerKind.cameraDenied;
      }
      _phase = _AddDocumentsPhase.selector;
    });
  }

  Future<void> _onTapGallery() async {
    if (_atMaxLimit) {
      setState(() => _bannerKind = AddDocumentsBannerKind.maxReached);
      return;
    }
    setState(() {
      _bannerKind = AddDocumentsBannerKind.none;
      _phase = _AddDocumentsPhase.galleryHandoff;
    });
    await _runGalleryPicker();
  }

  Future<void> _runGalleryPicker() async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted || _disposed || _phase != _AddDocumentsPhase.galleryHandoff) {
      return;
    }
    final picked = await showPhotoGallerySelectorSheet(
      context,
      maxSelectable: _remainingSlots.clamp(1, 5),
    );
    if (!mounted || _disposed) return;
    if (picked == null || picked.isEmpty) {
      setState(() {
        _phase = _AddDocumentsPhase.selector;
        _bannerKind = _deriveDefaultBanner();
      });
      return;
    }
    setState(() {
      _pendingCandidates
        ..clear()
        ..addAll(picked);
      _phase = _AddDocumentsPhase.multiReview;
    });
  }

  Future<void> _onTapBrowseFiles() async {
    if (_atMaxLimit) {
      setState(() => _bannerKind = AddDocumentsBannerKind.maxReached);
      return;
    }
    setState(() {
      _bannerKind = AddDocumentsBannerKind.none;
      _phase = _AddDocumentsPhase.filesHandoff;
    });
    await _runFilesPicker();
  }

  Future<void> _runFilesPicker() async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted || _disposed || _phase != _AddDocumentsPhase.filesHandoff) {
      return;
    }
    final combinedExisting = [...widget.existingFiles, ..._newlyAccepted];
    final picked = await showSampleDeviceFilesDialog(
      context,
      existing: combinedExisting,
    );
    if (!mounted || _disposed) return;
    if (picked == null || picked.isEmpty) {
      setState(() {
        _phase = _AddDocumentsPhase.selector;
        _bannerKind = _deriveDefaultBanner();
      });
      return;
    }
    if (picked.length == 1) {
      await _validateAndCommitCandidates(picked, skipMultiReview: true);
      return;
    }
    setState(() {
      _pendingCandidates
        ..clear()
        ..addAll(picked);
      _phase = _AddDocumentsPhase.multiReview;
    });
  }

  Future<void> _runValidatingFromReview() async {
    final batch = List<UploadDraftFile>.from(_pendingCandidates);
    await _validateAndCommitCandidates(batch, skipMultiReview: false);
  }

  Future<void> _validateAndCommitCandidates(
    List<UploadDraftFile> candidates, {
    required bool skipMultiReview,
  }) async {
    if (candidates.isEmpty) return;

    setState(() {
      _rejected.clear();
      _phase = _AddDocumentsPhase.validating;
      _validationIndex = 0;
      _validationProgress = 0.08;
      _validatingFileName = candidates.first.name;
    });

    final acceptedThisBatch = <UploadDraftFile>[];
    final rejectedThisBatch = <_RejectedCandidate>[];
    final combinedExisting = [...widget.existingFiles, ..._newlyAccepted];
    var simulatedUsedMb = _usedSizeMb;
    var simulatedCount = _totalSelectedCount;

    for (var i = 0; i < candidates.length; i++) {
      if (!mounted || _disposed || _phase != _AddDocumentsPhase.validating) {
        return;
      }
      final item = candidates[i];
      setState(() {
        _validationIndex = i + 1;
        _validatingFileName = item.name;
        _validationProgress = (i + 1) / candidates.length;
      });
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted || _disposed || _phase != _AddDocumentsPhase.validating) {
        return;
      }

      if (item.id == 'edge-cloud-error' ||
          (widget.isOffline && item.name.contains('cloud'))) {
        rejectedThisBatch.add(
          _RejectedCandidate(
            file: item,
            reason: 'Could not download cloud document (${item.sizeLabel})',
            bannerKind: AddDocumentsBannerKind.cloudError,
          ),
        );
        continue;
      }

      final checked = validateDraftFile(
        item,
        existing: [...combinedExisting, ...acceptedThisBatch],
      );

      if (checked.state == UploadFileState.unsupported) {
        rejectedThisBatch.add(
          _RejectedCandidate(
            file: item,
            reason: 'Unsupported file format (${item.extensionLabel})',
            bannerKind: AddDocumentsBannerKind.unsupportedFormat,
          ),
        );
        continue;
      }
      if (checked.state == UploadFileState.oversize ||
          item.sizeMb > _maxSingleMb) {
        rejectedThisBatch.add(
          _RejectedCandidate(
            file: item,
            reason: 'Exceeds 10 MB individual file limit (${item.sizeLabel})',
            bannerKind: AddDocumentsBannerKind.fileTooLarge,
          ),
        );
        continue;
      }
      if (checked.state == UploadFileState.duplicate) {
        rejectedThisBatch.add(
          _RejectedCandidate(
            file: item,
            reason: 'Already added to this medical record',
            bannerKind: AddDocumentsBannerKind.duplicateFile,
          ),
        );
        continue;
      }
      if (simulatedCount >= _maxFiles) {
        rejectedThisBatch.add(
          _RejectedCandidate(
            file: item,
            reason: 'Maximum 5 attachments reached',
            bannerKind: AddDocumentsBannerKind.maxReached,
          ),
        );
        continue;
      }
      if (simulatedUsedMb + item.sizeMb > _maxTotalMb) {
        rejectedThisBatch.add(
          _RejectedCandidate(
            file: item,
            reason: 'Exceeds 50 MB total record limit',
            bannerKind: AddDocumentsBannerKind.totalSizeExceeded,
          ),
        );
        continue;
      }

      acceptedThisBatch.add(checked);
      simulatedUsedMb += item.sizeMb;
      simulatedCount += 1;
    }

    if (!mounted || _disposed) return;

    if (acceptedThisBatch.isEmpty && rejectedThisBatch.isNotEmpty) {
      final firstFailure = rejectedThisBatch.first;
      setState(() {
        _bannerKind = firstFailure.bannerKind;
        _bannerDetailFile = firstFailure.file.name;
        _bannerDetailSizeMb = firstFailure.file.sizeMb;
        _phase = _AddDocumentsPhase.selector;
      });
      return;
    }

    setState(() {
      _newlyAccepted.addAll(acceptedThisBatch);
      _rejected
        ..clear()
        ..addAll(rejectedThisBatch);
      if (skipMultiReview &&
          rejectedThisBatch.isEmpty &&
          acceptedThisBatch.length == 1 &&
          widget.startMode == AddDocumentsStartMode.camera) {
        _phase = _AddDocumentsPhase.acceptedSummary;
      } else if (rejectedThisBatch.isEmpty) {
        _phase = _AddDocumentsPhase.acceptedSummary;
      } else {
        _phase = _AddDocumentsPhase.partialSummary;
      }
    });
  }

  void _finishWithAccepted() {
    Navigator.of(context).pop(
      AddDocumentsSheetResult(
        acceptedFiles: List<UploadDraftFile>.from(_newlyAccepted),
        cameraDenied: _cameraDenied || _cameraPermanentlyDenied,
      ),
    );
  }

  void _cancelSheet() {
    Navigator.of(context).pop(
      AddDocumentsSheetResult(
        acceptedFiles: const [],
        cameraDenied: _cameraDenied || _cameraPermanentlyDenied,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor =
        isDark ? const Color(0xFF131E30) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF152236) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF263449) : const Color(0xFFE2E8F0);
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 600;

    final header = _buildHeader(textTheme, subtleText);

    Widget body;
    switch (_phase) {
      case _AddDocumentsPhase.selector:
        body = _buildSelectorBody(
          isDark: isDark,
          isTablet: isTablet,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          cardColor: cardColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.cameraPermissionPrompt:
        body = _buildCameraPermissionPrompt(
          isDark: isDark,
          primaryColor: primaryColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.nativeCameraWaiting:
        body = _buildNativeCameraWaiting(
          isDark: isDark,
          primaryColor: primaryColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.cameraHandoff:
        body = _buildHandoffView(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
          icon: LucideIcons.camera,
          accentColor: primaryColor,
          boxBg: isDark ? const Color(0xFF103132) : const Color(0xFFF0FDFA),
          boxBorder: primaryColor.withValues(alpha: 0.35),
          title: 'Opening document camera...',
          subtitle:
              'You can capture up to $_remainingSlots document page${_remainingSlots == 1 ? '' : 's'} for this medical record.',
        );
      case _AddDocumentsPhase.galleryHandoff:
        body = _buildHandoffView(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
          icon: LucideIcons.image,
          accentColor:
              isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
          boxBg: isDark ? const Color(0xFF13263E) : const Color(0xFFEFF6FF),
          boxBorder: (isDark
                  ? const Color(0xFF60A5FA)
                  : const Color(0xFF2563EB))
              .withValues(alpha: 0.35),
          title: 'Opening system photo picker...',
          subtitle:
              'Select up to $_remainingSlots image${_remainingSlots == 1 ? '' : 's'}. Cancelling will return you here with no changes.',
        );
      case _AddDocumentsPhase.filesHandoff:
        body = _buildHandoffView(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
          icon: LucideIcons.folderUp,
          accentColor:
              isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
          boxBg: isDark ? const Color(0xFF23193D) : const Color(0xFFF5F3FF),
          boxBorder: (isDark
                  ? const Color(0xFFA78BFA)
                  : const Color(0xFF7C3AED))
              .withValues(alpha: 0.35),
          title: 'Opening device file picker...',
          subtitle:
              'Filter set to PDF, JPG, JPEG, PNG and WEBP files up to 10 MB each.',
        );
      case _AddDocumentsPhase.multiReview:
        body = _buildMultiReviewBody(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          cardColor: cardColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.validating:
        body = _buildValidatingBody(
          isDark: isDark,
          primaryColor: primaryColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.acceptedSummary:
        body = _buildAcceptedSummaryBody(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.partialSummary:
        body = _buildPartialSummaryBody(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        );
      case _AddDocumentsPhase.sessionExpired:
        body = _buildSessionExpiredBody(
          isDark: isDark,
          primaryColor: primaryColor,
          textTheme: textTheme,
        );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isTablet ? 24 : 20,
        0,
        isTablet ? 24 : 20,
        20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 14),
            body,
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(TextTheme textTheme, Color subtleText) {
    final String title;
    final String subtitle;
    switch (_phase) {
      case _AddDocumentsPhase.cameraPermissionPrompt:
        title = 'Camera Access';
        subtitle = 'Camera is used only to take captures directly.';
      case _AddDocumentsPhase.validating:
        title = 'Validating Selection';
        subtitle = 'Files stay on your device until you save.';
      case _AddDocumentsPhase.sessionExpired:
        title = 'Session Expired';
        subtitle = 'Your session has timed out.';
      default:
        title = 'Add Documents';
        subtitle = 'Choose how you would like to add your medical documents.';
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: _cancelSheet,
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildQuotaCard({
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final count = _totalSelectedCount.clamp(0, _maxFiles);
    final atMax = count >= _maxFiles;
    final rightLabel = count == 0
        ? 'Add up to 5 documents per record.'
        : atMax
            ? 'Maximum attachments reached'
            : 'You can add $_remainingSlots more document${_remainingSlots == 1 ? '' : 's'}.';

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$count of 5 documents selected',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  rightLabel,
                  textAlign: TextAlign.right,
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (count / _maxFiles).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor:
                  isDark ? const Color(0xFF243247) : const Color(0xFFE2E8F0),
              color: atMax ? AppColors.warning : primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatsBlock({
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    const formats = ['PDF', 'JPG', 'JPEG', 'PNG', 'WEBP'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Supported file formats',
          style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final fmt in formats)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  fmt,
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Up to 10 MB per file · Maximum 5 files per record. Maximum total size: 50 MB.',
          style: textTheme.bodySmall?.copyWith(
            color: subtleText,
            fontSize: 11.5,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildPrivacyBox({
    required bool isDark,
    required Color primaryColor,
    required TextTheme textTheme,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6FAF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primaryColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.shieldCheck, size: 19, color: primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your documents stay private.',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFF99F6E4)
                        : const Color(0xFF0F5149),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Healora accesses only the documents you choose to add.\nUse sample documents only. Do not upload real medical information.',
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
  }

  Widget _buildOptionCard({
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool disabled,
    required VoidCallback onTap,
  }) {
    return Opacity(
      opacity: disabled ? 0.52 : 1.0,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: subtleText, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _buildBannerWidget({
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required TextTheme textTheme,
  }) {
    if (_bannerKind == AddDocumentsBannerKind.none) return null;

    if (_bannerKind == AddDocumentsBannerKind.offline) {
      return _alertBox(
        isDark: isDark,
        isWarning: true,
        icon: Icons.wifi_off_rounded,
        title: "You're offline",
        body:
            'You can choose or photograph saved files stored on your device. Cloud files require an internet connection.',
      );
    }

    if (_bannerKind == AddDocumentsBannerKind.maxReached) {
      return _alertBox(
        isDark: isDark,
        isWarning: true,
        icon: LucideIcons.triangleAlert,
        title: 'Maximum attachments reached',
        body: 'Remove an existing document before adding another.',
      );
    }

    switch (_bannerKind) {
      case AddDocumentsBannerKind.cameraDenied:
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: LucideIcons.cameraOff,
          title: 'Camera access unavailable',
          body:
              'You can allow camera access or choose an existing document from your device.',
          actions: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor:
                      isDark ? AppColors.darkBackground : Colors.white,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: _onTapCamera,
                child: const Text('Try Again'),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: BorderSide(color: borderColor),
                ),
                onPressed: _onTapGallery,
                child: const Text('Photo Gallery'),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: BorderSide(color: borderColor),
                ),
                onPressed: _onTapBrowseFiles,
                child: const Text('Browse Files'),
              ),
            ],
          ),
        );
      case AddDocumentsBannerKind.cameraPermanentlyDenied:
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: LucideIcons.cameraOff,
          title: 'Enable camera access',
          body:
              'Camera access is disabled in your device settings. You can enable it to capture medical documents.',
          actions: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor:
                      isDark ? AppColors.darkBackground : Colors.white,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () {
                  setState(() {
                    _cameraDenied = false;
                    _cameraPermanentlyDenied = false;
                    _bannerKind = AddDocumentsBannerKind.none;
                    _phase = _AddDocumentsPhase.cameraPermissionPrompt;
                  });
                },
                child: const Text('Open Settings'),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _bannerKind = AddDocumentsBannerKind.none),
                child: const Text('Choose Another Source'),
              ),
            ],
          ),
        );
      case AddDocumentsBannerKind.cameraUnavailable:
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: LucideIcons.cameraOff,
          title: 'Camera not available on this device',
          body:
              'No working camera was detected. Use Photo Gallery or Browse Files to add your documents.',
        );
      case AddDocumentsBannerKind.unsupportedFormat:
        final fname =
            _bannerDetailFile.isEmpty ? 'Selected file' : _bannerDetailFile;
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: Icons.error_outline_rounded,
          title: 'Unsupported file format',
          body:
              '$fname is not supported. Please select PDF, JPG, JPEG, PNG or WEBP files.',
        );
      case AddDocumentsBannerKind.fileTooLarge:
        final fname =
            _bannerDetailFile.isEmpty ? 'Selected file' : _bannerDetailFile;
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: Icons.error_outline_rounded,
          title: 'File too large',
          body:
              '$fname (${_bannerDetailSizeMb.toStringAsFixed(1)} MB) exceeds the 10 MB per-file limit. Choose a smaller file.',
        );
      case AddDocumentsBannerKind.duplicateFile:
        final fname =
            _bannerDetailFile.isEmpty ? 'This file' : _bannerDetailFile;
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: Icons.error_outline_rounded,
          title: 'Duplicate attachment',
          body: '$fname has already been added to this medical record.',
        );
      case AddDocumentsBannerKind.totalSizeExceeded:
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: Icons.error_outline_rounded,
          title: 'Total attachment size exceeded',
          body:
              'Adding these files would exceed the 50 MB record limit (current: ${_usedSizeMb.toStringAsFixed(1)} MB used).',
        );
      case AddDocumentsBannerKind.cloudError:
        final fname =
            _bannerDetailFile.isEmpty ? 'Cloud document' : _bannerDetailFile;
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: Icons.cloud_off_rounded,
          title: 'Could not retrieve cloud document',
          body:
              '$fname could not be downloaded. Check your internet connection or save the file locally on your device.',
        );
      case AddDocumentsBannerKind.storageError:
        return _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: Icons.sd_storage_outlined,
          title: 'Device storage unavailable',
          body:
              'Healora could not prepare a temporary copy because device storage is full. Free up space and try again.',
        );
      default:
        return null;
    }
  }

  Widget _alertBox({
    required bool isDark,
    required bool isWarning,
    required IconData icon,
    required String title,
    required String body,
    Widget? actions,
  }) {
    final bgColor = isWarning
        ? (isDark ? const Color(0xFF33260E) : AppColors.warningBg)
        : (isDark ? const Color(0xFF35181C) : AppColors.errorBg);
    final borderCol = isWarning
        ? AppColors.warning.withValues(alpha: 0.45)
        : AppColors.error.withValues(alpha: 0.42);
    final accentCol = isWarning
        ? (isDark ? const Color(0xFFFBBF24) : AppColors.warningText)
        : (isDark ? const Color(0xFFFCA5A5) : AppColors.errorText);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accentCol, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: accentCol,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: accentCol.withValues(alpha: 0.92),
                  ),
                ),
                if (actions != null) ...[
                  const SizedBox(height: 10),
                  actions,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectorBody({
    required bool isDark,
    required bool isTablet,
    required Color primaryColor,
    required Color surfaceColor,
    required Color cardColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final banner = _buildBannerWidget(
      isDark: isDark,
      primaryColor: primaryColor,
      borderColor: borderColor,
      textTheme: textTheme,
    );
    final quotaCard = _buildQuotaCard(
      isDark: isDark,
      primaryColor: primaryColor,
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      subtleText: subtleText,
      textTheme: textTheme,
    );
    final formatsBlock = _buildFormatsBlock(
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      subtleText: subtleText,
      textTheme: textTheme,
    );
    final privacyBox = _buildPrivacyBox(
      isDark: isDark,
      primaryColor: primaryColor,
      textTheme: textTheme,
    );

    final cameraBlocked = _cameraDenied ||
        _cameraPermanentlyDenied ||
        _bannerKind == AddDocumentsBannerKind.cameraUnavailable;

    final optionsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildOptionCard(
          isDark: isDark,
          cardColor: cardColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
          icon: LucideIcons.camera,
          iconBg: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
          iconColor: primaryColor,
          title: 'Take a Photo',
          subtitle: 'Capture a prescription, report or other medical document.',
          disabled: _atMaxLimit || cameraBlocked,
          onTap: _onTapCamera,
        ),
        const SizedBox(height: 10),
        _buildOptionCard(
          isDark: isDark,
          cardColor: cardColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
          icon: LucideIcons.image,
          iconBg: isDark ? const Color(0xFF13263E) : const Color(0xFFDBEAFE),
          iconColor:
              isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
          title: 'Photo Gallery',
          subtitle: 'Choose medical document images from your device.',
          disabled: _atMaxLimit,
          onTap: _onTapGallery,
        ),
        const SizedBox(height: 10),
        _buildOptionCard(
          isDark: isDark,
          cardColor: cardColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
          icon: LucideIcons.folderUp,
          iconBg: isDark ? const Color(0xFF23193D) : const Color(0xFFEDE9FE),
          iconColor:
              isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
          title: 'Browse Files',
          subtitle: 'Select PDF documents or images from your device.',
          disabled: _atMaxLimit,
          onTap: _onTapBrowseFiles,
        ),
      ],
    );

    final manageAction = _atMaxLimit
        ? Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor:
                      isDark ? AppColors.darkBackground : Colors.white,
                ),
                onPressed: () {
                  Navigator.of(context).pop(
                    const AddDocumentsSheetResult(
                      manageDocumentsRequested: true,
                    ),
                  );
                },
                child: const Text('Manage Documents'),
              ),
            ),
          )
        : const SizedBox.shrink();

    final cancelBtn = SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: borderColor),
        ),
        onPressed: _cancelSheet,
        child: const Text('Cancel'),
      ),
    );

    if (isTablet) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (banner != null) ...[
            banner,
            const SizedBox(height: 14),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 11, child: optionsColumn),
              const SizedBox(width: 16),
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    quotaCard,
                    const SizedBox(height: 12),
                    formatsBlock,
                    const SizedBox(height: 12),
                    privacyBox,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          manageAction,
          cancelBtn,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null &&
            _bannerKind != AddDocumentsBannerKind.maxReached) ...[
          banner,
          const SizedBox(height: 12),
        ],
        quotaCard,
        if (_bannerKind == AddDocumentsBannerKind.maxReached &&
            banner != null) ...[
          const SizedBox(height: 12),
          banner,
        ],
        const SizedBox(height: 12),
        optionsColumn,
        const SizedBox(height: 14),
        formatsBlock,
        const SizedBox(height: 14),
        privacyBox,
        const SizedBox(height: 14),
        manageAction,
        cancelBtn,
      ],
    );
  }

  Widget _buildCameraPermissionPrompt({
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.camera, color: primaryColor, size: 26),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Allow camera access',
          textAlign: TextAlign.center,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Healora needs camera access to capture medical documents when you choose to.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 22),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: _onAllowCameraContinue,
          child: const Text('Continue'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide(color: borderColor)),
          onPressed: _onDenyCamera,
          child: const Text('Not Now'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () =>
              setState(() => _phase = _AddDocumentsPhase.selector),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildNativeCameraWaiting({
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF103132) : const Color(0xFFF0FDFA),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E4442)
                      : const Color(0xFFCCFBF1),
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.camera, color: primaryColor, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                'Waiting for system permission...',
                textAlign: TextAlign.center,
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Select Allow on the operating system prompt to open the document camera.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF131E30) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  "System dialog active · Tap 'Allow' to use camera and scan documents",
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide(color: borderColor)),
          onPressed: _onDenyCamera,
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildHandoffView({
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
    required IconData icon,
    required Color accentColor,
    required Color boxBg,
    required Color boxBorder,
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildQuotaCard(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: boxBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: boxBorder),
          ),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accentColor, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide(color: borderColor)),
          onPressed: () {
            setState(() {
              _phase = _AddDocumentsPhase.selector;
              _bannerKind = _deriveDefaultBanner();
            });
          },
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildMultiReviewBody({
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color cardColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final totalMb =
        _pendingCandidates.fold<double>(0.0, (s, f) => s + f.sizeMb);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildQuotaCard(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        ),
        const SizedBox(height: 12),
        Container(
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
                      'Selected from device (${_pendingCandidates.length})',
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${totalMb.toStringAsFixed(1)} MB total',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final f in _pendingCandidates)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        f.isPdf
                            ? Icons.picture_as_pdf_outlined
                            : LucideIcons.image,
                        size: 18,
                        color: f.isPdf ? AppColors.error : primaryColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        f.sizeLabel,
                        style: textTheme.labelSmall?.copyWith(
                          color: subtleText,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: _runValidatingFromReview,
          child: Text(
            'Add ${_pendingCandidates.length} Document${_pendingCandidates.length == 1 ? '' : 's'}',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide(color: borderColor)),
          onPressed: () {
            _pendingCandidates.clear();
            setState(() => _phase = _AddDocumentsPhase.selector);
          },
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildValidatingBody({
    required bool isDark,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final total = _pendingCandidates.isEmpty ? 1 : _pendingCandidates.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF103132) : const Color(0xFFF0FDFA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E4442)
                          : const Color(0xFFCCFBF1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.shieldCheck,
                      color: primaryColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preparing your documents',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Checking file format and sizes...',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _validationProgress.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: isDark
                      ? const Color(0xFF1E3A3B)
                      : const Color(0xFFCCFBF1),
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Checking $_validatingFileName...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ),
                  Text(
                    '$_validationIndex of $total files',
                    style: textTheme.labelSmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: () =>
              setState(() => _phase = _AddDocumentsPhase.selector),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildAcceptedSummaryBody({
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final addedCount = _newlyAccepted.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildQuotaCard(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E3330) : const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF10B981).withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                color: Color(0xFF10B981),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$addedCount document${addedCount == 1 ? '' : 's'} added',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFFA7F3D0)
                            : const Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'All selected files passed local format and size checks and are ready in your draft.',
                      style: textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? const Color(0xFFA7F3D0).withValues(alpha: 0.88)
                            : const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: _finishWithAccepted,
          child: const Text('Done'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide(color: borderColor)),
          onPressed: _cancelSheet,
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildPartialSummaryBody({
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final addedCount = _newlyAccepted.length;
    final rejectedCount = _rejected.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildQuotaCard(
          isDark: isDark,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
          textTheme: textTheme,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF33260E) : AppColors.warningBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.warning.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.triangleAlert,
                    color: AppColors.warningText,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$addedCount document${addedCount == 1 ? '' : 's'} added',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? const Color(0xFFFDE68A)
                                : AppColors.warningText,
                          ),
                        ),
                        Text(
                          '$rejectedCount document${rejectedCount == 1 ? '' : 's'} could not be added',
                          style: textTheme.bodySmall?.copyWith(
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
              const SizedBox(height: 10),
              for (final r in _rejected)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF35181C) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : AppColors.errorText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        r.reason,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : AppColors.errorText,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                onPressed: _atMaxLimit
                    ? null
                    : () => setState(() {
                          _bannerKind = _deriveDefaultBanner();
                          _phase = _AddDocumentsPhase.selector;
                        }),
                child: const Text('Choose More Files'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor:
                      isDark ? AppColors.darkBackground : Colors.white,
                ),
                onPressed: _finishWithAccepted,
                child: const Text('Done'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(side: BorderSide(color: borderColor)),
          onPressed: _cancelSheet,
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildSessionExpiredBody({
    required bool isDark,
    required Color primaryColor,
    required TextTheme textTheme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _alertBox(
          isDark: isDark,
          isWarning: false,
          icon: LucideIcons.lockKeyhole,
          title: 'Session expired',
          body:
              'Please sign in again to continue managing your medical records.',
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
          ),
          onPressed: () {
            Navigator.of(context).pop(
              const AddDocumentsSheetResult(signInRequested: true),
            );
          },
          child: const Text('Sign In Again'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _cancelSheet,
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

Future<List<UploadDraftFile>?> showSampleDeviceFilesDialog(
  BuildContext context, {
  required List<UploadDraftFile> existing,
}) async {
  final selected = <String>{};
  var showEdgeSamples = false;

  const edgeSamples = [
    UploadDraftFile(
      id: 'edge-zip',
      name: 'records_archive.zip',
      extensionLabel: 'ZIP',
      sizeMb: 2.2,
    ),
    UploadDraftFile(
      id: 'edge-oversize-11',
      name: 'mri_full_scan.pdf',
      extensionLabel: 'PDF',
      sizeMb: 11.2,
    ),
    UploadDraftFile(
      id: 'edge-oversize-14',
      name: 'mri_scan_bundle.pdf',
      extensionLabel: 'PDF',
      sizeMb: 14.4,
    ),
  ];

  return showModalBottomSheet<List<UploadDraftFile>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(ctx).textTheme;

        final allSamples = [
          ...kSampleLibraryFiles,
          if (showEdgeSamples) ...edgeSamples,
        ];

        Widget sampleTile(UploadDraftFile sample) {
          final isPicked = selected.contains(sample.id);
          return InkWell(
            onTap: () {
              setModalState(() {
                if (isPicked) {
                  selected.remove(sample.id);
                } else {
                  selected.add(sample.id);
                }
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isPicked
                    ? (isDark
                        ? const Color(0xFF103132)
                        : const Color(0xFFF0FDFA))
                    : surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isPicked ? primaryColor : borderColor,
                  width: isPicked ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    sample.isPdf
                        ? Icons.picture_as_pdf_outlined
                        : LucideIcons.image,
                    color: sample.isPdf ? AppColors.error : primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sample.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${sample.extensionLabel} • ${sample.sizeLabel}',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isPicked
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isPicked ? primaryColor : subtleText,
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Device Files & Downloads',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Select one or more sample files or pick from device.',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                    ),
                    onPressed: () async {
                      try {
                        final picker = ImagePicker();
                        final picked = await picker.pickImage(
                          source: ImageSource.gallery,
                        );
                        if (picked != null && ctx.mounted) {
                          final rawBytes = await picked.readAsBytes();
                          final sizeMb = (rawBytes.length / (1024 * 1024))
                              .clamp(0.05, 15.0);
                          final ext = picked.name.contains('.')
                              ? picked.name.split('.').last.toUpperCase()
                              : 'JPG';
                          Navigator.of(ctx).pop([
                            UploadDraftFile(
                              id: 'dev-${DateTime.now().millisecondsSinceEpoch}',
                              name: picked.name,
                              extensionLabel: ext,
                              sizeMb: sizeMb,
                              bytes: rawBytes,
                            ),
                          ]);
                        }
                      } catch (_) {}
                    },
                    icon: const Icon(LucideIcons.folderUp, size: 17),
                    label: const Text('Pick Real Image from Device'),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'SAMPLE MEDICAL FILES',
                          style: textTheme.labelSmall?.copyWith(
                            color: subtleText,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => setModalState(
                          () => showEdgeSamples = !showEdgeSamples,
                        ),
                        child: Text(
                          showEdgeSamples ? 'Hide edge cases' : 'Test edge cases',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final s in allSamples) sampleTile(s),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                    ),
                    onPressed: selected.isEmpty
                        ? null
                        : () {
                            final chosen = allSamples
                                .where((s) => selected.contains(s.id))
                                .toList();
                            Navigator.of(ctx).pop(chosen);
                          },
                    child: Text(
                      selected.isEmpty
                          ? 'Select Files'
                          : 'Continue (${selected.length})',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<bool?> showCameraPermissionDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (dialogCtx) {
      final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(dialogCtx).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(dialogCtx).textTheme;

      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF103132)
                      : const Color(0xFFCCFBF1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.camera,
                  color: primaryColor,
                  size: 24,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Allow camera access',
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Healora uses your camera to capture medical documents when you choose to.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: const Text('Continue'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Not Now'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<List<UploadDraftFile>?> showPhotoGallerySelectorSheet(
  BuildContext context, {
  int maxSelectable = 5,
}) async {
  final galleryItems = kSampleLibraryFiles
      .where((f) => !f.isPdf)
      .toList();
  final selectedIds = <String>{};
  final limit = maxSelectable.clamp(1, 5);

  return showModalBottomSheet<List<UploadDraftFile>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(ctx).textTheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Photo Gallery',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${selectedIds.length} selected • Select up to $limit image${limit == 1 ? '' : 's'}',
                            style: textTheme.bodySmall?.copyWith(
                              color:
                                  Theme.of(ctx).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor:
                            isDark ? AppColors.darkBackground : Colors.white,
                        minimumSize: const Size(80, 36),
                      ),
                      onPressed: selectedIds.isEmpty
                          ? null
                          : () {
                              final picked = galleryItems
                                  .where((g) => selectedIds.contains(g.id))
                                  .toList();
                              Navigator.of(ctx).pop(picked);
                            },
                      child: Text('Add (${selectedIds.length})'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: galleryItems.length,
                  itemBuilder: (_, idx) {
                    final item = galleryItems[idx];
                    final isSel = selectedIds.contains(item.id);
                    final orderIndex = isSel
                        ? selectedIds.toList().indexOf(item.id) + 1
                        : null;
                    return InkWell(
                      onTap: () => setModalState(() {
                        if (isSel) {
                          selectedIds.remove(item.id);
                        } else if (selectedIds.length < limit) {
                          selectedIds.add(item.id);
                        }
                      }),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isDark
                                  ? const Color(0xFF103132)
                                  : const Color(0xFFF0FDFA))
                              : surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel ? primaryColor : borderColor,
                            width: isSel ? 2 : 1,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.image,
                                    color: primaryColor,
                                    size: 26,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (orderIndex != null)
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: primaryColor,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '$orderIndex',
                                    style: TextStyle(
                                      color: isDark
                                          ? AppColors.darkBackground
                                          : Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final picker = ImagePicker();
                      final img = await picker.pickImage(
                        source: ImageSource.gallery,
                      );
                      if (img != null && ctx.mounted) {
                        final rawBytes = await img.readAsBytes();
                        final sizeMb =
                            (rawBytes.length / (1024 * 1024)).clamp(0.05, 15.0);
                        final ext = img.name.contains('.')
                            ? img.name.split('.').last.toUpperCase()
                            : 'JPG';
                        Navigator.of(ctx).pop([
                          UploadDraftFile(
                            id: 'gal-${DateTime.now().millisecondsSinceEpoch}',
                            name: img.name,
                            extensionLabel: ext,
                            sizeMb: sizeMb,
                            bytes: rawBytes,
                          ),
                        ]);
                      }
                    } catch (_) {}
                  },
                  icon: const Icon(LucideIcons.image, size: 17),
                  label: const Text('Choose Photo from Device'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

void showAttachmentPreviewModal(
  BuildContext context,
  UploadDraftFile file,
) {
  var zoom = 100;
  var page = 1;
  var turns = 0;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: file.isPdf ? null : const Color(0xFF0B141A),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark =
            !file.isPdf || Theme.of(ctx).brightness == Brightness.dark;
        final fg = isDark ? Colors.white : AppColors.textPrimary;
        final subtle = isDark ? Colors.white70 : AppColors.textSecondary;

        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      color: fg,
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            file.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            file.isPdf
                                ? 'Page $page of ${file.pageCount} • $zoom%'
                                : '${file.extensionLabel} • ${file.sizeLabel} • $zoom%',
                            style: TextStyle(color: subtle, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: RotatedBox(
                    quarterTurns: turns,
                    child: Container(
                      margin: const EdgeInsets.all(24),
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                file.isPdf
                                    ? 'Metro Diagnostics Lab'
                                    : 'Medical Clinic',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Text(
                                '12 Dec 2026',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            file.isPdf
                                ? 'Complete Blood Count (CBC) — Page $page'
                                : 'Clinical Document Preview',
                            style: const TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            file.isPdf
                                ? 'Hemoglobin: 14.2 g/dL\nWBC Count: 6,800 /µL\nPlatelets: 245,000 /µL'
                                : 'File: ${file.name}\nSize: ${file.sizeLabel}',
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          color: fg,
                          onPressed: zoom > 75
                              ? () => setModalState(() => zoom -= 25)
                              : null,
                          icon: const Icon(LucideIcons.zoomOut, size: 18),
                        ),
                        Text(
                          '$zoom%',
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          color: fg,
                          onPressed: zoom < 150
                              ? () => setModalState(() => zoom += 25)
                              : null,
                          icon: const Icon(LucideIcons.zoomIn, size: 18),
                        ),
                      ],
                    ),
                    if (file.isPdf)
                      Row(
                        children: [
                          IconButton(
                            color: fg,
                            onPressed: page > 1
                                ? () => setModalState(() => page -= 1)
                                : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Text(
                            '$page / ${file.pageCount}',
                            style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            color: fg,
                            onPressed: page < file.pageCount
                                ? () => setModalState(() => page += 1)
                                : null,
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white30),
                              minimumSize: const Size(0, 38),
                            ),
                            onPressed: () =>
                                setModalState(() => turns = (turns + 1) % 4),
                            icon: const Icon(LucideIcons.rotateCw, size: 15),
                            label: const Text('Rotate'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 38),
                            ),
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

String _recordCategorySubtitle(RecordCategory cat) {
  return switch (cat) {
    RecordCategory.labResult => 'Blood tests, pathology, and diagnostic panels',
    RecordCategory.prescription =>
      'Doctor prescriptions and medication plans',
    RecordCategory.imaging => 'X-rays, MRI, CT scans, and ultrasounds',
    RecordCategory.dischargeSummary =>
      'Hospital discharge and inpatient reports',
    RecordCategory.visitSummary => 'Visit summaries and physician notes',
    RecordCategory.vaccination => 'Immunization and vaccine records',
    RecordCategory.healthCheckup => 'Annual wellness and preventive panels',
    RecordCategory.vitals => 'Blood pressure, glucose, and vital readings',
    RecordCategory.medicalCertificate =>
      'Fitness, leave, and clinical certificates',
    RecordCategory.other => 'Other supporting medical documents',
  };
}

Future<RecordCategory?> showSelectRecordCategorySheet(
  BuildContext context, {
  RecordCategory? current,
}) {
  var q = '';
  RecordCategory? draft = current;
  return showModalBottomSheet<RecordCategory>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(ctx).textTheme;
        final filtered = browseDocumentCategories
            .where(
              (c) =>
                  c.label.toLowerCase().contains(q.trim().toLowerCase()) ||
                  _recordCategorySubtitle(c)
                      .toLowerCase()
                      .contains(q.trim().toLowerCase()),
            )
            .toList();

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select Record Category',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Choose the category that best describes your documents.',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setModalState(() => q = v),
                  decoration: const InputDecoration(
                    hintText: 'Search categories',
                    prefixIcon: Icon(LucideIcons.search, size: 17),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: filtered.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Text(
                            'No matching categories found.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        )
                      : ListView(
                          shrinkWrap: true,
                          children: [
                            for (final cat in filtered)
                              Builder(
                                builder: (_) {
                                  final visual = recordCategoryVisual(
                                    cat,
                                    isDark: isDark,
                                  );
                                  final isSel = cat == draft;
                                  return InkWell(
                                    onTap: () =>
                                        setModalState(() => draft = cat),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? (isDark
                                                ? const Color(0xFF103132)
                                                : const Color(0xFFF0FDFA))
                                            : surfaceColor,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isSel
                                              ? primaryColor
                                              : borderColor,
                                          width: isSel ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: visual.tint,
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                            ),
                                            child: Icon(
                                              visual.icon,
                                              color: visual.accent,
                                              size: 18,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  cat.label,
                                                  style: textTheme.titleSmall
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                Text(
                                                  _recordCategorySubtitle(cat),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                    color: subtleText,
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(
                                            isSel
                                                ? Icons.radio_button_checked_rounded
                                                : Icons.radio_button_off_rounded,
                                            color: isSel
                                                ? primaryColor
                                                : subtleText,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                        ),
                        onPressed: draft == null
                            ? null
                            : () => Navigator.of(ctx).pop(draft),
                        child: const Text('Apply Category'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Date selector modal supporting both visual calendar grid and manual DD/MM/YYYY entry
/// plus `Today` quick jump and future-date rejection feedback.
Future<DateTime?> showSelectRecordDateSheet(
  BuildContext context, {
  DateTime? initialDate,
}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  var selected = initialDate != null
      ? DateTime(initialDate.year, initialDate.month, initialDate.day)
      : today;
  var displayMonth = DateTime(selected.year, selected.month);
  var manualMode = false;
  final manualController = TextEditingController(
    text:
        '${selected.day.toString().padLeft(2, '0')}/${selected.month.toString().padLeft(2, '0')}/${selected.year}',
  );
  String? manualError;

  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  return showModalBottomSheet<DateTime>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(ctx).textTheme;

        final daysInMonth = DateUtils.getDaysInMonth(
          displayMonth.year,
          displayMonth.month,
        );
        final firstWeekday =
            DateTime(displayMonth.year, displayMonth.month, 1).weekday % 7;

        void syncManualFromDate(DateTime d) {
          manualController.text =
              '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
        }

        void submitManual() {
          final raw = manualController.text.trim();
          final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(raw);
          if (m == null) {
            setModalState(() => manualError = 'Use DD/MM/YYYY format.');
            return;
          }
          final day = int.parse(m.group(1)!);
          final mon = int.parse(m.group(2)!);
          final yr = int.parse(m.group(3)!);
          if (mon < 1 || mon > 12 || day < 1 || yr < 1900) {
            setModalState(() => manualError = 'Enter a valid calendar date.');
            return;
          }
          final maxD = DateUtils.getDaysInMonth(yr, mon);
          if (day > maxD) {
            setModalState(() => manualError = 'Invalid day for month.');
            return;
          }
          final parsed = DateTime(yr, mon, day);
          if (parsed.isAfter(today)) {
            Navigator.of(ctx).pop(parsed);
            return;
          }
          Navigator.of(ctx).pop(parsed);
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        manualMode ? 'Enter Record Date' : 'Select Record Date',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip:
                          manualMode ? 'Switch to calendar' : 'Type date manually',
                      onPressed: () => setModalState(() {
                        manualMode = !manualMode;
                        manualError = null;
                      }),
                      icon: Icon(
                        manualMode
                            ? LucideIcons.calendar
                            : Icons.edit_calendar_outlined,
                        size: 19,
                        color: primaryColor,
                      ),
                    ),
                    if (!manualMode)
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            selected = today;
                            displayMonth = DateTime(today.year, today.month);
                            syncManualFromDate(today);
                          });
                        },
                        child: Text(
                          'Today',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (manualMode) ...[
                  Text(
                    'Date (DD/MM/YYYY)',
                    style: textTheme.labelMedium?.copyWith(
                      color: subtleText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: manualController,
                    autofocus: true,
                    keyboardType: TextInputType.datetime,
                    onChanged: (_) {
                      if (manualError != null) {
                        setModalState(() => manualError = null);
                      }
                    },
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: surfaceColor,
                      hintText: '12/12/2026',
                      prefixIcon: const Icon(LucideIcons.calendar, size: 17),
                      errorText: manualError,
                    ),
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => setModalState(() {
                          displayMonth = DateTime(
                            displayMonth.year,
                            displayMonth.month - 1,
                          );
                        }),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Text(
                        '${months[displayMonth.month - 1]} ${displayMonth.year}',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        onPressed: () => setModalState(() {
                          displayMonth = DateTime(
                            displayMonth.year,
                            displayMonth.month + 1,
                          );
                        }),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final w in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                        Text(
                          w,
                          style: textTheme.labelSmall?.copyWith(
                            color: subtleText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      childAspectRatio: 1.1,
                    ),
                    itemCount: firstWeekday + daysInMonth,
                    itemBuilder: (_, idx) {
                      if (idx < firstWeekday) return const SizedBox.shrink();
                      final day = idx - firstWeekday + 1;
                      final dt = DateTime(
                        displayMonth.year,
                        displayMonth.month,
                        day,
                      );
                      final isSel = dt == selected;
                      final isFuture = dt.isAfter(today);
                      return InkWell(
                        onTap: () => setModalState(() {
                          selected = dt;
                          syncManualFromDate(dt);
                        }),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSel
                                ? (isFuture ? AppColors.error : primaryColor)
                                : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$day',
                            style: TextStyle(
                              fontWeight:
                                  isSel ? FontWeight.w800 : FontWeight.w500,
                              color: isSel
                                  ? (isDark
                                      ? AppColors.darkBackground
                                      : Colors.white)
                                  : (isFuture ? subtleText.withValues(alpha: 0.45) : null),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                        ),
                        onPressed: manualMode
                            ? submitManual
                            : () => Navigator.of(ctx).pop(selected),
                        child: const Text('Confirm'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<bool> showRemoveAttachmentConfirmSheet(
  BuildContext context,
  String fileName,
) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(ctx).textTheme;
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
                  LucideIcons.trash2,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Remove attachment?',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$fileName will be removed from this draft. Your original file stays on your device.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: borderColor),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Keep File'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Remove'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return res == true;
}

Future<bool> showDiscardDraftConfirmSheet(BuildContext context) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(ctx).textTheme;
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
                'Discard medical record?',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your entered details and unsaved documents will be removed from this draft. Your original files will not be deleted.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: borderColor),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Keep Editing'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Discard Draft'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return res == true;
}

Future<bool> showSessionExpiredModal(BuildContext context) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(ctx).textTheme;
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(22),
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
                  LucideIcons.lockKeyhole,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Session expired',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'For your privacy, please sign in again before saving this medical record.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Sign In Again'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return res == true;
}
