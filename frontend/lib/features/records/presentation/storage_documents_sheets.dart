import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';

class StorageDocumentEntry {
  const StorageDocumentEntry({
    required this.id,
    required this.fileName,
    required this.record,
    required this.extensionLabel,
    required this.sizeMb,
  });

  final String id;
  final String fileName;
  final MedicalRecord record;
  final String extensionLabel;
  final double sizeMb;

  bool get isPdf => extensionLabel.toUpperCase() == 'PDF';

  String get sizeLabel => sizeMb < 1.0
      ? '${(sizeMb * 1024).round()} KB'
      : '${sizeMb.toStringAsFixed(1)} MB';
}

Future<void> showAboutYourStorageSheet(
  BuildContext context, {
  required double activeMb,
  required double pendingCleanupMb,
  required double availableMb,
  required double deviceCacheMb,
}) {
  return showModalBottomSheet<void>(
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
      final cardBg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'About Your Storage',
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Cloud storage quota (250 MB) and local device storage are managed separately.',
                style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    _StorageKvRow(
                      label: 'Active Documents',
                      value: '${activeMb.toStringAsFixed(1)} MB',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Pending Cleanup',
                      value: '${pendingCleanupMb.toStringAsFixed(1)} MB',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Available Capacity',
                      value: '${availableMb.toStringAsFixed(1)} MB',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Device Cache',
                      value: '${deviceCacheMb.toStringAsFixed(1)} MB (local only)',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload Limits',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Formats: PDF, JPG, JPEG, PNG, WEBP\nMax file size: 10 MB • Max 5 docs / record (50 MB)',
                      style: TextStyle(fontSize: 12, color: muted, height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 46,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Got It',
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

enum FreeUpSpaceAction {
  reviewLargeDocuments,
  reviewRecords,
  manageIncompleteUploads,
  checkPendingCleanup,
  clearTemporaryFiles,
}

Future<FreeUpSpaceAction?> showFreeUpSpaceSheet(
  BuildContext context, {
  required int largeCount,
  required double largeMb,
  required int activeRecordsCount,
  required bool hasIncompleteUploads,
  required double pendingCleanupMb,
  required double deviceCacheMb,
}) {
  return showModalBottomSheet<FreeUpSpaceAction>(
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

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Free Up Space',
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Review your storage and choose what you want to manage.',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
              const SizedBox(height: 14),
              _FreeUpOptionRow(
                icon: LucideIcons.fileText,
                title: 'Review Large Documents',
                subtitle:
                    'Cloud • $largeCount files using ${largeMb.toStringAsFixed(1)} MB',
                onTap: () => Navigator.of(ctx)
                    .pop(FreeUpSpaceAction.reviewLargeDocuments),
              ),
              const SizedBox(height: 8),
              _FreeUpOptionRow(
                icon: LucideIcons.folder,
                title: 'Review Medical Records',
                subtitle: 'Cloud • $activeRecordsCount active records',
                onTap: () =>
                    Navigator.of(ctx).pop(FreeUpSpaceAction.reviewRecords),
              ),
              if (hasIncompleteUploads) ...[
                const SizedBox(height: 8),
                _FreeUpOptionRow(
                  icon: LucideIcons.cloudUpload,
                  title: 'Manage Incomplete Uploads',
                  subtitle: 'Cloud • 1 unfinished session',
                  onTap: () => Navigator.of(ctx)
                      .pop(FreeUpSpaceAction.manageIncompleteUploads),
                ),
              ],
              if (pendingCleanupMb > 0) ...[
                const SizedBox(height: 8),
                _FreeUpOptionRow(
                  icon: LucideIcons.clock,
                  title: 'Check Pending Cleanup',
                  subtitle:
                      'Cloud • ${pendingCleanupMb.toStringAsFixed(1)} MB awaiting release',
                  onTap: () => Navigator.of(ctx)
                      .pop(FreeUpSpaceAction.checkPendingCleanup),
                ),
              ],
              const SizedBox(height: 8),
              _FreeUpOptionRow(
                icon: LucideIcons.trash2,
                title: 'Clear Temporary Files',
                subtitle:
                    'Device • ${deviceCacheMb.toStringAsFixed(1)} MB local cache',
                onTap: () => Navigator.of(ctx)
                    .pop(FreeUpSpaceAction.clearTemporaryFiles),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _FreeUpOptionRow extends StatelessWidget {
  const _FreeUpOptionRow({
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
    final bg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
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
              child: Icon(icon, size: 17, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: muted),
          ],
        ),
      ),
    );
  }
}

Future<bool> showCleanupDetailsSheet(
  BuildContext context, {
  required String statusLabel,
  required int stagedDocuments,
  required int deletedDocuments,
  required int remainingDocuments,
  required double releasedMb,
  required double remainingMb,
}) async {
  final refresh = await showModalBottomSheet<bool>(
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
      final cardBg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Cleanup Details',
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your removed medical records are cleaned up securely in the background.',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    const _StorageKvRow(
                      label: 'Deletion requested',
                      value: 'Today, 10:15 AM',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(label: 'Cleanup status', value: statusLabel),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Staged documents',
                      value: '$stagedDocuments',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Documents deleted',
                      value: '$deletedDocuments',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Documents remaining',
                      value: '$remainingDocuments',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Released storage',
                      value: '${releasedMb.toStringAsFixed(1)} MB',
                    ),
                    const SizedBox(height: 7),
                    _StorageKvRow(
                      label: 'Remaining storage',
                      value: '${remainingMb.toStringAsFixed(1)} MB',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: const Text(
                        'Close',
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
                          borderRadius: BorderRadius.circular(14),
                        ),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: const Text(
                        'Refresh Status',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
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
  return refresh == true;
}

Future<bool> showClearTempFilesConfirmSheet(
  BuildContext context, {
  required double estimatedMb,
}) async {
  final confirmed = await showModalBottomSheet<bool>(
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
      final cardBg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3832)
                        : const Color(0xFFD5F5EE),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(LucideIcons.trash2, size: 20, color: accent),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Clear Temporary Files?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This removes unused temporary document copies from this device. Your uploaded medical records will remain available in Healora.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: _StorageKvRow(
                  label: 'Estimated removable size',
                  value: '${estimatedMb.toStringAsFixed(1)} MB',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        minimumSize: const Size.fromHeight(46),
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
                          borderRadius: BorderRadius.circular(14),
                        ),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: const Text(
                        'Clear Files',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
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
  return confirmed == true;
}

Future<bool> showCancelIncompleteUploadSheet(BuildContext context) async {
  final confirmed = await showModalBottomSheet<bool>(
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

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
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
                    size: 20,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Cancel this upload?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Documents uploaded during this unfinished session will be scheduled for cleanup. Your existing medical records will not be affected.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 46,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Cancel Upload',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: TextButton.styleFrom(foregroundColor: textPrimary),
                  child: const Text(
                    'Keep Upload',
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
  return confirmed == true;
}

Future<void> showStorageDocumentOptionsSheet(
  BuildContext context,
  StorageDocumentEntry doc,
) async {
  final action = await showModalBottomSheet<String>(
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

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                doc.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${doc.record.title} • ${doc.extensionLabel} • ${doc.sizeLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(LucideIcons.eye, size: 18, color: textPrimary),
                title: const Text('Open Document'),
                onTap: () => Navigator.of(ctx).pop('open'),
              ),
              ListTile(
                leading:
                    Icon(LucideIcons.fileText, size: 18, color: textPrimary),
                title: const Text('View Medical Record'),
                onTap: () => Navigator.of(ctx).pop('record'),
              ),
              ListTile(
                leading:
                    Icon(LucideIcons.download, size: 18, color: textPrimary),
                title: const Text('Download Document'),
                onTap: () => Navigator.of(ctx).pop('download'),
              ),
              ListTile(
                leading: Icon(LucideIcons.share2, size: 18, color: textPrimary),
                title: const Text('Share Document'),
                onTap: () => Navigator.of(ctx).pop('share'),
              ),
              ListTile(
                leading: Icon(LucideIcons.pencil, size: 18, color: textPrimary),
                title: const Text('Manage Medical Record'),
                onTap: () => Navigator.of(ctx).pop('manage'),
              ),
              const SizedBox(height: 6),
              Text(
                'To remove this file from cloud storage, manage or delete its parent medical record.',
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  minimumSize: const Size.fromHeight(46),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (!context.mounted || action == null) return;
  switch (action) {
    case 'open':
      context.push('/records/${doc.record.id}/viewer');
    case 'record':
      context.push('/records/${doc.record.id}');
    case 'download':
      context.push(
        '/records/${doc.record.id}/share-download?mode=download&doc=${Uri.encodeComponent(doc.fileName)}',
      );
    case 'share':
      await showShareRecordSheet(context, doc.record, docName: doc.fileName);
    case 'manage':
      context.push('/records/${doc.record.id}/edit');
  }
}

class LargeDocumentsScreen extends StatefulWidget {
  const LargeDocumentsScreen({super.key, required this.documents});

  final List<StorageDocumentEntry> documents;

  @override
  State<LargeDocumentsScreen> createState() => _LargeDocumentsScreenState();
}

class _LargeDocumentsScreenState extends State<LargeDocumentsScreen> {
  String _query = '';
  String _selectedFormat = 'All';
  bool _largestFirst = true;

  List<StorageDocumentEntry> get _filtered {
    final q = _query.trim().toLowerCase();
    final list = widget.documents.where((d) {
      if (_selectedFormat != 'All') {
        final ext = d.extensionLabel.toUpperCase();
        if (_selectedFormat == 'JPEG') {
          if (ext != 'JPG' && ext != 'JPEG') return false;
        } else if (ext != _selectedFormat) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      return d.fileName.toLowerCase().contains(q) ||
          d.record.title.toLowerCase().contains(q);
    }).toList();

    list.sort(
      (a, b) => _largestFirst
          ? b.sizeMb.compareTo(a.sizeMb)
          : a.sizeMb.compareTo(b.sizeMb),
    );
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : const Color(0xFFF6F8FA);
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final filtered = _filtered;
    final totalMb = filtered.fold<double>(0.0, (s, d) => s + d.sizeMb);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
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
                          'Large Documents',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          '${widget.documents.length} documents • ${widget.documents.fold<double>(0.0, (s, d) => s + d.sizeMb).toStringAsFixed(1)} MB',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search by filename or record title',
                  prefixIcon: Icon(LucideIcons.search, size: 17, color: muted),
                  filled: true,
                  fillColor: surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: border),
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: ['All', 'PDF', 'JPEG', 'PNG', 'WEBP'].map((fmt) {
                  final selected = _selectedFormat == fmt;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => setState(() => _selectedFormat = fmt),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? accent : surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected ? accent : border,
                          ),
                        ),
                        child: Text(
                          fmt,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${filtered.length} ${filtered.length == 1 ? 'document' : 'documents'} • ${totalMb.toStringAsFixed(1)} MB',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () =>
                        setState(() => _largestFirst = !_largestFirst),
                    child: Row(
                      children: [
                        Icon(Icons.swap_vert_rounded, size: 15, color: muted),
                        const SizedBox(width: 4),
                        Text(
                          _largestFirst ? 'Largest First' : 'Smallest First',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final d = filtered[i];
                  return Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3832)
                                : const Color(0xFFD5F5EE),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            d.isPdf ? LucideIcons.fileText : LucideIcons.image,
                            size: 18,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                d.fileName,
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
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 19,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorageKvRow extends StatelessWidget {
  const _StorageKvRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 12.5, color: muted)),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
      ],
    );
  }
}
