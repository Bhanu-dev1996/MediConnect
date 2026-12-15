import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/file_save_helper.dart';
import 'package:mediconnect/features/records/presentation/image_document_viewer_body.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';

enum _ViewerFitMode { width, page, custom }

class RecordDocumentViewerScreen extends ConsumerStatefulWidget {
  const RecordDocumentViewerScreen({
    super.key,
    required this.recordId,
    this.initialAttachmentId,
  });

  final String recordId;
  final String? initialAttachmentId;

  @override
  ConsumerState<RecordDocumentViewerScreen> createState() =>
      _RecordDocumentViewerScreenState();
}

class _RecordDocumentViewerScreenState
    extends ConsumerState<RecordDocumentViewerScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final List<GlobalKey> _pageKeys = List.generate(4, (_) => GlobalKey());

  double _zoom = 1.0;
  _ViewerFitMode _fitMode = _ViewerFitMode.width;
  int _rotationTurns = 0;
  int _currentPage = 1;
  bool _showPageNavExpanded = false;
  bool _searchMode = false;
  String _searchQuery = '';
  int _activeMatchIdx = 0;
  bool _fullScreenReading = false;
  bool _showTabletSidebar = true;
  bool _isOpeningStages = true;
  int _openStageStep = 0;
  Uint8List? _fetchedPdfBytes;
  String? _loadedAttachmentId;
  String? _downloadError;

  RecordAttachment? _resolveActiveAttachment(MedicalRecord record) {
    if (record.attachments.isEmpty) return null;
    if (widget.initialAttachmentId != null &&
        widget.initialAttachmentId!.isNotEmpty) {
      for (final a in record.attachments) {
        if (a.id == widget.initialAttachmentId) return a;
      }
    }
    return record.attachments.first;
  }

  Future<void> _fetchActiveAttachmentBytes(MedicalRecord record) async {
    final att = _resolveActiveAttachment(record);
    if (att == null) return;
    if (_loadedAttachmentId == att.id && _fetchedPdfBytes != null) return;
    _loadedAttachmentId = att.id;
    try {
      final bytes = await ref
          .read(recordsControllerProvider.notifier)
          .downloadAttachmentBytes(
            recordId: record.id,
            attachmentId: att.id,
            purpose: 'view',
          );
      if (!mounted) return;
      setState(() {
        _fetchedPdfBytes = bytes;
        _downloadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloadError = e.toString();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _runOpeningSequence();
  }

  Future<void> _runOpeningSequence() async {
    setState(() {
      _isOpeningStages = true;
      _openStageStep = 0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    setState(() => _openStageStep = 1);
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;
    setState(() => _openStageStep = 2);
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    setState(() => _isOpeningStages = false);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  bool _isImageRecord(MedicalRecord record) {
    final activeAtt = _resolveActiveAttachment(record);
    if (activeAtt != null) {
      return !activeAtt.isPdf;
    }
    final label = (record.attachmentLabel ?? '').trim().toLowerCase();
    final first = label.split(',').first.trim();
    if (first.endsWith('.jpg') ||
        first.endsWith('.jpeg') ||
        first.endsWith('.png') ||
        first.endsWith('.webp')) {
      return true;
    }
    if (first.isEmpty && record.category == RecordCategory.imaging) {
      return true;
    }
    return false;
  }

  int _derivePageCount(MedicalRecord record) {
    final label = (record.attachmentLabel ?? '').toLowerCase();
    if (label.endsWith('.jpg') ||
        label.endsWith('.jpeg') ||
        label.endsWith('.png') ||
        label.endsWith('.webp')) {
      return 1;
    }
    if (record.category == RecordCategory.prescription) return 1;
    return 4;
  }

  String _deriveFileName(MedicalRecord record) {
    final raw = (record.attachmentLabel ?? '').trim();
    if (raw.isNotEmpty) {
      return raw.split(',').first.trim();
    }
    final safe = record.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return '${safe.isEmpty ? 'medical_document' : safe}.pdf';
  }

  List<String> _searchableCorpus(MedicalRecord record, int totalPages) {
    final lines = <String>[
      record.facilityName,
      record.title,
      record.providerName,
      'Section 1 Report Information',
      for (final f in record.findings) '${f.label} ${f.value} ${f.unit ?? ''}',
      if (record.findings.isEmpty) ...[
        'Hemoglobin (Sample) 14.2 g/dL',
        'WBC Count (Sample) 6.4 x10^3/uL',
        'Platelets (Sample) 240 x10^3/uL',
      ],
      'This sample report illustrates a multi-page laboratory document layout with placeholder values for demonstration only.',
      for (var p = 2; p <= totalPages; p++)
        'Supporting Laboratory Notes (Page $p)',
    ];
    return lines;
  }

  int _countMatches(MedicalRecord record, int totalPages) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return 0;
    var count = 0;
    for (final line in _searchableCorpus(record, totalPages)) {
      var idx = 0;
      final low = line.toLowerCase();
      while (true) {
        final found = low.indexOf(q, idx);
        if (found == -1) break;
        count += 1;
        idx = found + q.length;
      }
    }
    return count;
  }

  void _jumpToPage(int page, int totalPages) {
    final clamped = page.clamp(1, totalPages);
    setState(() => _currentPage = clamped);
    if (clamped - 1 < _pageKeys.length) {
      final ctx = _pageKeys[clamped - 1].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    }
  }

  void _cycleFitMode() {
    setState(() {
      if (_fitMode == _ViewerFitMode.width) {
        _fitMode = _ViewerFitMode.page;
        _zoom = 0.88;
      } else {
        _fitMode = _ViewerFitMode.width;
        _zoom = 1.0;
      }
    });
  }

  Future<void> _showGoToPageDialog(int totalPages) async {
    final controller = TextEditingController(text: '$_currentPage');
    String? errorText;

    final target = await showDialog<int>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
          final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
          final textTheme = Theme.of(ctx).textTheme;

          void trySubmit() {
            final parsed = int.tryParse(controller.text.trim());
            if (parsed == null || parsed < 1 || parsed > totalPages) {
              setDlgState(
                () => errorText = 'Enter a valid page between 1 and $totalPages.',
              );
              return;
            }
            Navigator.of(ctx).pop(parsed);
          }

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Go to Page',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Enter a page number between 1 and $totalPages',
                    style: textTheme.bodySmall?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => trySubmit(),
                    onChanged: (_) {
                      if (errorText != null) {
                        setDlgState(() => errorText = null);
                      }
                    },
                    decoration: InputDecoration(
                      errorText: errorText,
                      hintText: '1',
                    ),
                  ),
                  const SizedBox(height: 16),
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
                          onPressed: trySubmit,
                          child: const Text('Go to Page'),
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
    controller.dispose();
    if (target != null && mounted) {
      _jumpToPage(target, totalPages);
    }
  }

  Future<void> _showPageThumbnailsSheet(int totalPages) async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(sheetCtx).textTheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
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
                            'Document Pages',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '$totalPages page${totalPages == 1 ? '' : 's'}',
                            style: textTheme.bodySmall?.copyWith(
                              color: Theme.of(sheetCtx)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.5,
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.92,
                    ),
                    itemCount: totalPages,
                    itemBuilder: (_, idx) {
                      final p = idx + 1;
                      final isCur = p == _currentPage;
                      return InkWell(
                        onTap: () => Navigator.of(sheetCtx).pop(p),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isCur ? primaryColor : borderColor,
                              width: isCur ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                height: 68,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF152236)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      height: 5,
                                      width: 44,
                                      color: primaryColor.withValues(alpha: 0.5),
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      height: 4,
                                      width: double.infinity,
                                      color: borderColor,
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      height: 4,
                                      width: 58,
                                      color: borderColor,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Page $p',
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: isCur
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isCur ? primaryColor : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      _jumpToPage(chosen, totalPages);
    }
  }

  Future<void> _showDownloadConfirmSheet(
    MedicalRecord record,
    String fileName,
  ) async {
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
                  'Download document?',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'A copy of $fileName will be saved on your device. Only keep local copies on devices you trust.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  child: const Text('Download PDF'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true && mounted) {
      try {
        final att = _resolveActiveAttachment(record);
        final bytes = _fetchedPdfBytes ??
            (att != null
                ? await ref
                    .read(recordsControllerProvider.notifier)
                    .downloadAttachmentBytes(
                      recordId: record.id,
                      attachmentId: att.id,
                      purpose: 'download',
                    )
                : Uint8List(0));
        if (bytes.isNotEmpty) {
          await saveBytesToDevice(
            bytes: bytes,
            fileName: fileName,
            mimeType: 'application/pdf',
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Downloaded $fileName.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not download $fileName: $e'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _showShareConfirmSheet(
    MedicalRecord record,
    String fileName,
  ) async {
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
                  'Share medical document?',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Only share medical documents with people or services you trust.\n$fileName · 3.2 MB',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  child: const Text('Continue to Share'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true && mounted) {
      await showShareRecordSheet(context, record);
    }
  }

  void _showDocumentInfoSheet(
    MedicalRecord record,
    String fileName,
    int totalPages,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(sheetCtx).textTheme;

        Widget infoLine(String label, String value) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 112,
                  child: Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Document Information',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                infoLine('Filename', fileName),
                infoLine('Format', 'PDF'),
                infoLine('Size', '3.2 MB'),
                infoLine('Pages', '$totalPages'),
                infoLine('Record', record.title),
                infoLine('Category', record.category.label),
                infoLine(
                  'Recorded Date',
                  DateFormatters.shortDate(record.recordedDate),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showViewerOptionsSheet(
    MedicalRecord record,
    String fileName,
    int totalPages,
  ) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(sheetCtx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.errorBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.fileText,
                        color: AppColors.error,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '3.2 MB · $totalPages pages',
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(LucideIcons.download, size: 19),
                  title: const Text('Download PDF'),
                  onTap: () => Navigator.of(sheetCtx).pop('download'),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.share2, size: 19),
                  title: const Text('Share PDF'),
                  onTap: () => Navigator.of(sheetCtx).pop('share'),
                ),
                ListTile(
                  leading: const Icon(Icons.find_in_page_outlined, size: 19),
                  title: const Text('Go to Page'),
                  onTap: () => Navigator.of(sheetCtx).pop('goto'),
                ),
                ListTile(
                  leading: const Icon(Icons.fit_screen_outlined, size: 19),
                  title: const Text('Fit to Width'),
                  onTap: () => Navigator.of(sheetCtx).pop('fit'),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.rotateCw, size: 19),
                  title: const Text('Rotate Document'),
                  onTap: () => Navigator.of(sheetCtx).pop('rotate'),
                ),
                ListTile(
                  leading: const Icon(Icons.fullscreen_rounded, size: 19),
                  title: Text(
                    _fullScreenReading
                        ? 'Exit Full-screen Reading'
                        : 'Full-screen Reading',
                  ),
                  onTap: () => Navigator.of(sheetCtx).pop('fullscreen'),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded, size: 19),
                  title: const Text('Document Information'),
                  onTap: () => Navigator.of(sheetCtx).pop('info'),
                ),
                const SizedBox(height: 6),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || choice == null) return;
    switch (choice) {
      case 'download':
        await _showDownloadConfirmSheet(record, fileName);
      case 'share':
        await _showShareConfirmSheet(record, fileName);
      case 'goto':
        await _showGoToPageDialog(totalPages);
      case 'fit':
        setState(() {
          _fitMode = _ViewerFitMode.width;
          _zoom = 1.0;
        });
      case 'rotate':
        setState(() => _rotationTurns = (_rotationTurns + 1) % 4);
      case 'fullscreen':
        setState(() => _fullScreenReading = !_fullScreenReading);
      case 'info':
        _showDocumentInfoSheet(record, fileName, totalPages);
    }
  }

  Widget _highlightedText(
    String text, {
    required TextStyle? style,
    TextAlign? textAlign,
  }) {
    final q = _searchQuery.trim();
    if (!_searchMode || q.isEmpty) {
      return Text(text, style: style, textAlign: textAlign);
    }
    final low = text.toLowerCase();
    final lowQ = q.toLowerCase();
    if (!low.contains(lowQ)) {
      return Text(text, style: style, textAlign: textAlign);
    }

    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final idx = low.indexOf(lowQ, start);
      if (idx == -1) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (idx > start) {
        spans.add(TextSpan(text: text.substring(start, idx)));
      }
      spans.add(
        TextSpan(
          text: text.substring(idx, idx + q.length),
          style: const TextStyle(
            backgroundColor: Color(0xFFFDE047),
            color: Color(0xFF0F172A),
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      start = idx + q.length;
    }
    return Text.rich(TextSpan(style: style, children: spans));
  }

  Widget _buildPdfPageCard({
    required MedicalRecord record,
    required int pageNumber,
    required int totalPages,
    required Color primaryColor,
  }) {
    final isFirst = pageNumber == 1;
    final facilityUpper = record.facilityName.trim().isEmpty ||
            record.facilityName == 'Patient Uploaded'
        ? 'NOVA DIAGNOSTICS'
        : record.facilityName.toUpperCase();

    final pageCard = Container(
      key: pageNumber - 1 < _pageKeys.length ? _pageKeys[pageNumber - 1] : null,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _highlightedText(
                      isFirst
                          ? facilityUpper
                          : '$facilityUpper — PAGE $pageNumber',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (isFirst) ...[
                      const SizedBox(height: 4),
                      _highlightedText(
                        record.title,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Patient: Demo Patient • Physician: ${record.providerName}',
                        style: const TextStyle(
                          color: Color(0xFF475569),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDDF7F0),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'SAMPLE\nDOCUMENT',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF0F766E),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (isFirst) ...[
            Text(
              'Record Date: ${DateFormatters.shortDate(record.recordedDate)}   Sample ID: DEMO-0482',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 10.5),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Section 1 — Report Information',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (record.findings.isEmpty) ...[
                    _pdfFindingRow('Hemoglobin (Sample)', '14.2 g/dL'),
                    _pdfFindingRow('WBC Count (Sample)', '6.4 x10^3/uL'),
                    _pdfFindingRow('Platelets (Sample)', '240 x10^3/uL'),
                  ] else
                    for (final f in record.findings)
                      _pdfFindingRow(
                        f.label,
                        f.unit != null ? '${f.value} ${f.unit}' : f.value,
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _highlightedText(
              record.summary.trim().isNotEmpty
                  ? record.summary
                  : 'This sample report illustrates a multi-page laboratory document layout with placeholder values for demonstration only.',
              style: const TextStyle(
                color: Color(0xFF475569),
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _highlightedText(
                    'Supporting Laboratory Notes (Page $pageNumber)',
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 7,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 7,
                    width: 190,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 22),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Page $pageNumber of $totalPages',
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (_rotationTurns % 4 != 0) {
      return RotatedBox(quarterTurns: _rotationTurns % 4, child: pageCard);
    }
    return pageCard;
  }

  Widget _pdfFindingRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: _highlightedText(
              label,
              style: const TextStyle(
                color: Color(0xFF334155),
                fontSize: 11,
              ),
            ),
          ),
          _highlightedText(
            val,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recordAsync = ref.watch(recordDetailProvider(widget.recordId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = ref.watch(dashboardOfflineProvider);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 768;

            return recordAsync.when(
              loading: () => _buildOpeningView(
                stageTitle: 'Opening your document',
                stageSub: 'Preparing your PDF for viewing...',
                icon: LucideIcons.fileText,
                isDark: isDark,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
              ),
              error: (err, _) {
                final isUnauth =
                    err is AppException && err.type == AppErrorType.unauthorized;
                return _buildStateScreen(
                  icon: isUnauth
                      ? LucideIcons.lockKeyhole
                      : LucideIcons.triangleAlert,
                  title:
                      isUnauth ? 'Sign-in required' : "Couldn't open document",
                  body: isUnauth
                      ? 'Your session expired. Sign in again to view this PDF document.'
                      : "We couldn't retrieve this PDF. Check your connection and try again.",
                  primaryLabel: isUnauth ? 'Sign In Again' : 'Try Again',
                  onPrimary: isUnauth
                      ? () => context.go('/welcome')
                      : () => ref.invalidate(
                            recordDetailProvider(widget.recordId),
                          ),
                  secondaryLabel: 'Back to Record',
                  onSecondary: () =>
                      context.go('/records/${widget.recordId}'),
                  isDark: isDark,
                  primaryColor: primaryColor,
                  borderColor: borderColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                );
              },
              data: (record) {
                if (record == null) {
                  return _buildStateScreen(
                    icon: LucideIcons.fileText,
                    title: 'Document unavailable',
                    body:
                        'This document is no longer available or cannot be accessed.',
                    primaryLabel: 'Back to Record',
                    onPrimary: () => context.go('/records'),
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                  );
                }

                final isImg = _isImageRecord(record);

                if (!isOffline &&
                    !isImg &&
                    _resolveActiveAttachment(record) != null &&
                    _loadedAttachmentId != _resolveActiveAttachment(record)!.id) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _fetchActiveAttachmentBytes(record);
                  });
                }

                if (_downloadError != null && !isImg && !isOffline) {
                  return _buildStateScreen(
                    icon: LucideIcons.triangleAlert,
                    title: "Couldn't open document",
                    body: _downloadError!,
                    primaryLabel: 'Try Again',
                    onPrimary: () {
                      setState(() {
                        _loadedAttachmentId = null;
                        _downloadError = null;
                      });
                      _fetchActiveAttachmentBytes(record);
                    },
                    secondaryLabel: 'Back to Record',
                    onSecondary: () =>
                        context.go('/records/${widget.recordId}'),
                    isDark: isDark,
                    primaryColor: primaryColor,
                    borderColor: borderColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                  );
                }

                if (_isOpeningStages && !isOffline) {
                  final (stageTitle, stageSub, stageIcon) = switch (_openStageStep) {
                    0 => (
                        isImg ? 'Opening your image' : 'Opening your document',
                        isImg
                            ? 'Preparing your medical image for viewing.'
                            : 'Preparing your PDF for viewing.',
                        isImg ? LucideIcons.image : LucideIcons.fileText,
                      ),
                    1 => (
                        isImg
                            ? 'Downloading image · 65%'
                            : 'Opening your document',
                        isImg
                            ? 'Retrieving encrypted medical image.'
                            : 'Downloading your medical PDF securely.',
                        LucideIcons.download,
                      ),
                    _ => (
                        isImg ? 'Preparing image...' : 'Preparing pages...',
                        isImg
                            ? 'Decoding high-resolution medical image safely.'
                            : 'Rendering document pages for viewing.',
                        isImg ? LucideIcons.image : LucideIcons.fileText,
                      ),
                  };
                  return _buildOpeningView(
                    stageTitle: stageTitle,
                    stageSub: stageSub,
                    icon: stageIcon,
                    progress: _openStageStep == 1 ? 0.65 : null,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                  );
                }

                if (isImg) {
                  return ImageDocumentViewerBody(
                    record: record,
                    isOffline: isOffline,
                    constraints: constraints,
                    initialAttachmentId: widget.initialAttachmentId,
                  );
                }

                final fileName = _deriveFileName(record);
                final totalPages = _derivePageCount(record);
                final matchCount = _countMatches(record, totalPages);
                final canvasBg = isDark
                    ? const Color(0xFF09111E)
                    : const Color(0xFFE2E8F0);

                final viewportStatusLabel = _rotationTurns % 4 != 0
                    ? 'Rotated ${(_rotationTurns % 4) * 90}°'
                    : _zoom > 1.05 || _zoom < 0.95
                        ? '${(_zoom * 100).round()}%'
                        : (_fitMode == _ViewerFitMode.page
                            ? 'Fit to Page'
                            : 'Fit to Width · 100%');

                final pageCanvas = Container(
                  color: canvasBg,
                  child: Stack(
                    children: [
                      SingleChildScrollView(
                        controller: _scrollController,
                        padding: EdgeInsets.fromLTRB(
                          isTablet ? 28 : 16,
                          42,
                          isTablet ? 28 : 16,
                          56,
                        ),
                        child: Center(
                          child: AnimatedScale(
                            scale: _zoom.clamp(0.75, 1.5),
                            alignment: Alignment.topCenter,
                            duration: const Duration(milliseconds: 160),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: Column(
                                children: [
                                  for (var p = 1; p <= totalPages; p++)
                                    _buildPdfPageCard(
                                      record: record,
                                      pageNumber: p,
                                      totalPages: totalPages,
                                      primaryColor: primaryColor,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              viewportStatusLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_fullScreenReading)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: InkWell(
                            onTap: () =>
                                setState(() => _fullScreenReading = false),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: const BoxDecoration(
                                color: Color(0xFF0F172A),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.fullscreen_exit_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: InkWell(
                            onTap: () => setState(
                              () =>
                                  _showPageNavExpanded = !_showPageNavExpanded,
                            ),
                            onLongPress: () => _showGoToPageDialog(totalPages),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: _showPageNavExpanded && totalPages > 1
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: _currentPage > 1
                                              ? () => _jumpToPage(
                                                    _currentPage - 1,
                                                    totalPages,
                                                  )
                                              : null,
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                            child: Text(
                                              '< Previous',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () =>
                                              _showGoToPageDialog(totalPages),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            child: Text(
                                              '$_currentPage / $totalPages',
                                              style: const TextStyle(
                                                color: AppColors.secondary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: _currentPage < totalPages
                                              ? () => _jumpToPage(
                                                    _currentPage + 1,
                                                    totalPages,
                                                  )
                                              : null,
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                            child: Text(
                                              'Next >',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      'Page $_currentPage of $totalPages',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                return Column(
                  children: [
                    if (!_fullScreenReading) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                        child: _searchMode
                            ? Column(
                                children: [
                                  Row(
                                    children: [
                                      IconButton(
                                        onPressed: () => setState(() {
                                          _searchMode = false;
                                          _searchQuery = '';
                                          _searchController.clear();
                                        }),
                                        icon: const Icon(
                                          Icons.arrow_back_rounded,
                                        ),
                                      ),
                                      Expanded(
                                        child: TextField(
                                          controller: _searchController,
                                          autofocus: true,
                                          onChanged: (v) => setState(() {
                                            _searchQuery = v;
                                            _activeMatchIdx = 0;
                                          }),
                                          decoration: InputDecoration(
                                            hintText: 'Search in document',
                                            prefixIcon: const Icon(
                                              LucideIcons.search,
                                              size: 16,
                                            ),
                                            suffixIcon: _searchQuery.isNotEmpty
                                                ? IconButton(
                                                    onPressed: () {
                                                      _searchController.clear();
                                                      setState(
                                                        () => _searchQuery = '',
                                                      );
                                                    },
                                                    icon: const Icon(
                                                      Icons.close_rounded,
                                                      size: 17,
                                                    ),
                                                  )
                                                : null,
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _searchQuery.trim().isEmpty
                                            ? 'Type a word to search'
                                            : matchCount == 0
                                                ? '0 matches'
                                                : '${(_activeMatchIdx % matchCount) + 1} of $matchCount matches',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: subtleText,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: matchCount > 0
                                                ? () => setState(
                                                      () => _activeMatchIdx =
                                                          (_activeMatchIdx - 1)
                                                              .clamp(
                                                                  0,
                                                                  matchCount -
                                                                      1),
                                                    )
                                                : null,
                                            icon: const Icon(
                                              Icons.keyboard_arrow_up_rounded,
                                              size: 20,
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: matchCount > 0
                                                ? () => setState(
                                                      () => _activeMatchIdx =
                                                          (_activeMatchIdx + 1)
                                                              .clamp(
                                                                  0,
                                                                  matchCount -
                                                                      1),
                                                    )
                                                : null,
                                            icon: const Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              size: 20,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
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
                                        context.go('/records/${record.id}');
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
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          fileName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          'PDF Document · 3.2 MB',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Search document',
                                    onPressed: () =>
                                        setState(() => _searchMode = true),
                                    icon: const Icon(
                                      LucideIcons.search,
                                      size: 18,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Document options',
                                    onPressed: () => _showViewerOptionsSheet(
                                      record,
                                      fileName,
                                      totalPages,
                                    ),
                                    icon: const Icon(
                                      Icons.more_vert_rounded,
                                      size: 19,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          border: Border(
                            top: BorderSide(color: borderColor),
                            bottom: BorderSide(color: borderColor),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.fileText,
                              size: 14,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isOffline
                                    ? 'Offline · Viewing cached document'
                                    : '${record.category.label} · $totalPages page${totalPages == 1 ? '' : 's'}',
                                style: textTheme.labelSmall?.copyWith(
                                  color: subtleText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              LucideIcons.lockKeyhole,
                              size: 14,
                              color: subtleText,
                            ),
                          ],
                        ),
                      ),
                    ],
                    Expanded(
                      child: isTablet && _showTabletSidebar && !_fullScreenReading
                          ? Row(
                              children: [
                                Container(
                                  width: 158,
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    border: Border(
                                      right: BorderSide(color: borderColor),
                                    ),
                                  ),
                                  child: ListView(
                                    padding: const EdgeInsets.all(12),
                                    children: [
                                      Text(
                                        'Pages ($totalPages)',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: subtleText,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      for (var p = 1; p <= totalPages; p++)
                                        InkWell(
                                          onTap: () =>
                                              _jumpToPage(p, totalPages),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? const Color(0xFF152236)
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: p == _currentPage
                                                    ? primaryColor
                                                    : borderColor,
                                                width:
                                                    p == _currentPage ? 1.8 : 1,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  height: 4,
                                                  width: 48,
                                                  color: primaryColor
                                                      .withValues(alpha: 0.55),
                                                ),
                                                const SizedBox(height: 5),
                                                Container(
                                                  height: 3,
                                                  width: double.infinity,
                                                  color: borderColor,
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  'Page $p',
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: p == _currentPage
                                                        ? primaryColor
                                                        : subtleText,
                                                    fontWeight:
                                                        FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(child: pageCanvas),
                              ],
                            )
                          : pageCanvas,
                    ),
                    if (!_fullScreenReading)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          border: Border(top: BorderSide(color: borderColor)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _ToolbarBtn(
                              icon: Icons.grid_view_rounded,
                              label: 'Pages',
                              onTap: () {
                                if (isTablet) {
                                  setState(
                                    () => _showTabletSidebar =
                                        !_showTabletSidebar,
                                  );
                                } else {
                                  _showPageThumbnailsSheet(totalPages);
                                }
                              },
                            ),
                            _ToolbarBtn(
                              icon: LucideIcons.zoomOut,
                              label: 'Zoom Out',
                              onTap: () => setState(() {
                                _fitMode = _ViewerFitMode.custom;
                                _zoom = (_zoom - 0.15).clamp(0.75, 1.5);
                              }),
                            ),
                            _ToolbarBtn(
                              icon: Icons.fit_screen_outlined,
                              label: 'Fit',
                              onTap: _cycleFitMode,
                            ),
                            _ToolbarBtn(
                              icon: LucideIcons.zoomIn,
                              label: 'Zoom In',
                              onTap: () => setState(() {
                                _fitMode = _ViewerFitMode.custom;
                                _zoom = (_zoom + 0.15).clamp(0.75, 1.5);
                              }),
                            ),
                            _ToolbarBtn(
                              icon: LucideIcons.rotateCw,
                              label: 'Rotate',
                              onTap: () => setState(
                                () => _rotationTurns = (_rotationTurns + 1) % 4,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildOpeningView({
    required String stageTitle,
    required String stageSub,
    required IconData icon,
    double? progress,
    required bool isDark,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              child: Icon(icon, color: primaryColor, size: 24),
            ),
            const SizedBox(height: 14),
            Text(
              stageTitle,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              stageSub,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
            if (progress != null) ...[
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStateScreen({
    required IconData icon,
    required String title,
    required String body,
    required String primaryLabel,
    required VoidCallback onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color:
                      isDark ? const Color(0xFF35181C) : AppColors.errorBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.error, size: 24),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor:
                    isDark ? AppColors.darkBackground : Colors.white,
              ),
              onPressed: onPrimary,
              child: Text(primaryLabel),
            ),
            if (secondaryLabel != null && onSecondary != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                onPressed: onSecondary,
                child: Text(secondaryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToolbarBtn extends StatelessWidget {
  const _ToolbarBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: subtleText),
            const SizedBox(height: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    color: subtleText,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
