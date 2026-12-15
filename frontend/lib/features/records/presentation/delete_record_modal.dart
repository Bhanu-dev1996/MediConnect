import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _DeleteModalStage {
  confirm,
  saveCopyFirst,
  submitting,
  removed,
  failed,
}

Future<bool> showRedesignedDeleteRecordSheet(
  BuildContext context,
  WidgetRef ref,
  MedicalRecord record,
) async {
  final size = MediaQuery.sizeOf(context);
  final useDialog = size.width >= 600;

  bool? removedResult;
  if (useDialog) {
    removedResult = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Theme.of(ctx).brightness == Brightness.dark
            ? AppColors.darkSurface
            : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 500,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
          ),
          child: _DeleteRecordModalBody(
            record: record,
            ref: ref,
            isDialog: true,
          ),
        ),
      ),
    );
  } else {
    removedResult = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkSurface
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.92,
        ),
        child: _DeleteRecordModalBody(
          record: record,
          ref: ref,
          isDialog: false,
        ),
      ),
    );
  }

  final deleted = removedResult == true;
  if (deleted && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF0E1D2B),
        content: const Row(
          children: [
            Icon(
              LucideIcons.circleCheck,
              size: 18,
              color: AppColors.secondary,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Medical record removed. Document cleanup is in progress.',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
  return deleted;
}

class _DeleteRecordModalBody extends ConsumerStatefulWidget {
  const _DeleteRecordModalBody({
    required this.record,
    required this.ref,
    required this.isDialog,
  });

  final MedicalRecord record;
  final WidgetRef ref;
  final bool isDialog;

  @override
  ConsumerState<_DeleteRecordModalBody> createState() =>
      _DeleteRecordModalBodyState();
}

class _DeleteRecordModalBodyState
    extends ConsumerState<_DeleteRecordModalBody> {
  _DeleteModalStage _stage = _DeleteModalStage.confirm;
  bool _attachmentsExpanded = false;
  bool _acknowledged = false;
  bool _documentsSaved = false;
  String? _errorMessage;

  List<({String name, String sizeLabel, double sizeMb})> get _docs {
    final raw = (widget.record.attachmentLabel ?? '').trim();
    if (raw.isEmpty) {
      final base = widget.record.title.trim().replaceAll(' ', '_');
      return [(name: '$base.pdf', sizeLabel: '3.2 MB', sizeMb: 3.2)];
    }
    final names = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (names.isEmpty) {
      return [(name: 'Medical_Record.pdf', sizeLabel: '3.2 MB', sizeMb: 3.2)];
    }
    return names.map((name) {
      final lower = name.toLowerCase();
      final isImg = lower.endsWith('.jpg') ||
          lower.endsWith('.jpeg') ||
          lower.endsWith('.png');
      final mb = isImg ? 2.4 : 3.2;
      return (name: name, sizeLabel: '${mb.toStringAsFixed(1)} MB', sizeMb: mb);
    }).toList();
  }

  String get _totalSizeLabel {
    final total = _docs.fold<double>(0.0, (s, d) => s + d.sizeMb);
    return '${total.toStringAsFixed(1)} MB';
  }

  Future<void> _submitDeletion() async {
    setState(() {
      _stage = _DeleteModalStage.submitting;
      _errorMessage = null;
    });

    try {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await widget.ref
          .read(recordsControllerProvider.notifier)
          .deleteRecord(widget.record.id);
      if (!mounted) return;
      setState(() => _stage = _DeleteModalStage.removed);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _DeleteModalStage.failed;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _DeleteModalStage.failed;
        _errorMessage =
            'Your medical record has not been removed. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final isOffline = ref.watch(dashboardOfflineProvider);

    return SafeArea(
      top: widget.isDialog,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          widget.isDialog ? 18 : 4,
          20,
          20,
        ),
        child: switch (_stage) {
          _DeleteModalStage.confirm => _buildConfirmStage(
              context,
              isDark: isDark,
              textPrimary: textPrimary,
              muted: muted,
              border: border,
              accent: accent,
              isOffline: isOffline,
            ),
          _DeleteModalStage.saveCopyFirst => _buildSaveCopyStage(
              context,
              isDark: isDark,
              textPrimary: textPrimary,
              muted: muted,
              border: border,
              accent: accent,
            ),
          _DeleteModalStage.submitting => _buildSubmittingStage(
              context,
              isDark: isDark,
              textPrimary: textPrimary,
              muted: muted,
              border: border,
              accent: accent,
            ),
          _DeleteModalStage.removed => _buildRemovedStage(
              context,
              isDark: isDark,
              textPrimary: textPrimary,
              muted: muted,
              accent: accent,
            ),
          _DeleteModalStage.failed => _buildFailedStage(
              context,
              isDark: isDark,
              textPrimary: textPrimary,
              muted: muted,
              border: border,
            ),
        },
      ),
    );
  }

  Widget _buildCloseRow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceAlt =
        isDark ? AppColors.darkBackground : const Color(0xFFF1F5F9);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    return Align(
      alignment: Alignment.centerRight,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(false),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: surfaceAlt, shape: BoxShape.circle),
          child: Icon(Icons.close_rounded, size: 17, color: textPrimary),
        ),
      ),
    );
  }

  Widget _buildRecordSummaryTile(
    BuildContext context, {
    required bool isDark,
    required Color border,
    required Color textPrimary,
    required Color muted,
  }) {
    final visual = recordCategoryVisual(widget.record.category, isDark: isDark);
    final cardBg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: visual.tint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(visual.icon, size: 19, color: visual.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: visual.tint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.record.category.label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: visual.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.record.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${DateFormatters.shortDate(widget.record.recordedDate)} • '
                  '${_docs.length} ${_docs.length == 1 ? 'document' : 'documents'} • '
                  '$_totalSizeLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmStage(
    BuildContext context, {
    required bool isDark,
    required Color textPrimary,
    required Color muted,
    required Color border,
    required Color accent,
    required bool isOffline,
  }) {
    final docs = _docs;
    final canDelete = _acknowledged && !isOffline;
    final cardBg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCloseRow(context),
        if (_documentsSaved) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.circleCheck, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Documents saved. Confirm below if you still want to delete this record.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (isOffline) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF34181E)
                  : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF7F1D1D)
                    : const Color(0xFFFCA5A5),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 16,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "You're offline. Connect to the internet to delete this medical record.",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? const Color(0xFF7F1D1D)
                    : const Color(0xFFFCA5A5),
              ),
            ),
            child: const Icon(
              LucideIcons.trash2,
              size: 22,
              color: Color(0xFFDC2626),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Delete Medical Record?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "This record and its attached documents will be removed from your Healora account. You won't be able to restore them through the app.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        _buildRecordSummaryTile(
          context,
          isDark: isDark,
          border: border,
          textPrimary: textPrimary,
          muted: muted,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'Documents included',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
            ),
            if (docs.length > 1)
              InkWell(
                onTap: () => setState(
                    () => _attachmentsExpanded = !_attachmentsExpanded),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _attachmentsExpanded
                          ? 'Hide documents'
                          : 'Show all ${docs.length} documents',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      _attachmentsExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: accent,
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (docs.length == 1 || _attachmentsExpanded) ...[
          ...docs.map(
            (d) => Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.fileText, size: 15, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      d.name,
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
                    d.sizeLabel,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ],
        Text(
          docs.length == 1
              ? 'This attached document will be deleted.'
              : 'All ${docs.length} attached documents will be deleted.',
          style: TextStyle(fontSize: 11.5, color: muted),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What will be removed?',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...[
                'Medical record information',
                'All attached documents',
                'Record notes and tags',
                'Entries in your medical timeline',
                'Associated entries in your medical record collection',
              ].map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Deleting a medical record does not delete appointments, consultations, medication reminders, or independently stored health readings.',
                style: TextStyle(fontSize: 11.5, color: muted, height: 1.35),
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Storage to be released',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    _totalSizeLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'Storage usage will update after document cleanup is completed.',
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF34181E) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                LucideIcons.triangleAlert,
                size: 17,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This action cannot be undone.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFB91C1C),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Make sure you have saved any documents you may need before deleting this record.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: isDark
                            ? const Color(0xFFFEE2E2)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => setState(() => _acknowledged = !_acknowledged),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    color: _acknowledged ? accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _acknowledged ? accent : muted.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                  ),
                  child: _acknowledged
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'I understand that this record and its documents will be deleted.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            onPressed: () =>
                setState(() => _stage = _DeleteModalStage.saveCopyFirst),
            style: TextButton.styleFrom(foregroundColor: accent),
            icon: const Icon(LucideIcons.download, size: 15),
            label: const Text(
              'Download Documents First',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            key: const Key('confirmDeleteRecordButton'),
            onPressed: canDelete ? _submitDeletion : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              disabledBackgroundColor: isDark
                  ? const Color(0xFF1F2D3A)
                  : const Color(0xFFD5DCE4),
              disabledForegroundColor:
                  isDark ? Colors.white38 : const Color(0xFF64748B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(LucideIcons.trash2, size: 16),
            label: const Text(
              'Delete Record',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: textPrimary),
            child: const Text(
              'Keep Record',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveCopyStage(
    BuildContext context, {
    required bool isDark,
    required Color textPrimary,
    required Color muted,
    required Color border,
    required Color accent,
  }) {
    final docs = _docs;
    final cardBg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCloseRow(context),
        const SizedBox(height: 6),
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.download, size: 22, color: accent),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Save a Copy First',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Download your ${docs.length} ${docs.length == 1 ? 'document' : 'documents'} ($_totalSizeLabel) before deciding whether to delete this record.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
        ),
        const SizedBox(height: 16),
        ...docs.map(
          (d) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.fileText, size: 15, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    d.name,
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
                  d.sizeLabel,
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () {
              setState(() {
                _documentsSaved = true;
                _stage = _DeleteModalStage.confirm;
              });
            },
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(LucideIcons.download, size: 16),
            label: Text(
              'Download All Documents ($_totalSizeLabel)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: TextButton(
            onPressed: () =>
                setState(() => _stage = _DeleteModalStage.confirm),
            style: TextButton.styleFrom(foregroundColor: textPrimary),
            child: const Text(
              'Back to Deletion',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmittingStage(
    BuildContext context, {
    required bool isDark,
    required Color textPrimary,
    required Color muted,
    required Color border,
    required Color accent,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCloseRow(context),
        const SizedBox(height: 14),
        Center(
          child: SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(strokeWidth: 3, color: accent),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Submitting deletion request...',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Please wait while we process your request.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: muted),
        ),
        const SizedBox(height: 16),
        _buildRecordSummaryTile(
          context,
          isDark: isDark,
          border: border,
          textPrimary: textPrimary,
          muted: muted,
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildRemovedStage(
    BuildContext context, {
    required bool isDark,
    required Color textPrimary,
    required Color muted,
    required Color accent,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCloseRow(context),
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.circleCheck, size: 24, color: accent),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Record removed.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'This record has been removed from your medical records. Its attached documents are being cleaned up securely.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Document cleanup pending...',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Done',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFailedStage(
    BuildContext context, {
    required bool isDark,
    required Color textPrimary,
    required Color muted,
    required Color border,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCloseRow(context),
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.triangleAlert,
              size: 22,
              color: Color(0xFFDC2626),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          "Couldn't delete this record.",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _errorMessage ??
              'Your medical record has not been removed. Please try again.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _submitDeletion,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Try Again',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: OutlinedButton.styleFrom(
              foregroundColor: textPrimary,
              side: BorderSide(color: border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Keep Record',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

Future<bool> showRedesignedBulkDeleteRecordsSheet(
  BuildContext context,
  int count, {
  List<MedicalRecord> records = const [],
}) async {
  var acknowledged = false;

  final totalDocs = records.isEmpty
      ? count
      : records.fold<int>(
          0,
          (sum, r) {
            final raw = (r.attachmentLabel ?? '').trim();
            if (raw.isEmpty) return sum + 1;
            final c = raw.split(',').where((e) => e.trim().isNotEmpty).length;
            return sum + (c == 0 ? 1 : c);
          },
        );
  final totalMb = records.isEmpty
      ? (count * 2.4)
      : records.fold<double>(0.0, (sum, r) => sum + estimateRecordSizeMb(r));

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
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final textPrimary =
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
        final muted =
            isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final accent = isDark ? AppColors.secondary : AppColors.primary;
        final cardBg =
            isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF421C22)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Bulk deletion',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      icon: const Icon(Icons.close_rounded, size: 19),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Delete $count Selected ${count == 1 ? 'Record' : 'Records'}?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$count ${count == 1 ? 'record' : 'records'} • $totalDocs ${totalDocs == 1 ? 'document' : 'documents'} • ${totalMb.toStringAsFixed(1)} MB of shared storage to be released.',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                if (records.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: records.take(5).map((r) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.title,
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
                                'Ready',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(13),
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
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.triangleAlert,
                        size: 17,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'This action cannot be undone.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFFB91C1C),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Make sure you have saved any documents you may need before deleting these records.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? const Color(0xFFFEE2E2)
                                    : const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => setModalState(() => acknowledged = !acknowledged),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: acknowledged ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: acknowledged
                                  ? accent
                                  : muted.withValues(alpha: 0.6),
                              width: 1.5,
                            ),
                          ),
                          child: acknowledged
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'I understand that these records and their documents will be deleted.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed:
                        acknowledged ? () => Navigator.of(ctx).pop(true) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: isDark
                          ? const Color(0xFF1F2D3A)
                          : const Color(0xFFD5DCE4),
                      disabledForegroundColor:
                          isDark ? Colors.white38 : const Color(0xFF64748B),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(LucideIcons.trash2, size: 16),
                    label: Text(
                      'Delete $count ${count == 1 ? 'Record' : 'Records'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
                      'Keep Records',
                      style: TextStyle(fontWeight: FontWeight.w700),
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
  return confirmed == true;
}
