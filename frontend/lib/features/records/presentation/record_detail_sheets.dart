import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';

/// Prompts user to choose which document attachment to open when a record has multiple files.
Future<UploadDraftFile?> showSelectDocumentSheet(
  BuildContext context, {
  required List<UploadDraftFile> documents,
}) {
  return showModalBottomSheet<UploadDraftFile>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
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
                          'Select a Document',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Choose the document you want to view.',
                          style: textTheme.bodySmall?.copyWith(color: subtleText),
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
              for (final doc in documents)
                InkWell(
                  onTap: () => Navigator.of(sheetCtx).pop(doc),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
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
                            color: doc.isPdf
                                ? (isDark
                                    ? const Color(0xFF35181C)
                                    : AppColors.errorBg)
                                : (isDark
                                    ? const Color(0xFF103132)
                                    : const Color(0xFFCCFBF1)),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            doc.isPdf ? LucideIcons.fileText : LucideIcons.image,
                            color: doc.isPdf ? AppColors.error : primaryColor,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doc.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${doc.extensionLabel} · ${doc.sizeLabel}',
                                style: textTheme.labelSmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 19,
                          color: subtleText,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Action sheet for an individual attached document (`open`, `download`, `share`).
Future<String?> showDocumentOptionsSheet(
  BuildContext context, {
  required UploadDraftFile file,
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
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
              Text(
                'Document Options',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${file.name} · ${file.sizeLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(LucideIcons.eye, size: 19),
                title: const Text('Open Document'),
                onTap: () => Navigator.of(sheetCtx).pop('open'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.download, size: 19),
                title: const Text('Download Document'),
                onTap: () => Navigator.of(sheetCtx).pop('download'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.share2, size: 19),
                title: const Text('Share Document'),
                onTap: () => Navigator.of(sheetCtx).pop('share'),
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
}

/// Top-right overflow sheet (`Record Options`: View, Edit, Download, Share, Delete).
Future<String?> showRecordOptionsSheet(
  BuildContext context, {
  required MedicalRecord record,
  required int docCount,
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final textTheme = Theme.of(sheetCtx).textTheme;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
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
                          record.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)}',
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
                    onTap: () => Navigator.of(sheetCtx).pop(),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkBackground
                            : const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(LucideIcons.eye, size: 19),
                title: const Text('View Record'),
                onTap: () => Navigator.of(sheetCtx).pop('view'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.pencil, size: 19),
                title: const Text('Edit Record'),
                onTap: () => Navigator.of(sheetCtx).pop('edit'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.download, size: 19),
                title: const Text('Download Documents'),
                onTap: () => Navigator.of(sheetCtx).pop('download'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.share2, size: 19),
                title: const Text('Share Documents'),
                onTap: () => Navigator.of(sheetCtx).pop('share'),
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: () => Navigator.of(sheetCtx).pop('delete'),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF34181E)
                        : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF7F1D1D)
                          : const Color(0xFFFCA5A5),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        LucideIcons.trash2,
                        size: 18,
                        color: AppColors.error,
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Delete Record',
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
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
      );
    },
  );
}

/// Multi-select sheet for Download Documents or Share Documents actions.
Future<List<UploadDraftFile>?> showMultiDocumentPickerActionSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String footerNote,
  required String actionVerb,
  required List<UploadDraftFile> documents,
}) {
  final selectedIds = <String>{
    if (documents.isNotEmpty) documents.first.id,
  };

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
                const SizedBox(height: 12),
                for (final doc in documents)
                  InkWell(
                    onTap: () => setModalState(() {
                      if (selectedIds.contains(doc.id)) {
                        selectedIds.remove(doc.id);
                      } else {
                        selectedIds.add(doc.id);
                      }
                    }),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: selectedIds.contains(doc.id)
                            ? (isDark
                                ? const Color(0xFF103132)
                                : const Color(0xFFF0FDFA))
                            : surfaceColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selectedIds.contains(doc.id)
                              ? primaryColor
                              : borderColor,
                          width: selectedIds.contains(doc.id) ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selectedIds.contains(doc.id)
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: selectedIds.contains(doc.id)
                                ? primaryColor
                                : subtleText,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              doc.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            doc.sizeLabel,
                            style: textTheme.labelSmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  footerNote,
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: selectedIds.isEmpty
                      ? null
                      : () {
                          final picked = documents
                              .where((d) => selectedIds.contains(d.id))
                              .toList();
                          Navigator.of(ctx).pop(picked);
                        },
                  child: Text('$actionVerb Selected (${selectedIds.length})'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
