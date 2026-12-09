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
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/add_record_sheet.dart';
import 'package:mediconnect/features/records/presentation/vitals_trend_card.dart';

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(recordsFilterProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openAddRecord() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const AddRecordSheet(),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Medical record added.')),
      );
    }
  }

  void _showMedicalHistorySheet() {
    final patient = ref.read(authControllerProvider).value;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final filter = ref.watch(recordsFilterProvider);
    final recordsAsync = ref.watch(recordsControllerProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addRecordFab'),
        onPressed: _openAddRecord,
        backgroundColor: primaryColor,
        foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Record'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Medical Records',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Secure access to reports & history',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Medical History',
                    visualDensity: VisualDensity.compact,
                    onPressed: _showMedicalHistorySheet,
                    icon: const Icon(Icons.history_edu_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Prescriptions',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => context.push('/prescriptions'),
                    icon: const Icon(Icons.medication_outlined, size: 20),
                  ),
                  FilledButton.icon(
                    key: const Key('uploadRecordTopButton'),
                    onPressed: () => context.push('/records/upload'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: primaryColor,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                    ),
                    icon: const Icon(LucideIcons.upload, size: 15),
                    label: const Text('Upload'),
                  ),
                ],
              ),
            ),

            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: TextField(
                key: const Key('recordsSearchField'),
                controller: _searchController,
                onChanged: (value) {
                  ref.read(recordsFilterProvider.notifier).setQuery(value);
                },
                decoration: InputDecoration(
                  hintText: 'Search medical records, labs, notes...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: filter.query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(recordsFilterProvider.notifier)
                                .setQuery('');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            ),

            // Categories
            SizedBox(
              height: 44,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: filter.category == null,
                      onSelected: (_) {
                        ref
                            .read(recordsFilterProvider.notifier)
                            .setCategory(null);
                      },
                    ),
                  ),
                  for (final category in RecordCategory.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category.label),
                        selected: filter.category == category,
                        onSelected: (_) {
                          ref
                              .read(recordsFilterProvider.notifier)
                              .setCategory(category);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: AsyncValueView<List<MedicalRecord>>(
                value: recordsAsync,
                loadingLabel: 'Loading records...',
                onRetry: () =>
                    ref.read(recordsControllerProvider.notifier).refresh(),
                builder: (records) {
                  if (records.isEmpty) {
                    return EmptyStateView(
                      icon: Icons.folder_open_rounded,
                      title: filter.category != null
                          ? 'No ${filter.category!.label.toLowerCase()} records'
                          : 'No medical records yet',
                      message:
                          'Upload a lab report or add a record manually to track it here.',
                      actionLabel:
                          filter.query.isNotEmpty || filter.category != null
                              ? 'Clear Filters'
                              : 'Upload First Record',
                      onAction: () {
                        if (filter.query.isNotEmpty || filter.category != null) {
                          _searchController.clear();
                          ref.read(recordsFilterProvider.notifier).reset();
                        } else {
                          context.push('/records/upload');
                        }
                      },
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                    itemCount: records.length + (isOffline ? 2 : 1),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (isOffline && index == 0) {
                        return const BookingInfoBanner.amber(
                          icon: Icons.wifi_off_rounded,
                          text:
                              'Offline Cached Access — Viewing previously synced reports.',
                        );
                      }
                      final cardIdx = isOffline ? index - 1 : index;
                      if (cardIdx == 0) {
                        return const VitalsTrendCard();
                      }
                      final record = records[cardIdx - 1];
                      return _RecordCard(
                        record: record,
                        onTap: () => context.push('/records/${record.id}'),
                      );
                    },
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

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.record,
    required this.onTap,
  });

  final MedicalRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final (icon, tone) = switch (record.category) {
      RecordCategory.labResult => (Icons.science_outlined, BadgeTone.info),
      RecordCategory.visitSummary => (
          Icons.assignment_outlined,
          BadgeTone.success,
        ),
      RecordCategory.imaging => (Icons.image_outlined, BadgeTone.warning),
      RecordCategory.vitals => (
          Icons.monitor_heart_outlined,
          BadgeTone.neutral,
        ),
    };

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: StatusBadge(
                      label: record.category.label,
                      tone: tone,
                      icon: icon,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    DateFormatters.shortDate(record.recordedDate),
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                record.title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${record.providerName} • ${record.facilityName}',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 6),
              Text(
                record.summary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
              if (record.attachmentLabel != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      size: 15,
                      color: primaryColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        record.attachmentLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
