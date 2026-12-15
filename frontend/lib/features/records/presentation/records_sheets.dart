import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/delete_record_modal.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';
import 'package:mediconnect/features/records/presentation/share_download_sheet_and_modals.dart';
import 'package:mediconnect/features/records/presentation/vitals_trend_card.dart';

Future<void> showShareRecordSheet(
  BuildContext context,
  MedicalRecord record, {
  String? docName,
}) async {
  final raw = (record.attachmentLabel ?? '').trim();
  final docCount = raw.isEmpty
      ? 1
      : raw.split(',').where((e) => e.trim().isNotEmpty).length.clamp(1, 5);
  final chosenMode = await showShareOrDownloadModeSheet(
    context,
    recordTitle: record.title,
    attachmentCount: docCount,
  );
  if (!context.mounted || chosenMode == null) return;
  final docParam = docName != null && docName.isNotEmpty
      ? '&doc=${Uri.encodeComponent(docName)}'
      : '';
  await context.push(
    '/records/${record.id}/share-download?mode=${chosenMode.name}$docParam',
  );
}

Future<bool> showDeleteRecordSheet(
  BuildContext context,
  WidgetRef ref,
  MedicalRecord record,
) {
  return showRedesignedDeleteRecordSheet(context, ref, record);
}

Future<void> showRecordQuickActionsSheet(
  BuildContext context,
  WidgetRef ref,
  MedicalRecord record, {
  VoidCallback? onSelectRecord,
}) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final surfaceAlt =
          isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC);
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
      final textTheme = Theme.of(sheetCtx).textTheme;
      final visual = recordCategoryVisual(record.category, isDark: isDark);

      Widget actionTile({
        required String id,
        required IconData icon,
        required String label,
        bool isDestructive = false,
      }) {
        final color = isDestructive
            ? AppColors.error
            : Theme.of(sheetCtx).colorScheme.onSurface;
        return InkWell(
          onTap: () => Navigator.of(sheetCtx).pop(id),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 19, color: isDestructive ? color : subtleText),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: visual.tint,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(visual.icon, color: visual.accent, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)} • ${recordFileTypeLabel(record)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              actionTile(id: 'view', icon: LucideIcons.eye, label: 'View Record'),
              actionTile(
                id: 'edit',
                icon: LucideIcons.pencil,
                label: 'Edit Details',
              ),
              actionTile(
                id: 'download',
                icon: LucideIcons.download,
                label: 'Download Document',
              ),
              actionTile(
                id: 'share',
                icon: LucideIcons.share2,
                label: 'Share Record',
              ),
              if (onSelectRecord != null)
                actionTile(
                  id: 'select',
                  icon: Icons.check_box_outlined,
                  label: 'Select Record',
                ),
              Divider(height: 12, color: borderColor),
              actionTile(
                id: 'delete',
                icon: LucideIcons.trash2,
                label: 'Delete Record',
                isDestructive: true,
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: surfaceAlt,
                  side: BorderSide(color: borderColor),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => Navigator.of(sheetCtx).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (!context.mounted || action == null) return;
  switch (action) {
    case 'view':
      context.push('/records/${record.id}');
    case 'edit':
      context.push('/records/${record.id}/edit');
    case 'download':
      await context.push('/records/${record.id}/share-download?mode=download');
    case 'share':
      await showShareRecordSheet(context, record);
    case 'select':
      onSelectRecord?.call();
    case 'delete':
      await showDeleteRecordSheet(context, ref, record);
  }
}

Future<bool> showBulkDeleteRecordsSheet(
  BuildContext context,
  int count, {
  List<MedicalRecord> records = const [],
}) {
  return showRedesignedBulkDeleteRecordsSheet(
    context,
    count,
    records: records,
  );
}

void showMedicalHistorySheet(BuildContext context, WidgetRef ref) {
  final patient = ref.read(authControllerProvider).value;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Medical History & Allergies',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            Text(
              'Allergies: ${patient == null || patient.allergies.isEmpty ? 'None recorded' : patient.allergies.join(', ')}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            if (patient == null || patient.medicalHistory.isEmpty)
              const Text('No documented chronic conditions or history.')
            else
              for (final item in patient.medicalHistory)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.circle,
                        size: 8,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item)),
                    ],
                  ),
                ),
          ],
        ),
      ),
    ),
  );
}

void showStatSummaryDetailsSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Summary Details',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'All values are calculated from your active medical records in your configured timezone. Tap any card to filter your records.',
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void showRecordFilterSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => Consumer(
      builder: (ctx, sheetRef, _) {
        final filter = sheetRef.watch(recordsFilterProvider);
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filter Records',
                        style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        sheetRef.read(recordsFilterProvider.notifier).reset();
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Timeframe',
                  style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final tf in RecordsTimeframe.values)
                      ChoiceChip(
                        label: Text(tf.label),
                        selected: filter.timeframe == tf,
                        onSelected: (_) => sheetRef
                            .read(recordsFilterProvider.notifier)
                            .setTimeframe(tf),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Category',
                  style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('All Categories'),
                      selected: filter.category == null,
                      onSelected: (_) => sheetRef
                          .read(recordsFilterProvider.notifier)
                          .setCategory(null),
                    ),
                    for (final category in RecordCategory.values)
                      ChoiceChip(
                        label: Text(category.label),
                        selected: filter.category == category,
                        onSelected: (_) => sheetRef
                            .read(recordsFilterProvider.notifier)
                            .setCategory(category),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                AppSwitchListTile(
                  title: const Text('Only records with documents attached'),
                  value: filter.hasAttachmentOnly,
                  onChanged: (v) => sheetRef
                      .read(recordsFilterProvider.notifier)
                      .setHasAttachmentOnly(v),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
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

void showAllCategoriesSheet(
  BuildContext context,
  WidgetRef ref,
  List<MedicalRecord> allRecords,
) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
      final selectedCategory = ref.read(recordsFilterProvider).category;

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        builder: (ctx, scrollController) => SafeArea(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'All Record Categories',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  if (selectedCategory != null)
                    TextButton(
                      onPressed: () {
                        ref
                            .read(recordsFilterProvider.notifier)
                            .setCategory(null);
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Show All'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              for (final category in RecordCategory.values) ...[
                Builder(
                  builder: (_) {
                    final count =
                        allRecords.where((r) => r.category == category).length;
                    final visual =
                        recordCategoryVisual(category, isDark: isDark);
                    final isSelected = selectedCategory == category;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? primaryColor : borderColor,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: visual.tint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            visual.icon,
                            color: visual.accent,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          category.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '$count ${count == 1 ? 'record' : 'records'}',
                          style: TextStyle(color: subtleText),
                        ),
                        trailing: Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.chevron_right_rounded,
                          color: isSelected ? primaryColor : subtleText,
                        ),
                        onTap: () {
                          ref
                              .read(recordsFilterProvider.notifier)
                              .setCategory(isSelected ? null : category);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 8),
              const VitalsTrendCard(),
            ],
          ),
        ),
      );
    },
  );
}

void showRecordsTimelineSheet(
  BuildContext context,
  List<MedicalRecord> allRecords,
) {
  final sorted = [...allRecords]
    ..sort((a, b) => b.recordedDate.compareTo(a.recordedDate));

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        builder: (ctx, scrollController) => SafeArea(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Medical Timeline',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                '${sorted.length} records sorted newest first',
                style: Theme.of(ctx)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 14),
              if (sorted.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text('No medical records in your timeline yet.'),
                  ),
                )
              else
                for (final record in sorted)
                  Builder(
                    builder: (_) {
                      final visual =
                          recordCategoryVisual(record.category, isDark: isDark);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: visual.tint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              visual.icon,
                              color: visual.accent,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${DateFormatters.shortDate(record.recordedDate)} • ${record.category.label}',
                            style: TextStyle(color: subtleText),
                          ),
                          trailing:
                              Icon(Icons.chevron_right_rounded, color: subtleText),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            context.push('/records/${record.id}');
                          },
                        ),
                      );
                    },
                  ),
            ],
          ),
        ),
      );
    },
  );
}

void showManageStorageSheet(
  BuildContext context,
  WidgetRef ref,
  List<MedicalRecord> allRecords,
  RecordStorageSummary storage,
) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
      final barColor = storage.isLimitReached
          ? AppColors.error
          : (storage.isWarning ? AppColors.warning : primaryColor);

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        builder: (ctx, scrollController) => SafeArea(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Manage Document Storage',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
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
                          '${storage.usedLabel} of ${storage.limitLabel} used',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${storage.percent}%',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: barColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: storage.fraction,
                        minHeight: 8,
                        backgroundColor: borderColor,
                        color: barColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Stored Documents (${allRecords.length})',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              if (allRecords.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'No documents stored yet. Your 250 MB health locker is ready.',
                    style: TextStyle(color: subtleText),
                  ),
                )
              else
                for (final record in allRecords)
                  Builder(
                    builder: (_) {
                      final mb = estimateRecordSizeMb(record);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: ListTile(
                          title: Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${recordFileTypeLabel(record)} • ${mb.toStringAsFixed(1)} MB',
                            style: TextStyle(color: subtleText),
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete record',
                            icon: const Icon(
                              LucideIcons.trash2,
                              size: 18,
                              color: AppColors.error,
                            ),
                            onPressed: () async {
                              Navigator.of(ctx).pop();
                              await showDeleteRecordSheet(context, ref, record);
                            },
                          ),
                        ),
                      );
                    },
                  ),
            ],
          ),
        ),
      );
    },
  );
}
