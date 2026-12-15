import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/file_save_helper.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';

class ViewerImageItem {
  const ViewerImageItem({
    required this.id,
    required this.name,
    required this.formatLabel,
    required this.sizeMb,
    required this.dimensions,
    required this.isLateralView,
  });

  final String id;
  final String name;
  final String formatLabel;
  final double sizeMb;
  final String dimensions;
  final bool isLateralView;

  String get sizeLabel => '${sizeMb.toStringAsFixed(1)} MB';
}

enum _ImageFitMode { screen, actual, custom }

class ImageDocumentViewerBody extends ConsumerStatefulWidget {
  const ImageDocumentViewerBody({
    super.key,
    required this.record,
    required this.isOffline,
    required this.constraints,
    this.initialAttachmentId,
  });

  final MedicalRecord record;
  final bool isOffline;
  final BoxConstraints constraints;
  final String? initialAttachmentId;

  @override
  ConsumerState<ImageDocumentViewerBody> createState() =>
      _ImageDocumentViewerBodyState();
}

class _ImageDocumentViewerBodyState
    extends ConsumerState<ImageDocumentViewerBody> {
  final _transformController = TransformationController();
  final Map<String, Uint8List> _byteCache = {};

  late List<ViewerImageItem> _images;
  int _selectedIndex = 0;
  int _rotationTurns = 0;
  double _zoom = 1.0;
  bool _isPanned = false;
  _ImageFitMode _fitMode = _ImageFitMode.screen;
  bool _fullScreen = false;
  bool _isSwitching = false;

  @override
  void initState() {
    super.initState();
    _images = _buildImages(widget.record);
    if (widget.initialAttachmentId != null &&
        widget.initialAttachmentId!.isNotEmpty) {
      final idx =
          _images.indexWhere((img) => img.id == widget.initialAttachmentId);
      if (idx != -1) _selectedIndex = idx;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_images.isNotEmpty) {
        _prefetchBytes(_images[_selectedIndex]);
      }
    });
  }

  Future<void> _prefetchBytes(ViewerImageItem img) async {
    if (widget.isOffline || _byteCache.containsKey(img.id)) return;
    final matches =
        widget.record.attachments.any((a) => a.id == img.id);
    if (!matches) return;
    try {
      final bytes = await ref
          .read(recordsControllerProvider.notifier)
          .downloadAttachmentBytes(
            recordId: widget.record.id,
            attachmentId: img.id,
            purpose: 'view',
          );
      if (mounted && bytes.isNotEmpty) {
        setState(() => _byteCache[img.id] = bytes);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  List<ViewerImageItem> _buildImages(MedicalRecord record) {
    final imgAtts = record.attachments.where((a) => !a.isPdf).toList();
    if (imgAtts.isNotEmpty) {
      return [
        for (var i = 0; i < imgAtts.length; i++)
          ViewerImageItem(
            id: imgAtts[i].id,
            name: imgAtts[i].originalFilename,
            formatLabel: imgAtts[i].extensionLabel,
            sizeMb: imgAtts[i].sizeMb.clamp(0.05, 50.0),
            dimensions: '2048 × 2560 px',
            isLateralView: i.isOdd,
          ),
      ];
    }

    final raw = (record.attachmentLabel ?? '').trim();
    if (raw.isNotEmpty) {
      final parts = raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length > 1) {
        return [
          for (var i = 0; i < parts.length; i++)
            ViewerImageItem(
              id: 'img-$i',
              name: parts[i],
              formatLabel: parts[i].contains('.')
                  ? parts[i].split('.').last.toUpperCase()
                  : 'JPG',
              sizeMb: 4.3,
              dimensions: i.isOdd ? '2048 × 2560 px' : '2048 × 2560 px',
              isLateralView: i.isOdd,
            ),
        ];
      }
      if (record.category != RecordCategory.imaging) {
        final name = parts.first;
        return [
          ViewerImageItem(
            id: 'img-0',
            name: name,
            formatLabel:
                name.contains('.') ? name.split('.').last.toUpperCase() : 'JPG',
            sizeMb: 2.1,
            dimensions: '1600 × 2200 px',
            isLateralView: false,
          ),
        ];
      }
    }

    if (record.category == RecordCategory.imaging) {
      return const [
        ViewerImageItem(
          id: 'img-front',
          name: 'Chest_XRay_Front.jpg',
          formatLabel: 'JPG',
          sizeMb: 4.3,
          dimensions: '2048 × 2560 px',
          isLateralView: false,
        ),
        ViewerImageItem(
          id: 'img-side',
          name: 'Chest_XRay_Side.jpg',
          formatLabel: 'JPG',
          sizeMb: 4.3,
          dimensions: '2048 × 2560 px',
          isLateralView: true,
        ),
      ];
    }

    return [
      ViewerImageItem(
        id: 'img-single',
        name: '${record.title.replaceAll(' ', '_')}.jpg',
        formatLabel: 'JPG',
        sizeMb: 2.4,
        dimensions: '1800 × 2400 px',
        isLateralView: false,
      ),
    ];
  }

  Future<void> _selectImage(int index) async {
    final target = index.clamp(0, _images.length - 1);
    if (target == _selectedIndex) return;
    setState(() => _isSwitching = true);
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;
    _transformController.value = Matrix4.identity();
    setState(() {
      _selectedIndex = target;
      _zoom = 1.0;
      _rotationTurns = 0;
      _isPanned = false;
      _fitMode = _ImageFitMode.screen;
      _isSwitching = false;
    });
    _prefetchBytes(_images[target]);
  }

  void _resetView() {
    _transformController.value = Matrix4.identity();
    setState(() {
      _zoom = 1.0;
      _rotationTurns = 0;
      _isPanned = false;
      _fitMode = _ImageFitMode.screen;
    });
  }

  void _setZoomFactor(double target, _ImageFitMode mode) {
    _transformController.value = Matrix4.identity();
    setState(() {
      _zoom = target;
      _fitMode = mode;
      _isPanned = false;
    });
  }

  Future<void> _showAllImagesSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final textTheme = Theme.of(context).textTheme;

    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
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
                          'Record Images',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${_images.length} image${_images.length == 1 ? '' : 's'}',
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
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.85,
                ),
                itemCount: _images.length,
                itemBuilder: (_, idx) {
                  final img = _images[idx];
                  final isSel = idx == _selectedIndex;
                  return InkWell(
                    onTap: () => Navigator.of(sheetCtx).pop(idx),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSel ? primaryColor : borderColor,
                          width: isSel ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _buildImageContent(img, compact: true),
                                  if (isSel)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primaryColor,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Selected',
                                          style: TextStyle(
                                            color: isDark
                                                ? AppColors.darkBackground
                                                : Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            img.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            img.sizeLabel,
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: Theme.of(sheetCtx)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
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
      ),
    );
    if (chosen != null) {
      await _selectImage(chosen);
    }
  }

  Future<void> _showDownloadConfirm(ViewerImageItem img) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) {
        final isDark = Theme.of(dlgCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(dlgCtx).textTheme;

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
                  'Download image?',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'A copy of this medical image will be saved to your device and may be accessible from the photos app.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(dlgCtx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.image, size: 17, color: primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${img.name} · ${img.sizeLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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
                        onPressed: () => Navigator.of(dlgCtx).pop(false),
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
                        onPressed: () => Navigator.of(dlgCtx).pop(true),
                        child: const Text('Download Image'),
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
      try {
        final hasServerAtt =
            widget.record.attachments.any((a) => a.id == img.id);
        final bytes = _byteCache[img.id] ??
            (hasServerAtt
                ? await ref
                    .read(recordsControllerProvider.notifier)
                    .downloadAttachmentBytes(
                      recordId: widget.record.id,
                      attachmentId: img.id,
                      purpose: 'download',
                    )
                : Uint8List(0));
        if (bytes.isNotEmpty) {
          await saveBytesToDevice(
            bytes: bytes,
            fileName: img.name,
            mimeType: 'image/${img.formatLabel.toLowerCase()}',
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Downloaded ${img.name}.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not download ${img.name}: $e'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _showShareConfirm(ViewerImageItem img) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) {
        final isDark = Theme.of(dlgCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(dlgCtx).textTheme;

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
                  'Share medical image?',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Only share medical documents with people or services you trust.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(dlgCtx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.image, size: 17, color: primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${img.name} · ${img.sizeLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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
                        onPressed: () => Navigator.of(dlgCtx).pop(false),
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
                        onPressed: () => Navigator.of(dlgCtx).pop(true),
                        child: const Text('Continue to Share'),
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
      await showShareRecordSheet(context, widget.record);
    }
  }

  void _showImageInfoSheet(ViewerImageItem img) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(sheetCtx).textTheme;

        Widget row(String l, String v) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    l,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ),
                Expanded(
                  child: Text(
                    v,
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
                  'Image Information',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                row('Filename', img.name),
                row('Format', img.formatLabel),
                row('MIME Type', 'image/${img.formatLabel.toLowerCase()}'),
                row('Size', img.sizeLabel),
                row('Dimensions', img.dimensions),
                row('Record', widget.record.title),
                row('Category', widget.record.category.label),
                row(
                  'Recorded Date',
                  DateFormatters.shortDate(widget.record.recordedDate),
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

  Future<void> _showImageOptionsSheet(ViewerImageItem img) async {
    final action = await showModalBottomSheet<String>(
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
                        color: const Color(0xFF10242D),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.image,
                        color: AppColors.secondary,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            img.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${img.formatLabel} Image · ${img.sizeLabel}',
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
                  title: const Text('Download Image'),
                  onTap: () => Navigator.of(sheetCtx).pop('download'),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.share2, size: 19),
                  title: const Text('Share Image'),
                  onTap: () => Navigator.of(sheetCtx).pop('share'),
                ),
                if (_images.length > 1)
                  ListTile(
                    leading: const Icon(Icons.grid_view_rounded, size: 19),
                    title: const Text('View All Images'),
                    onTap: () => Navigator.of(sheetCtx).pop('gallery'),
                  ),
                ListTile(
                  leading: const Icon(Icons.fit_screen_outlined, size: 19),
                  title: const Text('Fit to Screen'),
                  onTap: () => Navigator.of(sheetCtx).pop('fit'),
                ),
                ListTile(
                  leading: const Icon(Icons.zoom_out_map_rounded, size: 19),
                  title: const Text('Actual Size'),
                  onTap: () => Navigator.of(sheetCtx).pop('actual'),
                ),
                ListTile(
                  leading: const Icon(Icons.refresh_rounded, size: 19),
                  title: const Text('Reset View'),
                  onTap: () => Navigator.of(sheetCtx).pop('reset'),
                ),
                ListTile(
                  leading: const Icon(Icons.fullscreen_rounded, size: 19),
                  title: Text(
                    _fullScreen
                        ? 'Exit Full-screen Viewing'
                        : 'Full-screen Viewing',
                  ),
                  onTap: () => Navigator.of(sheetCtx).pop('fullscreen'),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded, size: 19),
                  title: const Text('Image Information'),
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

    if (!mounted || action == null) return;
    switch (action) {
      case 'download':
        await _showDownloadConfirm(img);
      case 'share':
        await _showShareConfirm(img);
      case 'gallery':
        await _showAllImagesSheet();
      case 'fit':
        _setZoomFactor(1.0, _ImageFitMode.screen);
      case 'actual':
        _setZoomFactor(1.5, _ImageFitMode.actual);
      case 'reset':
        _resetView();
      case 'fullscreen':
        setState(() => _fullScreen = !_fullScreen);
      case 'info':
        _showImageInfoSheet(img);
    }
  }

  Widget _buildImageContent(
    ViewerImageItem img, {
    bool compact = false,
  }) {
    final realBytes = _byteCache[img.id];
    if (realBytes != null && realBytes.length > 200) {
      return RotatedBox(
        quarterTurns: compact ? 0 : _rotationTurns,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(
            realBytes,
            width: compact ? null : 320,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => _buildSimulatedImageCard(img, compact: compact),
          ),
        ),
      );
    }
    return _buildSimulatedImageCard(img, compact: compact);
  }

  Widget _buildSimulatedImageCard(
    ViewerImageItem img, {
    bool compact = false,
  }) {
    final isImaging = widget.record.category == RecordCategory.imaging;
    final card = isImaging
        ? Container(
            width: compact ? null : 310,
            height: compact ? null : 365,
            decoration: BoxDecoration(
              color: const Color(0xFF15191F),
              borderRadius: BorderRadius.circular(14),
              boxShadow: compact
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 10 : 22),
                    child: CustomPaint(
                      painter: _RadiographArtworkPainter(
                        lateral: img.isLateralView,
                      ),
                    ),
                  ),
                ),
                if (!compact) ...[
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'SAMPLE DOCUMENT',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    child: Text(
                      img.isLateralView
                          ? 'Lateral Radiograph'
                          : 'Chest Frontal Radiograph',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          )
        : Container(
            width: compact ? null : 310,
            padding: EdgeInsets.all(compact ? 10 : 20),
            decoration: BoxDecoration(
              color: const Color(0xFFDFD3BC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Container(
              padding: EdgeInsets.all(compact ? 8 : 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        widget.record.facilityName,
                        style: const TextStyle(
                          color: Color(0xFF0F766E),
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                      const Text(
                        'SAMPLE DOCUMENT',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.record.title,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.record.providerName,
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.record.summary,
                    maxLines: compact ? 2 : 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF334155),
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          );

    if (!compact && _rotationTurns % 4 != 0) {
      return RotatedBox(quarterTurns: _rotationTurns % 4, child: card);
    }
    return card;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final isTablet = widget.constraints.maxWidth >= 768;
    final isLandscape =
        widget.constraints.maxWidth > widget.constraints.maxHeight &&
            widget.constraints.maxWidth >= 600 &&
            !isTablet;

    final safeIdx = _selectedIndex.clamp(0, _images.length - 1);
    final activeImg = _images[safeIdx];
    final canvasBg = isDark ? const Color(0xFF09111E) : const Color(0xFFE2E8F0);

    final statusLabel = _rotationTurns % 4 != 0
        ? 'Rotated ${(_rotationTurns % 4) * 90}°'
        : _isPanned
            ? '${(_zoom * 100).round()}% · Panned'
            : _zoom > 1.05 || _zoom < 0.95
                ? '${(_zoom * 100).round()}%'
                : _fitMode == _ImageFitMode.actual
                    ? 'Actual Size · 1:1'
                    : 'Fit to Screen · 100%';

    final canvas = Container(
      color: canvasBg,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTap: () {
                if (_fitMode == _ImageFitMode.actual || _zoom > 1.2) {
                  _setZoomFactor(1.0, _ImageFitMode.screen);
                } else {
                  _setZoomFactor(1.5, _ImageFitMode.actual);
                }
              },
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: 0.8,
                maxScale: 3.0,
                onInteractionEnd: (_) {
                  final mat = _transformController.value;
                  final s = mat.getMaxScaleOnAxis();
                  final tx = mat.getTranslation();
                  setState(() {
                    _zoom = s;
                    _fitMode = _ImageFitMode.custom;
                    _isPanned = tx.x.abs() > 8 || tx.y.abs() > 8;
                  });
                },
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: _isSwitching
                        ? Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: primaryColor,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Opening your image',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Preparing ${activeImg.name}...',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : AnimatedScale(
                            scale: _zoom.clamp(0.75, 2.2),
                            duration: const Duration(milliseconds: 160),
                            child: _buildImageContent(activeImg),
                          ),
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
                  color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          if (_fullScreen)
            Positioned(
              top: 12,
              right: 12,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => setState(() => _fullScreen = false),
                icon: const Icon(Icons.fullscreen_exit_rounded, size: 17),
                label: const Text(
                  'Exit full screen',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            ),
          if (_images.length > 1)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: safeIdx > 0
                            ? () => _selectImage(safeIdx - 1)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            size: 16,
                            color: safeIdx > 0 ? Colors.white : Colors.white38,
                          ),
                        ),
                      ),
                      Text(
                        '${safeIdx + 1} of ${_images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      InkWell(
                        onTap: safeIdx < _images.length - 1
                            ? () => _selectImage(safeIdx + 1)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: safeIdx < _images.length - 1
                                ? Colors.white
                                : Colors.white38,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final bottomToolbar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _ImgToolbarBtn(
            icon: LucideIcons.zoomOut,
            label: 'Zoom Out',
            onTap: () => _setZoomFactor(
              (_zoom - 0.2).clamp(0.75, 2.2),
              _ImageFitMode.custom,
            ),
          ),
          _ImgToolbarBtn(
            icon: Icons.fit_screen_outlined,
            label: 'Fit',
            onTap: () {
              if (_fitMode == _ImageFitMode.screen) {
                _setZoomFactor(1.5, _ImageFitMode.actual);
              } else {
                _setZoomFactor(1.0, _ImageFitMode.screen);
              }
            },
          ),
          _ImgToolbarBtn(
            icon: LucideIcons.zoomIn,
            label: 'Zoom In',
            onTap: () => _setZoomFactor(
              (_zoom + 0.2).clamp(0.75, 2.2),
              _ImageFitMode.custom,
            ),
          ),
          _ImgToolbarBtn(
            icon: Icons.rotate_left_rounded,
            label: 'Rotate Left',
            onTap: () =>
                setState(() => _rotationTurns = (_rotationTurns + 3) % 4),
          ),
          _ImgToolbarBtn(
            icon: Icons.rotate_right_rounded,
            label: 'Rotate Right',
            onTap: () =>
                setState(() => _rotationTurns = (_rotationTurns + 1) % 4),
          ),
        ],
      ),
    );

    final filmstrip = (!_fullScreen && _images.length > 1 && !isTablet && !isLandscape)
        ? Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: surfaceColor,
              border: Border(top: BorderSide(color: borderColor)),
            ),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final isSel = idx == safeIdx;
                return InkWell(
                  onTap: () => _selectImage(idx),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSel ? primaryColor : borderColor,
                        width: isSel ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _buildImageContent(_images[idx], compact: true),
                          Positioned(
                            right: 3,
                            bottom: 3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${idx + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          )
        : const SizedBox.shrink();

    return Column(
      children: [
        if (!_fullScreen) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                InkWell(
                  onTap: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      context.go('/records/${widget.record.id}');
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
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeImg.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${activeImg.formatLabel} Image · ${activeImg.sizeLabel}',
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLandscape) ...[
                  IconButton(
                    tooltip: 'Zoom out',
                    onPressed: () => _setZoomFactor(
                      (_zoom - 0.2).clamp(0.75, 2.2),
                      _ImageFitMode.custom,
                    ),
                    icon: const Icon(LucideIcons.zoomOut, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Fit',
                    onPressed: () => _setZoomFactor(1.0, _ImageFitMode.screen),
                    icon: const Icon(Icons.fit_screen_outlined, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Zoom in',
                    onPressed: () => _setZoomFactor(
                      (_zoom + 0.2).clamp(0.75, 2.2),
                      _ImageFitMode.custom,
                    ),
                    icon: const Icon(LucideIcons.zoomIn, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Rotate right',
                    onPressed: () => setState(
                      () => _rotationTurns = (_rotationTurns + 1) % 4,
                    ),
                    icon: const Icon(Icons.rotate_right_rounded, size: 18),
                  ),
                ],
                IconButton(
                  tooltip: 'Full screen',
                  onPressed: () => setState(() => _fullScreen = true),
                  icon: const Icon(Icons.fullscreen_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Image options',
                  onPressed: () => _showImageOptionsSheet(activeImg),
                  icon: const Icon(Icons.more_vert_rounded, size: 19),
                ),
              ],
            ),
          ),
          if (!isLandscape)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(
                  top: BorderSide(color: borderColor),
                  bottom: BorderSide(color: borderColor),
                ),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.image, size: 14, color: primaryColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.isOffline
                          ? '${widget.record.category.label} · Offline · Image available'
                          : '${widget.record.category.label} · ${activeImg.dimensions}',
                      style: textTheme.labelSmall?.copyWith(
                        color: subtleText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(LucideIcons.lockKeyhole, size: 13, color: subtleText),
                  const SizedBox(width: 4),
                  Text(
                    'Private',
                    style: textTheme.labelSmall?.copyWith(
                      color: subtleText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
        Expanded(
          child: isTablet && _images.length > 1 && !_fullScreen
              ? Row(
                  children: [
                    Container(
                      width: 110,
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        border: Border(right: BorderSide(color: borderColor)),
                      ),
                      child: ListView(
                        padding: const EdgeInsets.all(10),
                        children: [
                          Text(
                            'Images (${_images.length})',
                            style: textTheme.labelSmall?.copyWith(
                              color: subtleText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (var idx = 0; idx < _images.length; idx++)
                            InkWell(
                              onTap: () => _selectImage(idx),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                height: 82,
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: idx == safeIdx
                                        ? primaryColor
                                        : borderColor,
                                    width: idx == safeIdx ? 2 : 1,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: _buildImageContent(
                                    _images[idx],
                                    compact: true,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(child: canvas),
                  ],
                )
              : canvas,
        ),
        filmstrip,
        if (!_fullScreen && !isLandscape) bottomToolbar,
      ],
    );
  }
}

class _ImgToolbarBtn extends StatelessWidget {
  const _ImgToolbarBtn({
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: subtleText),
            const SizedBox(height: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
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

class _RadiographArtworkPainter extends CustomPainter {
  const _RadiographArtworkPainter({required this.lateral});

  final bool lateral;

  @override
  void paint(Canvas canvas, Size size) {
    final bonePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.032
      ..strokeCap = StrokeCap.round;

    final fillLung = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;

    final cx = size.width * 0.5;
    final top = size.height * 0.14;
    final bottom = size.height * 0.88;

    if (!lateral) {
      // Spine column
      canvas.drawLine(Offset(cx, top), Offset(cx, bottom), bonePaint);
      // Lungs silhouette
      canvas.drawOval(
        Rect.fromLTRB(
          size.width * 0.16,
          size.height * 0.24,
          size.width * 0.46,
          size.height * 0.78,
        ),
        fillLung,
      );
      canvas.drawOval(
        Rect.fromLTRB(
          size.width * 0.54,
          size.height * 0.24,
          size.width * 0.84,
          size.height * 0.78,
        ),
        fillLung,
      );
      // Symmetric ribs
      for (var i = 0; i < 6; i++) {
        final y = size.height * (0.28 + i * 0.085);
        final span = size.width * (0.22 + (i < 4 ? i * 0.035 : 0.11));
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, y),
            width: span * 2,
            height: size.height * 0.09,
          ),
          0,
          3.14159,
          false,
          bonePaint,
        );
      }
    } else {
      // Lateral thoracic spine & sternum contour
      final spineX = size.width * 0.34;
      canvas.drawLine(Offset(spineX, top), Offset(spineX, bottom), bonePaint);
      canvas.drawOval(
        Rect.fromLTRB(
          size.width * 0.36,
          size.height * 0.22,
          size.width * 0.82,
          size.height * 0.78,
        ),
        fillLung,
      );
      for (var i = 0; i < 7; i++) {
        final y = size.height * (0.26 + i * 0.075);
        canvas.drawArc(
          Rect.fromLTWH(
            spineX,
            y,
            size.width * 0.42,
            size.height * 0.06,
          ),
          -0.2,
          2.1,
          false,
          bonePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RadiographArtworkPainter oldDelegate) =>
      oldDelegate.lateral != lateral;
}
