import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';

enum ShareDownloadMode {
  share('Share'),
  download('Download'),
  export('Export');

  const ShareDownloadMode(this.label);
  final String label;
}

enum ExportFileFormat { original, zip }

/// Bottom sheet shown when tapping Share or Download from Record Details,
/// letting the user choose Share Documents, Download Documents, or Export Record.
Future<ShareDownloadMode?> showShareOrDownloadModeSheet(
  BuildContext context, {
  required String recordTitle,
  required int attachmentCount,
}) {
  return showModalBottomSheet<ShareDownloadMode>(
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
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;
      final accent = isDark ? AppColors.secondary : AppColors.primary;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Share or Download',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose how you want to export your medical documents.',
                style: TextStyle(fontSize: 13, color: muted),
              ),
              const SizedBox(height: 6),
              Text(
                '$recordTitle • $attachmentCount '
                '${attachmentCount == 1 ? 'attachment' : 'attachments'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const SizedBox(height: 16),
              _ModeChoiceCard(
                icon: LucideIcons.share2,
                title: 'Share Documents',
                subtitle: 'Send selected documents using other applications.',
                onTap: () => Navigator.of(ctx).pop(ShareDownloadMode.share),
              ),
              const SizedBox(height: 10),
              _ModeChoiceCard(
                icon: LucideIcons.download,
                title: 'Download Documents',
                subtitle: 'Save selected documents to your device.',
                onTap: () => Navigator.of(ctx).pop(ShareDownloadMode.download),
              ),
              const SizedBox(height: 10),
              _ModeChoiceCard(
                icon: LucideIcons.folderUp,
                title: 'Export Record',
                subtitle:
                    'Create an organized bundle of documents and optional record info.',
                onTap: () => Navigator.of(ctx).pop(ShareDownloadMode.export),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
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

class _ModeChoiceCard extends StatelessWidget {
  const _ModeChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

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
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3832)
                    : const Color(0xFFD5F5EE),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: muted, height: 1.35),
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

Future<bool> showShareConfirmationDialog(
  BuildContext context, {
  required int documentCount,
  required String totalSizeLabel,
  required ExportFileFormat format,
  required bool includeSummary,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;
      final accent = isDark ? AppColors.secondary : AppColors.primary;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Share selected documents?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'These documents may contain private health information. Make sure you trust the person or application you share them with.',
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            _DialogKeyValueCard(
              rows: [
                (
                  'Documents',
                  '$documentCount ${documentCount == 1 ? 'file' : 'files'} ($totalSizeLabel)',
                ),
                (
                  'File Format',
                  format == ExportFileFormat.original
                      ? 'Original Files'
                      : 'ZIP Archive',
                ),
                (
                  'Record Summary',
                  includeSummary ? 'Included' : 'Not Included',
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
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
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Continue to Share',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

Future<bool> showDownloadConfirmationDialog(
  BuildContext context, {
  required int documentCount,
  required String totalSizeLabel,
  required ExportFileFormat format,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;
      final accent = isDark ? AppColors.secondary : AppColors.primary;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Save documents to your device?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Downloaded documents may be accessible outside Healora depending on your selected storage location.',
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            _DialogKeyValueCard(
              rows: [
                (
                  'Selected Files',
                  '$documentCount ${documentCount == 1 ? 'file' : 'files'} ($totalSizeLabel)',
                ),
                (
                  'Format',
                  format == ExportFileFormat.original
                      ? 'Original Files'
                      : 'ZIP Archive',
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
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
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Choose Save Location',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

Future<String?> showNativeShareTargetSheet(
  BuildContext context, {
  required List<UploadDraftFile> files,
  required String summaryText,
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
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;
      final accent = isDark ? AppColors.secondary : AppColors.primary;

      final targets = [
        (icon: Icons.email_outlined, label: 'Email'),
        (icon: Icons.chat_bubble_outline_rounded, label: 'Messages'),
        (icon: Icons.wifi_tethering_rounded, label: 'Nearby'),
        (icon: LucideIcons.folder, label: 'Files'),
      ];

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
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
                          'Share ${files.length} '
                          '${files.length == 1 ? 'document' : 'documents'}',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          summaryText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(LucideIcons.share2, size: 18, color: muted),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: targets
                    .map(
                      (target) => InkWell(
                        onTap: () => Navigator.of(ctx).pop(target.label),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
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
                                child: Icon(target.icon, color: accent, size: 22),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                target.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: border),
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

Future<String?> showChooseSaveLocationSheet(BuildContext context) {
  var selected = 'Downloads';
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
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final textPrimary =
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
        final muted =
            isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final accent = isDark ? AppColors.secondary : AppColors.primary;

        final locations = [
          (icon: LucideIcons.folder, name: 'Downloads'),
          (icon: Icons.cloud_outlined, name: 'Device Storage / Documents'),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose Save Location',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'System file saver • Choose folder or storage',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 14),
                ...locations.map((loc) {
                  final isSelected = selected == loc.name;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: () => setModalState(() => selected = loc.name),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDark
                                  ? const Color(0xFF0E3832)
                                  : const Color(0xFFD5F5EE))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? accent : border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              loc.icon,
                              size: 18,
                              color: isSelected ? accent : muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                loc.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                LucideIcons.circleCheck,
                                size: 18,
                                color: accent,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 6),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(selected),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Save Here',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<bool> showCancelPreparationConfirmDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cancel document preparation?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Incomplete temporary files will be removed. Your original medical records will not be affected.',
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Continue Preparing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Cancel Export',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

class _DialogKeyValueCard extends StatelessWidget {
  const _DialogKeyValueCard({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        children: List.generate(rows.length, (idx) {
          final row = rows[idx];
          return Padding(
            padding: EdgeInsets.only(bottom: idx == rows.length - 1 ? 0 : 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: TextStyle(fontSize: 12, color: muted),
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
                      fontSize: 12.5,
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
