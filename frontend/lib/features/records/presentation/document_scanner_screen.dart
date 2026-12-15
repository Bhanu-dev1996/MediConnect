import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/records/presentation/preview_documents_helpers.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';

enum _ScannerMode {
  initializing,
  viewfinder,
  reviewCapture,
  capturedList,
  errorState,
}

enum _ScannerFlashMode { auto, on, off }

enum _ScannerEnhancement { original, grayscale, bwCrisp }

enum _ScannerErrorKind {
  fileSizeExceeded,
  duplicateDocument,
  cameraDenied,
  cameraPermanentlyDenied,
  cameraUnavailable,
  captureFailure,
  sessionPaused,
}

class DocumentScannerResult {
  const DocumentScannerResult({
    this.capturedFiles = const [],
    this.switchToGallery = false,
    this.switchToFiles = false,
    this.cameraDenied = false,
  });

  final List<UploadDraftFile> capturedFiles;
  final bool switchToGallery;
  final bool switchToFiles;
  final bool cameraDenied;
}

Future<DocumentScannerResult?> showDocumentScannerSheet(
  BuildContext context, {
  int existingCount = 0,
  List<UploadDraftFile> existingFiles = const [],
  bool isOffline = false,
}) {
  return showModalBottomSheet<DocumentScannerResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF0B1424),
    builder: (_) => _DocumentScannerView(
      existingCount: existingCount,
      existingFiles: existingFiles,
      isOffline: isOffline,
    ),
  );
}

class _CapturedPageItem {
  const _CapturedPageItem({
    required this.draft,
    required this.enhancement,
  });

  final UploadDraftFile draft;
  final _ScannerEnhancement enhancement;
}

class _DocumentScannerView extends StatefulWidget {
  const _DocumentScannerView({
    required this.existingCount,
    required this.existingFiles,
    required this.isOffline,
  });

  final int existingCount;
  final List<UploadDraftFile> existingFiles;
  final bool isOffline;

  @override
  State<_DocumentScannerView> createState() => _DocumentScannerViewState();
}

class _DocumentScannerViewState extends State<_DocumentScannerView> {
  static const int _maxTotalAttachments = 5;

  _ScannerMode _mode = _ScannerMode.initializing;
  _ScannerFlashMode _flash = _ScannerFlashMode.auto;
  _ScannerEnhancement _pendingEnhancement = _ScannerEnhancement.original;
  _ScannerErrorKind _errorKind = _ScannerErrorKind.captureFailure;

  double _zoomLevel = 1.0;
  double _reviewScale = 1.0;
  bool _altHint = false;
  bool _autoEdgeAligned = false;
  String _pendingCropAspect = 'Original';
  bool _isProcessingCapture = false;
  bool _combineToPdf = false;
  bool _disposed = false;
  int _nextDocCounter = 1;

  Offset? _focusPoint;
  UploadDraftFile? _pendingDraft;
  final List<_CapturedPageItem> _captured = [];

  int get _totalOccupied => widget.existingCount + _captured.length;
  int get _remainingSlots =>
      (_maxTotalAttachments - _totalOccupied).clamp(0, _maxTotalAttachments);
  bool get _atMaxLimit => _remainingSlots <= 0;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted && !_disposed && _mode == _ScannerMode.initializing) {
        setState(() => _mode = _ScannerMode.viewfinder);
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _cycleFlash() {
    setState(() {
      switch (_flash) {
        case _ScannerFlashMode.auto:
          _flash = _ScannerFlashMode.on;
        case _ScannerFlashMode.on:
          _flash = _ScannerFlashMode.off;
        case _ScannerFlashMode.off:
          _flash = _ScannerFlashMode.auto;
      }
    });
  }

  void _onTapFocus(TapDownDetails details) {
    setState(() => _focusPoint = details.localPosition);
    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (mounted && !_disposed) {
        setState(() => _focusPoint = null);
      }
    });
  }

  Future<void> _captureSimulatedFrame() async {
    if (_atMaxLimit || _isProcessingCapture) return;
    setState(() => _isProcessingCapture = true);
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted || _disposed) return;

    final seq = _nextDocCounter;
    final draft = UploadDraftFile(
      id: 'scan-${DateTime.now().millisecondsSinceEpoch}-$seq',
      name: 'captured_doc_$seq.jpg',
      extensionLabel: 'JPG',
      sizeMb: seq == 1 ? 1.2 : (seq == 2 ? 1.1 : 0.78),
    );
    setState(() {
      _isProcessingCapture = false;
      _pendingDraft = draft;
      _pendingEnhancement = _ScannerEnhancement.original;
      _reviewScale = 1.0;
      _mode = _ScannerMode.reviewCapture;
    });
  }

  Future<void> _captureFromDeviceCamera() async {
    if (_atMaxLimit || _isProcessingCapture) return;
    try {
      final picker = ImagePicker();
      final img = await picker.pickImage(source: ImageSource.camera);
      if (img == null || !mounted || _disposed) return;
      final bytes = await img.length();
      final sizeMb = (bytes / (1024 * 1024)).clamp(0.1, 15.0);
      final ext = img.name.contains('.')
          ? img.name.split('.').last.toUpperCase()
          : 'JPG';
      setState(() {
        _pendingDraft = UploadDraftFile(
          id: 'cam-real-${DateTime.now().millisecondsSinceEpoch}',
          name: img.name,
          extensionLabel: ext,
          sizeMb: sizeMb,
        );
        _pendingEnhancement = _ScannerEnhancement.original;
        _reviewScale = 1.0;
        _mode = _ScannerMode.reviewCapture;
      });
    } catch (_) {
      if (!mounted || _disposed) return;
      setState(() {
        _errorKind = _ScannerErrorKind.cameraUnavailable;
        _mode = _ScannerMode.errorState;
      });
    }
  }

  void _acceptPendingCapture() {
    final draft = _pendingDraft;
    if (draft == null) return;

    if (draft.sizeMb > 10.0) {
      setState(() {
        _errorKind = _ScannerErrorKind.fileSizeExceeded;
        _mode = _ScannerMode.errorState;
      });
      return;
    }

    final existingNames = <String>{
      ...widget.existingFiles.map((f) => f.name.trim().toLowerCase()),
      ..._captured.map((c) => c.draft.name.trim().toLowerCase()),
    };
    if (existingNames.contains(draft.name.trim().toLowerCase())) {
      setState(() {
        _errorKind = _ScannerErrorKind.duplicateDocument;
        _mode = _ScannerMode.errorState;
      });
      return;
    }

    setState(() {
      _captured.add(
        _CapturedPageItem(
          draft: draft.copyWith(cropAspect: _pendingCropAspect),
          enhancement: _pendingEnhancement,
        ),
      );
      _nextDocCounter += 1;
      _pendingDraft = null;
      _pendingCropAspect = 'Original';
      _mode = _ScannerMode.viewfinder;
    });
  }

  Future<void> _confirmRetake() async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(sheetCtx).textTheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Retake this photo?',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'This unaccepted photo will be discarded so you can capture it again. Previously accepted captures stay safe.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(false),
                        child: const Text('Keep Reviewing'),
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
                        onPressed: () => Navigator.of(sheetCtx).pop(true),
                        child: const Text('Retake Photo'),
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
    if (confirmed == true && mounted) {
      setState(() {
        _pendingDraft = null;
        _mode = _ScannerMode.viewfinder;
      });
    }
  }

  Future<void> _confirmRemoveCapturedAt(int index) async {
    final target = _captured[index].draft;
    final confirmed = await showModalBottomSheet<bool>(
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Remove captured document?',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${target.name} will be removed, freeing 1 attachment slot.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(false),
                        child: const Text('Keep'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(true),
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
    if (confirmed == true && mounted) {
      setState(() {
        _captured.removeAt(index);
        if (_captured.length < 2) _combineToPdf = false;
      });
    }
  }

  Future<void> _handleClosePressed() async {
    if (_captured.isEmpty) {
      Navigator.of(context).pop(const DocumentScannerResult());
      return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final textTheme = Theme.of(sheetCtx).textTheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Discard captured documents?',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Documents captured in this camera session will be removed. Previously added record attachments will not be affected.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop('discard'),
                  child: const Text('Discard Captures'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop('add'),
                  child: const Text('Add Captured Documents'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop('keep'),
                  child: const Text('Keep Capturing'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null || action == 'keep') return;
    if (action == 'discard') {
      Navigator.of(context).pop(const DocumentScannerResult());
    } else if (action == 'add') {
      _finishWithCaptures();
    }
  }

  void _showReadabilityChecklist() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final textTheme = Theme.of(sheetCtx).textTheme;
        const checks = [
          'All document corners are visible.',
          'Text is readable.',
          'No important content is cut off.',
          'Lighting is sufficient.',
          'Reflections do not cover the text.',
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Check document readability',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final item in checks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: primaryColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(item, style: textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Got It'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _finishWithCaptures() {
    if (_captured.isEmpty) {
      Navigator.of(context).pop(const DocumentScannerResult());
      return;
    }

    if (_combineToPdf && _captured.length >= 2) {
      final totalMb = _captured.fold<double>(
        0.0,
        (sum, c) => sum + c.draft.sizeMb,
      );
      Navigator.of(context).pop(
        DocumentScannerResult(
          capturedFiles: [
            UploadDraftFile(
              id: 'scan-pdf-${DateTime.now().millisecondsSinceEpoch}',
              name: 'scanned_prescription_${_captured.length}pages.pdf',
              extensionLabel: 'PDF',
              sizeMb: double.parse(totalMb.toStringAsFixed(1)),
              pageCount: _captured.length,
            ),
          ],
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      DocumentScannerResult(
        capturedFiles: _captured.map((c) => c.draft).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (_mode) {
      case _ScannerMode.initializing:
        return _buildInitializingScreen();
      case _ScannerMode.viewfinder:
        return _buildViewfinderScreen();
      case _ScannerMode.reviewCapture:
        return _buildReviewCaptureScreen();
      case _ScannerMode.capturedList:
        return _buildCapturedListScreen();
      case _ScannerMode.errorState:
        return _buildErrorScreen();
    }
  }

  Widget _buildTopBar({
    required String title,
    required String subtitle,
    bool showFlash = true,
  }) {
    final flashLabel = switch (_flash) {
      _ScannerFlashMode.auto => 'Auto',
      _ScannerFlashMode.on => 'On',
      _ScannerFlashMode.off => 'Off',
    };
    final flashIcon = switch (_flash) {
      _ScannerFlashMode.auto => Icons.flash_auto_rounded,
      _ScannerFlashMode.on => Icons.flash_on_rounded,
      _ScannerFlashMode.off => Icons.flash_off_rounded,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          InkWell(
            onTap: _handleClosePressed,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF172235),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white12),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          if (showFlash)
            InkWell(
              onTap: _cycleFlash,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF172235),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      flashIcon,
                      size: 15,
                      color: _flash == _ScannerFlashMode.off
                          ? Colors.white54
                          : AppColors.secondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      flashLabel,
                      style: TextStyle(
                        color: _flash == _ScannerFlashMode.off
                            ? Colors.white70
                            : AppColors.secondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const SizedBox(width: 36),
        ],
      ),
    );
  }

  Widget _buildInitializingScreen() {
    return Container(
      color: const Color(0xFF0B1424),
      child: SafeArea(
        child: Column(
          children: [
            _buildTopBar(title: 'Scan Document', subtitle: 'Initializing'),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: const BoxDecoration(
                          color: Color(0xFF122638),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.camera,
                          color: AppColors.secondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Preparing camera...',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Please wait while the camera starts.',
                        style: TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSampleDocumentCard({
    _ScannerEnhancement enhancement = _ScannerEnhancement.original,
  }) {
    final bg = switch (enhancement) {
      _ScannerEnhancement.original => Colors.white,
      _ScannerEnhancement.grayscale => const Color(0xFFF3F4F6),
      _ScannerEnhancement.bwCrisp => const Color(0xFFFAFAFA),
    };
    final headingColor = enhancement == _ScannerEnhancement.original
        ? const Color(0xFF0F766E)
        : const Color(0xFF111827);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: enhancement == _ScannerEnhancement.bwCrisp
              ? Colors.black26
              : Colors.transparent,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'City Care Clinic',
                  style: TextStyle(
                    color: headingColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const Text(
                '14 Dec 2026',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Dr. Rohan Patel — General Medicine',
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Patient: Aarav Sharma (Sample)',
            style: TextStyle(color: Color(0xFF475569), fontSize: 11),
          ),
          const SizedBox(height: 6),
          Text(
            '1. Tab. Amoxicillin 500mg — Twice daily (5 days)\n2. Tab. Paracetamol 650mg — As needed for fever',
            style: TextStyle(
              color: enhancement == _ScannerEnhancement.bwCrisp
                  ? Colors.black
                  : const Color(0xFF1E293B),
              fontSize: 11.5,
              height: 1.5,
              fontWeight: enhancement == _ScannerEnhancement.bwCrisp
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
          const SizedBox(height: 24),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rx #HL-2048',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5),
              ),
              Text(
                'Sample Document',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildViewfinderScreen() {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;
    final currentDocIdx = math.min(_totalOccupied + 1, _maxTotalAttachments);

    final hintBanner = InkWell(
      onTap: () => setState(() {
        if (!_altHint && !_autoEdgeAligned) {
          _altHint = true;
        } else if (_altHint) {
          _altHint = false;
          _autoEdgeAligned = true;
        } else {
          _autoEdgeAligned = false;
        }
      }),
      onLongPress: _showReadabilityChecklist,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _autoEdgeAligned
              ? const Color(0xFF102A2E)
              : const Color(0xFF162235),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _autoEdgeAligned
                ? AppColors.secondary.withValues(alpha: 0.45)
                : Colors.white10,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(
                    _autoEdgeAligned
                        ? 'Document edges aligned.'
                        : _altHint
                            ? 'Include all document corners.'
                            : 'Position your document inside the frame.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _autoEdgeAligned
                        ? 'Hold steady for automatic capture.'
                        : _altHint
                            ? 'Avoid shadows and reflections for clear text.'
                            : 'Keep the document flat and ensure all text is visible.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Readability checklist',
              onPressed: _showReadabilityChecklist,
              icon: const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.secondary,
              ),
            ),
          ],
        ),
      ),
    );

    final frameWidget = GestureDetector(
      onTapDown: _onTapFocus,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0E1A2B),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AnimatedScale(
                  scale: _zoomLevel > 1.5 ? 1.18 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  child: _buildSampleDocumentCard(),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _ScannerCornerBracketsPainter(
                    color: AppColors.secondary,
                  ),
                ),
              ),
            ),
            if (_focusPoint != null)
              Positioned(
                left: (_focusPoint!.dx - 27).clamp(8.0, 260.0),
                top: (_focusPoint!.dy - 27).clamp(8.0, 260.0),
                child: IgnorePointer(
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.secondary,
                        width: 1.8,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            if (_isProcessingCapture)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1424).withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF172336),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.secondary,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Preparing document',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Checking your captured image.',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (_atMaxLimit)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1424).withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: Color(0xFF33260E),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            LucideIcons.triangleAlert,
                            color: Color(0xFFFBBF24),
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Maximum documents reached.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Review your captures or remove a document to capture another.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final zoomPill = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF172235),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final z in [1.0, 2.0])
            InkWell(
              onTap: () => setState(() => _zoomLevel = z),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _zoomLevel == z
                      ? AppColors.secondary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${z.toInt()}x',
                  style: TextStyle(
                    color: _zoomLevel == z
                        ? const Color(0xFF0B1424)
                        : Colors.white70,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final thumbnailStrip = _captured.isEmpty
        ? const SizedBox.shrink()
        : Container(
            height: 44,
            margin: const EdgeInsets.only(bottom: 10),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _captured.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) => InkWell(
                onTap: () => setState(() => _mode = _ScannerMode.capturedList),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF172336),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.secondary.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '${idx + 1}',
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Doc ${idx + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

    final bottomTray = Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      decoration: const BoxDecoration(
        color: Color(0xFF111C2D),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          thumbnailStrip,
          Text(
            _atMaxLimit
                ? 'Maximum documents reached'
                : '${_captured.length} captured · $_remainingSlots more can be added',
            style: const TextStyle(color: Colors.white60, fontSize: 11.5),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: _captured.isEmpty
                    ? _captureFromDeviceCamera
                    : () => setState(() => _mode = _ScannerMode.capturedList),
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A273D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Icon(
                        _captured.isEmpty
                            ? LucideIcons.camera
                            : LucideIcons.fileText,
                        color: Colors.white70,
                        size: 20,
                      ),
                    ),
                    if (_captured.isNotEmpty)
                      Positioned(
                        right: -5,
                        top: -5,
                        child: Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.secondary,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${_captured.length}',
                            style: const TextStyle(
                              color: Color(0xFF0B1424),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _atMaxLimit ? null : _captureSimulatedFrame,
                child: Opacity(
                  opacity: _atMaxLimit ? 0.35 : 1.0,
                  child: Container(
                    width: 66,
                    height: 66,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _captured.isEmpty
                      ? const Color(0xFF1E293B)
                      : AppColors.secondary,
                  foregroundColor: _captured.isEmpty
                      ? Colors.white54
                      : const Color(0xFF0B1424),
                  minimumSize: const Size(74, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: _captured.isEmpty ? null : _finishWithCaptures,
                child: Text(
                  _captured.isEmpty ? 'Done' : 'Done (${_captured.length})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Container(
      color: const Color(0xFF0B1424),
      child: SafeArea(
        child: Column(
          children: [
            _buildTopBar(
              title: 'Scan Document',
              subtitle: _atMaxLimit
                  ? '5 of 5 Documents'
                  : 'Document $currentDocIdx of 5',
            ),
            if (widget.isOffline)
              Container(
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF102A2E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.secondary.withValues(alpha: 0.35),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.wifi_off_rounded,
                      size: 14,
                      color: AppColors.secondary,
                    ),
                    SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'Offline mode · Captures save locally to your draft.',
                        style: TextStyle(
                          color: AppColors.secondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: isTablet
                  ? Row(
                      children: [
                        Expanded(
                          flex: 12,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              hintBanner,
                              Expanded(child: frameWidget),
                              zoomPill,
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 8,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 20),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: bottomTray,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        hintBanner,
                        Expanded(child: frameWidget),
                        zoomPill,
                        const SizedBox(height: 10),
                        bottomTray,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCaptureScreen() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0B1424) : const Color(0xFFF8FAFC);
    final headerTextColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtleText = isDark ? Colors.white60 : const Color(0xFF64748B);
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor =
        isDark ? Colors.white12 : const Color(0xFFE2E8F0);
    final docNum = math.min(_totalOccupied + 1, _maxTotalAttachments);

    return Container(
      color: bgColor,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _confirmRetake,
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: headerTextColor,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Review Capture',
                          style: TextStyle(
                            color: headerTextColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Document $docNum',
                          style: TextStyle(color: subtleText, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () => setState(() {
                            _reviewScale = _reviewScale > 1.1 ? 1.0 : 1.4;
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: isDark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.08),
                                        blurRadius: 18,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedScale(
                                scale: _reviewScale,
                                duration: const Duration(milliseconds: 180),
                                child: _buildSampleDocumentCard(
                                  enhancement: _pendingEnhancement,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (_reviewScale > 1.05) ...[
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: borderColor),
                              minimumSize: const Size(0, 32),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: () =>
                                setState(() => _reviewScale = 1.0),
                            child: const Text('Reset Zoom (1.0x)'),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final e in _ScannerEnhancement.values)
                              ChoiceChip(
                                label: Text(switch (e) {
                                  _ScannerEnhancement.original => 'Original',
                                  _ScannerEnhancement.grayscale => 'Grayscale',
                                  _ScannerEnhancement.bwCrisp => 'B&W Crisp',
                                }),
                                selected: _pendingEnhancement == e,
                                selectedColor:
                                    primaryColor.withValues(alpha: 0.2),
                                onSelected: (_) =>
                                    setState(() => _pendingEnhancement = e),
                              ),
                            ActionChip(
                              avatar: Icon(
                                Icons.crop_rounded,
                                size: 15,
                                color: primaryColor,
                              ),
                              label: Text(
                                _pendingCropAspect == 'Original'
                                    ? 'Perspective Crop'
                                    : 'Crop: $_pendingCropAspect',
                              ),
                              onPressed: () async {
                                final draft = _pendingDraft;
                                if (draft == null) return;
                                final aspect = await showCropDocumentEditor(
                                  context,
                                  file: draft.copyWith(
                                    cropAspect: _pendingCropAspect,
                                  ),
                                );
                                if (aspect != null && mounted) {
                                  setState(
                                    () => _pendingCropAspect = aspect,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Make sure the document is clear and all important text is visible.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: subtleText, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: headerTextColor,
                        side: BorderSide(color: borderColor),
                      ),
                      onPressed: _confirmRetake,
                      child: const Text('Retake'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor:
                            isDark ? const Color(0xFF0B1424) : Colors.white,
                      ),
                      onPressed: _acceptPendingCapture,
                      child: const Text('Use Photo'),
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

  Widget _buildCapturedListScreen() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0B1424) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF152236) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF263449) : const Color(0xFFE2E8F0);
    final headerTextColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtleText = isDark ? Colors.white60 : const Color(0xFF64748B);
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final totalSizeMb = _captured.fold<double>(
      0.0,
      (s, c) => s + c.draft.sizeMb,
    );

    return Container(
      color: bgColor,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () =>
                        setState(() => _mode = _ScannerMode.viewfinder),
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: headerTextColor,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Captured Documents',
                          style: TextStyle(
                            color: headerTextColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${_captured.length} of 5 captured',
                          style: TextStyle(color: subtleText, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Text(
                    'Review your documents before adding them to the record.',
                    style: TextStyle(color: subtleText, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < _captured.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF103132)
                                  : const Color(0xFFCCFBF1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: primaryColor,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _captured[i].draft.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: headerTextColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _captured[i].draft.sizeLabel,
                                  style: TextStyle(
                                    color: subtleText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _confirmRemoveCapturedAt(i),
                            icon: Icon(
                              LucideIcons.trash2,
                              color: subtleText,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_captured.length >= 2) ...[
                    const SizedBox(height: 4),
                    SwitchListTile.adaptive(
                      value: _combineToPdf,
                      onChanged: (v) => setState(() => _combineToPdf = v),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: borderColor),
                      ),
                      tileColor: cardColor,
                      title: Text(
                        'Combine ${_captured.length} Pages to PDF',
                        style: TextStyle(
                          color: headerTextColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Save as a single multi-page PDF (${totalSizeMb.toStringAsFixed(1)} MB estimated).',
                        style: TextStyle(color: subtleText, fontSize: 11.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: BoxDecoration(
                color: cardColor,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? const Color(0xFF0B1424) : Colors.white,
                    ),
                    onPressed:
                        _captured.isEmpty ? null : _finishWithCaptures,
                    child: Text(
                      _combineToPdf && _captured.length >= 2
                          ? 'Create PDF Document'
                          : 'Add Documents (${_captured.length})',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: headerTextColor,
                      side: BorderSide(color: borderColor),
                    ),
                    onPressed: _atMaxLimit
                        ? null
                        : () => setState(
                            () => _mode = _ScannerMode.viewfinder),
                    child: const Text('Capture More'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorScreen() {
    final IconData icon;
    final String title;
    final String body;
    final String primaryLabel;
    final VoidCallback onPrimary;
    final List<({String label, VoidCallback onTap})> secondaries;

    switch (_errorKind) {
      case _ScannerErrorKind.fileSizeExceeded:
        icon = LucideIcons.triangleAlert;
        title = 'Captured image exceeds 10 MB';
        body =
            'This photo is ${(_pendingDraft?.sizeMb ?? 12.4).toStringAsFixed(1)} MB. Please retake the photo or adjust capture.';
        primaryLabel = 'Retake Photo';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Review Captures',
            onTap: () => setState(() => _mode = _ScannerMode.capturedList),
          ),
        ];
      case _ScannerErrorKind.duplicateDocument:
        icon = LucideIcons.fileText;
        title = 'Duplicate document detected';
        body = 'This image matches a document already added to your draft.';
        primaryLabel = 'Retake Photo';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Review Captures',
            onTap: () => setState(() => _mode = _ScannerMode.capturedList),
          ),
        ];
      case _ScannerErrorKind.cameraDenied:
        icon = LucideIcons.cameraOff;
        title = 'Camera access denied';
        body = 'Allow camera access to capture documents, or pick an existing file.';
        primaryLabel = 'Try Again';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Choose from Gallery',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToGallery: true,
                cameraDenied: true,
              ),
            ),
          ),
          (
            label: 'Browse Files',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToFiles: true,
                cameraDenied: true,
              ),
            ),
          ),
        ];
      case _ScannerErrorKind.cameraPermanentlyDenied:
        icon = Icons.settings_outlined;
        title = 'Enable camera access';
        body =
            'Camera access is disabled in device settings. Enable it to capture documents.';
        primaryLabel = 'Open Settings';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Choose from Gallery',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToGallery: true,
              ),
            ),
          ),
          (
            label: 'Browse Files',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToFiles: true,
              ),
            ),
          ),
        ];
      case _ScannerErrorKind.cameraUnavailable:
        icon = LucideIcons.cameraOff;
        title = 'Camera unavailable';
        body = 'Healora could not start your device camera.';
        primaryLabel = 'Try Again';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Choose from Gallery',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToGallery: true,
              ),
            ),
          ),
          (
            label: 'Browse Files',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToFiles: true,
              ),
            ),
          ),
        ];
      case _ScannerErrorKind.captureFailure:
        icon = Icons.error_outline_rounded;
        title = 'Unable to capture document';
        body =
            'Your previous captures are safe in this session. Please try again.';
        primaryLabel = 'Try Again';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Review Captures',
            onTap: () => setState(() => _mode = _ScannerMode.capturedList),
          ),
          (
            label: 'Choose Another Source',
            onTap: () => Navigator.of(context).pop(
              DocumentScannerResult(
                capturedFiles: _captured.map((c) => c.draft).toList(),
                switchToFiles: true,
              ),
            ),
          ),
        ];
      case _ScannerErrorKind.sessionPaused:
        icon = Icons.pause_circle_outline_rounded;
        title = 'Camera session paused';
        body =
            'Your accepted captures are preserved. Resume the camera when you are ready.';
        primaryLabel = 'Resume Camera';
        onPrimary = () => setState(() => _mode = _ScannerMode.viewfinder);
        secondaries = [
          (
            label: 'Review Captures',
            onTap: () => setState(() => _mode = _ScannerMode.capturedList),
          ),
        ];
    }

    return Container(
      color: const Color(0xFF0B1424),
      child: SafeArea(
        child: Column(
          children: [
            _buildTopBar(
              title: 'Scan Document',
              subtitle:
                  'Document ${math.min(_totalOccupied + 1, _maxTotalAttachments)} of 5',
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: Color(0xFF35181C),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            color: const Color(0xFFFCA5A5),
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        body,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: const Color(0xFF0B1424),
                        ),
                        onPressed: onPrimary,
                        child: Text(primaryLabel),
                      ),
                      for (final sec in secondaries) ...[
                        const SizedBox(height: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFF152236),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white12),
                          ),
                          onPressed: sec.onTap,
                          child: Text(sec.label),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerCornerBracketsPainter extends CustomPainter {
  const _ScannerCornerBracketsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 24.0;
    const r = 12.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(6, 6 + len)
        ..lineTo(6, 6 + r)
        ..quadraticBezierTo(6, 6, 6 + r, 6)
        ..lineTo(6 + len, 6),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 6 - len, 6)
        ..lineTo(size.width - 6 - r, 6)
        ..quadraticBezierTo(size.width - 6, 6, size.width - 6, 6 + r)
        ..lineTo(size.width - 6, 6 + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(6, size.height - 6 - len)
        ..lineTo(6, size.height - 6 - r)
        ..quadraticBezierTo(6, size.height - 6, 6 + r, size.height - 6)
        ..lineTo(6 + len, size.height - 6),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 6 - len, size.height - 6)
        ..lineTo(size.width - 6 - r, size.height - 6)
        ..quadraticBezierTo(
          size.width - 6,
          size.height - 6,
          size.width - 6,
          size.height - 6 - r,
        )
        ..lineTo(size.width - 6, size.height - 6 - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerCornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}
