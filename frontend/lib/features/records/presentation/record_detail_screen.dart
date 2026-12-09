import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';

class RecordDetailScreen extends ConsumerWidget {
  const RecordDetailScreen({
    super.key,
    required this.recordId,
  });

  final String recordId;

  Future<void> _showShareSheet(
    BuildContext context,
    MedicalRecord record,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor =
            isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(sheetCtx).textTheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Share Medical Record',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${record.providerName} • ${DateFormatters.shortDate(record.recordedDate)}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const BookingInfoBanner.amber(
                  icon: Icons.warning_amber_rounded,
                  title: 'Sensitive Health Information',
                  text:
                      'This document contains private medical data. Only share with trusted recipients or verified clinicians.',
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('confirmShareRecordButton'),
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(true),
                        icon: const Icon(LucideIcons.share2, size: 16),
                        label: const Text('Confirm Share'),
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

    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Simulated secure share link generated for ${record.title}.'),
        ),
      );
    }
  }

  Future<void> _showDeleteSheet(
    BuildContext context,
    WidgetRef ref,
    MedicalRecord record,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final surfaceColor =
            isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(sheetCtx).textTheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Delete Record?',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    '${record.title} (${DateFormatters.shortDate(record.recordedDate)})',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const BookingInfoBanner.error(
                  icon: LucideIcons.triangleAlert,
                  title: 'Permanent Deletion',
                  text:
                      'This action cannot be undone and will permanently remove this record from your simulated Healora account.',
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        key: const Key('confirmDeleteRecordButton'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(true),
                        child: const Text('Delete Record'),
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

    if (confirmed == true) {
      await ref.read(recordsControllerProvider.notifier).deleteRecord(record.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Medical record deleted.')),
        );
        context.go('/records');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final recordAsync = ref.watch(recordDetailProvider(recordId));

    return Scaffold(
      body: SafeArea(
        child: AsyncValueView<MedicalRecord?>(
          value: recordAsync,
          onRetry: () => ref.invalidate(recordDetailProvider(recordId)),
          builder: (record) {
            if (record == null) {
              return EmptyStateView(
                icon: Icons.description_outlined,
                title: 'Record not found',
                message: 'This medical record could not be located.',
                actionLabel: 'Back to Records',
                onAction: () => context.go('/records'),
              );
            }

            return Column(
              children: [
                // Header with Edit pencil
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/records');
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
                      Expanded(
                        child: Text(
                          'Record Details',
                          textAlign: TextAlign.center,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('editRecordNavButton'),
                        onTap: () => context.push('/records/${record.id}/edit'),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            LucideIcons.pencil,
                            size: 16,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      // Hero Card + Open Document CTA
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                StatusBadge(
                                  label: record.category.label.toUpperCase(),
                                  tone: BadgeTone.info,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              record.title,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              key: const Key('openDocumentViewerButton'),
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: isDark
                                    ? AppColors.darkBackground
                                    : Colors.white,
                              ),
                              onPressed: () =>
                                  context.push('/records/${record.id}/viewer'),
                              icon: const Icon(LucideIcons.fileText, size: 18),
                              label: const Text('Open Document'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Clinical Context
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Clinical Context',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _ContextLine(
                              icon: LucideIcons.calendar,
                              label: 'Recorded Date',
                              value: DateFormatters.shortDate(
                                record.recordedDate,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _ContextLine(
                              icon: LucideIcons.userCheck,
                              label: "Doctor's Name",
                              value: record.providerName,
                            ),
                            const SizedBox(height: 8),
                            _ContextLine(
                              icon: LucideIcons.building2,
                              label: 'Healthcare Facility',
                              value: record.facilityName,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Notes & Findings
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Notes',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(record.summary, style: textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      if (record.findings.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Measured Findings',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (final finding in record.findings)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              finding.label,
                                              style:
                                                  textTheme.bodyMedium?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            if (finding.referenceRange != null)
                                              Text(
                                                'Ref: ${finding.referenceRange}',
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: subtleText,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      StatusBadge(
                                        label: finding.unit != null
                                            ? '${finding.value} ${finding.unit}'
                                            : finding.value,
                                        tone: finding.isAbnormal
                                            ? BadgeTone.warning
                                            : BadgeTone.success,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (record.attachmentLabel != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'File Information',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _ContextLine(
                                icon: Icons.picture_as_pdf_outlined,
                                label: 'File Name',
                                value: record.attachmentLabel!,
                              ),
                              const SizedBox(height: 6),
                              const _ContextLine(
                                icon: LucideIcons.hardDrive,
                                label: 'Format & Size',
                                value: 'Mock attachment metadata (v1)',
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Download / Share / Delete actions
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Downloaded ${record.attachmentLabel ?? "record.pdf"} (Simulated)',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(LucideIcons.download, size: 16),
                              label: const Text('Download'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('shareRecordButton'),
                              onPressed: () => _showShareSheet(context, record),
                              icon: const Icon(LucideIcons.share2, size: 16),
                              label: const Text('Share'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('deleteRecordButton'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: const BorderSide(color: AppColors.error),
                              ),
                              onPressed: () =>
                                  _showDeleteSheet(context, ref, record),
                              icon: const Icon(LucideIcons.trash2, size: 16),
                              label: const Text('Delete'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ContextLine extends StatelessWidget {
  const _ContextLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: 16, color: subtleText),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: textTheme.bodySmall?.copyWith(color: subtleText),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
