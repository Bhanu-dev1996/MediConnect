import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';

/// Builds a crisp simulated preview card for either a PDF page or image document.
Widget buildDocumentSimulatedPage({
  required UploadDraftFile file,
  required int page,
  required bool isDark,
}) {
  final card = Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
      ),
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
    ),
    child: file.isPdf
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Metro Diagnostics Lab',
                    style: TextStyle(
                      color: isDark
                          ? AppColors.secondary
                          : AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    'Page $page',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                page == 1
                    ? 'Complete Blood Count (Sample)'
                    : 'Additional Report Notes · Page $page',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Divider(
                height: 1,
                color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
              ),
              const SizedBox(height: 8),
              _metricRow('Hemoglobin', '14.2 g/dL', isDark),
              _metricRow('WBC Count', '6,800 /uL', isDark),
              _metricRow('Platelets', '245,000 /uL', isDark),
              const SizedBox(height: 10),
              Text(
                'Sample Report • Dr. Arjun Mehta',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white54 : AppColors.textSecondary,
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'City Care Clinic',
                    style: TextStyle(
                      color: isDark
                          ? AppColors.secondary
                          : AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    '10 Dec 2026',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Prescription (Sample)',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Dr. Rohan Patel — General Medicine',
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white60 : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '1. Tab. Vitamin D3 (60,000 IU) — Weekly\n2. Tab. Calcium 500mg — Once daily',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: isDark ? Colors.white70 : AppColors.textPrimary,
                ),
              ),
            ],
          ),
  );

  if (file.rotationTurns % 4 != 0) {
    return RotatedBox(quarterTurns: file.rotationTurns % 4, child: card);
  }
  return card;
}

Widget _metricRow(String label, String value, bool isDark) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2.5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: isDark ? Colors.white70 : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}

/// Full-screen PDF / Image document inspection overlay with interactive zoom & page controls.
Future<int?> showFullScreenDocumentPreview(
  BuildContext context, {
  required UploadDraftFile file,
  int initialPage = 1,
}) async {
  var currentPage = initialPage.clamp(1, file.pageCount);
  var zoomPct = 100;
  var rotationTurns = file.rotationTurns;
  final controller = TransformationController();

  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF0B1424),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(ctx).pop(rotationTurns),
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
                            file.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            file.isPdf
                                ? 'Page $currentPage of ${file.pageCount}'
                                : '${file.sizeLabel} • Preview zoomed ($zoomPct%)',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        controller.value = Matrix4.identity();
                        setModalState(() => zoomPct = 100);
                      },
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: InteractiveViewer(
                    transformationController: controller,
                    minScale: 1.0,
                    maxScale: 3.0,
                    onInteractionEnd: (_) {
                      final s = controller.value.getMaxScaleOnAxis();
                      setModalState(() => zoomPct = (s * 100).round());
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: buildDocumentSimulatedPage(
                          file: file.copyWith(rotationTurns: rotationTurns),
                          page: currentPage,
                          isDark: false,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                decoration: const BoxDecoration(
                  color: Color(0xFF111C2D),
                  border: Border(top: BorderSide(color: Colors.white10)),
                ),
                child: file.isPdf
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: currentPage > 1
                                ? () => setModalState(() => currentPage -= 1)
                                : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                            color: Colors.white,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              'Page $currentPage of ${file.pageCount} · $zoomPct%',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: currentPage < file.pageCount
                                ? () => setModalState(() => currentPage += 1)
                                : null,
                            icon: const Icon(Icons.chevron_right_rounded),
                            color: Colors.white,
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                            ),
                            onPressed: () => setModalState(
                              () => rotationTurns = (rotationTurns + 1) % 4,
                            ),
                            icon: const Icon(LucideIcons.rotateCw, size: 16),
                            label: const Text('Rotate 90°'),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.secondary,
                              foregroundColor: const Color(0xFF0B1424),
                            ),
                            onPressed: () =>
                                Navigator.of(ctx).pop(rotationTurns),
                            child: const Text('Done'),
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

/// Dark image rotation editor matching the Image Rotation design board.
Future<int?> showRotateDocumentEditor(
  BuildContext context, {
  required UploadDraftFile file,
}) async {
  var turns = file.rotationTurns;
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF0B1424),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    const Text(
                      'Rotate Document',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setModalState(() => turns = 0),
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: buildDocumentSimulatedPage(
                        file: file.copyWith(rotationTurns: turns),
                        page: 1,
                        isDark: false,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFF152236),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white12),
                          ),
                          onPressed: () => setModalState(
                            () => turns = (turns + 3) % 4,
                          ),
                          icon: const Icon(Icons.rotate_left_rounded, size: 18),
                          label: const Text('Left 90°'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFF152236),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white12),
                          ),
                          onPressed: () => setModalState(
                            () => turns = (turns + 1) % 4,
                          ),
                          icon: const Icon(Icons.rotate_right_rounded, size: 18),
                          label: const Text('Right 90°'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: const Color(0xFF0B1424),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(turns),
                      child: const Text('Apply'),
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

/// Dark image crop editor with aspect presets (`Free`, `Original`, `4:3`, `A4`),
/// reset confirmation, and applying progress state.
Future<String?> showCropDocumentEditor(
  BuildContext context, {
  required UploadDraftFile file,
}) async {
  var aspect = file.cropAspect;
  var applying = false;
  const presets = ['Free', 'Original', '4:3', 'A4'];

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF0B1424),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final double framePadding = switch (aspect) {
          '4:3' => 14,
          'A4' => 24,
          'Free' => 8,
          _ => 0,
        };

        return SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                        const Text(
                          'Crop Document',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final reset = await _showResetAdjustmentsSheet(ctx);
                            if (reset == true) {
                              setModalState(() => aspect = 'Original');
                            }
                          },
                          child: const Text(
                            'Reset',
                            style: TextStyle(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Container(
                          padding: EdgeInsets.all(framePadding),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.secondary,
                              width: 2,
                            ),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 360),
                            child: buildDocumentSimulatedPage(
                              file: file,
                              page: 1,
                              isDark: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Keep all important information inside the crop area.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final p in presets)
                              InkWell(
                                onTap: () => setModalState(() => aspect = p),
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: aspect == p
                                        ? AppColors.secondary
                                        : const Color(0xFF172336),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Text(
                                    p,
                                    style: TextStyle(
                                      color: aspect == p
                                          ? const Color(0xFF0B1424)
                                          : Colors.white70,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.secondary,
                            foregroundColor: const Color(0xFF0B1424),
                          ),
                          onPressed: applying
                              ? null
                              : () async {
                                  setModalState(() => applying = true);
                                  await Future<void>.delayed(
                                    const Duration(milliseconds: 240),
                                  );
                                  if (ctx.mounted) {
                                    Navigator.of(ctx).pop(aspect);
                                  }
                                },
                          child: const Text('Apply Crop'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (applying)
                Positioned.fill(
                  child: Container(
                    color: const Color(0xFF0B1424).withValues(alpha: 0.78),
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
                              'Applying your changes...',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

Future<bool?> _showResetAdjustmentsSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    backgroundColor: const Color(0xFF111C2D),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Reset adjustments?',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Your crop and rotation changes will reset to the original captured image.',
              style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                    child: const Text('Keep Edits'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: const Color(0xFF0B1424),
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(true),
                    child: const Text('Reset'),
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

/// Rename document bottom sheet preserving file extension and checking special chars / duplicates.
Future<String?> showRenameDocumentSheet(
  BuildContext context, {
  required UploadDraftFile file,
  required List<UploadDraftFile> siblingFiles,
}) async {
  final dotIdx = file.name.lastIndexOf('.');
  final baseName = dotIdx > 0 ? file.name.substring(0, dotIdx) : file.name;
  final extWithDot = dotIdx > 0
      ? file.name.substring(dotIdx)
      : '.${file.extensionLabel.toLowerCase()}';

  final controller = TextEditingController(text: baseName);
  String? errorText;

  return showModalBottomSheet<String>(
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

        void validateAndSave() {
          final raw = controller.text.trim();
          if (raw.isEmpty) {
            setModalState(() => errorText = 'Document name is required.');
            return;
          }
          if (RegExp(r'[\\/:*?"<>|]').hasMatch(raw)) {
            setModalState(
              () => errorText = 'Filename cannot contain special characters.',
            );
            return;
          }
          final candidate = '$raw$extWithDot'.toLowerCase();
          final dup = siblingFiles.any(
            (f) => f.id != file.id && f.name.trim().toLowerCase() == candidate,
          );
          if (dup) {
            setModalState(
              () => errorText = 'Another attachment already uses this name.',
            );
            return;
          }
          Navigator.of(ctx).pop('$raw$extWithDot');
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Rename Document',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Document Name',
                  style: textTheme.labelMedium?.copyWith(
                    color: subtleText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        autofocus: true,
                        onChanged: (_) {
                          if (errorText != null) {
                            setModalState(() => errorText = null);
                          }
                        },
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: surfaceColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: errorText != null
                                  ? AppColors.error
                                  : borderColor,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: errorText != null
                                  ? AppColors.error
                                  : primaryColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        extWithDot,
                        style: textTheme.labelLarge?.copyWith(
                          color: subtleText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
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
                          foregroundColor:
                              isDark ? AppColors.darkBackground : Colors.white,
                        ),
                        onPressed: validateAndSave,
                        child: const Text('Save Name'),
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

/// Remove attachment confirmation modal (`Cancel` / red `Remove Document`).
Future<bool> showRemoveDocumentConfirmSheet(
  BuildContext context, {
  required String fileName,
}) async {
  final result = await showModalBottomSheet<bool>(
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
                'Remove this document?',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$fileName will be removed from your medical record draft. Your original file will not be deleted.',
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
                      child: const Text('Cancel'),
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
                      child: const Text('Remove Document'),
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
  return result == true;
}

/// Manage Attachments sheet supporting drag-and-drop reorder, accessible up/down arrows, and removal.
Future<List<UploadDraftFile>?> showManageAttachmentsSheet(
  BuildContext context, {
  required List<UploadDraftFile> files,
}) async {
  final working = List<UploadDraftFile>.from(files);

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

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Manage Attachments',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Arrange your documents in the order you want them to appear.',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.45,
                  ),
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: working.length,
                    onReorder: (oldIndex, newIndex) {
                      setModalState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = working.removeAt(oldIndex);
                        working.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (_, idx) {
                      final f = working[idx];
                      return Container(
                        key: ValueKey(f.id),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            ReorderableDragStartListener(
                              index: idx,
                              child: Icon(
                                Icons.drag_indicator_rounded,
                                size: 20,
                                color: subtleText,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF103132)
                                    : const Color(0xFFCCFBF1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${idx + 1}',
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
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
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Move up',
                              onPressed: idx == 0
                                  ? null
                                  : () => setModalState(() {
                                        final item = working.removeAt(idx);
                                        working.insert(idx - 1, item);
                                      }),
                              icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Move down',
                              onPressed: idx == working.length - 1
                                  ? null
                                  : () => setModalState(() {
                                        final item = working.removeAt(idx);
                                        working.insert(idx + 1, item);
                                      }),
                              icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Remove',
                              onPressed: () async {
                                final ok = await showRemoveDocumentConfirmSheet(
                                  ctx,
                                  fileName: f.name,
                                );
                                if (ok) {
                                  setModalState(() => working.removeAt(idx));
                                }
                              },
                              icon: Icon(
                                LucideIcons.trash2,
                                size: 17,
                                color: subtleText,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(working),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Quick Add More Documents sheet with Scan Document, Choose from Gallery, Browse Files.
Future<AddDocumentsStartMode?> showAddMoreQuickSheet(
  BuildContext context, {
  required int remainingSlots,
}) {
  return showModalBottomSheet<AddDocumentsStartMode>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(sheetCtx).textTheme;

      Widget rowItem({
        required AddDocumentsStartMode mode,
        required IconData icon,
        required Color iconColor,
        required String label,
      }) {
        return InkWell(
          onTap: () => Navigator.of(sheetCtx).pop(mode),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(icon, color: iconColor, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: subtleText, size: 19),
              ],
            ),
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
                'Add More Documents',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$remainingSlots attachment slot${remainingSlots == 1 ? '' : 's'} remaining (up to 5 total).',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 14),
              rowItem(
                mode: AddDocumentsStartMode.camera,
                icon: LucideIcons.camera,
                iconColor: primaryColor,
                label: 'Scan Document',
              ),
              rowItem(
                mode: AddDocumentsStartMode.gallery,
                icon: LucideIcons.image,
                iconColor: isDark
                    ? const Color(0xFF60A5FA)
                    : const Color(0xFF2563EB),
                label: 'Choose from Gallery',
              ),
              rowItem(
                mode: AddDocumentsStartMode.files,
                icon: LucideIcons.folderUp,
                iconColor: isDark
                    ? const Color(0xFFA78BFA)
                    : const Color(0xFF7C3AED),
                label: 'Browse Files',
              ),
            ],
          ),
        ),
      );
    },
  );
}
