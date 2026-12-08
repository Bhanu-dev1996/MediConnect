import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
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
    final filter = ref.watch(recordsFilterProvider);
    final recordsAsync = ref.watch(recordsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medical Records'),
        actions: [
          IconButton(
            tooltip: 'Medical History',
            onPressed: _showMedicalHistorySheet,
            icon: const Icon(Icons.history_edu_outlined),
          ),
          IconButton(
            tooltip: 'Prescriptions',
            onPressed: () => context.push('/prescriptions'),
            icon: const Icon(Icons.medication_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addRecordFab'),
        onPressed: _openAddRecord,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Record'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              key: const Key('recordsSearchField'),
              controller: _searchController,
              onChanged: (value) {
                ref.read(recordsFilterProvider.notifier).setQuery(value);
              },
              decoration: InputDecoration(
                hintText: 'Search lab results, visit notes...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: filter.query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          ref.read(recordsFilterProvider.notifier).setQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: filter.category == null,
                    onSelected: (_) {
                      ref.read(recordsFilterProvider.notifier).setCategory(null);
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
                    title: 'No medical records found',
                    message:
                        'Add a record manually or clear your active search filters.',
                    actionLabel:
                        filter.query.isNotEmpty || filter.category != null
                            ? 'Clear Filters'
                            : 'Add Record',
                    onAction: () {
                      if (filter.query.isNotEmpty || filter.category != null) {
                        _searchController.clear();
                        ref.read(recordsFilterProvider.notifier).reset();
                      } else {
                        _openAddRecord();
                      }
                    },
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: records.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return const VitalsTrendCard();
                    }
                    final record = records[index - 1];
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
    final textTheme = Theme.of(context).textTheme;
    final (icon, tone) = switch (record.category) {
      RecordCategory.labResult => (Icons.science_outlined, BadgeTone.info),
      RecordCategory.visitSummary => (
          Icons.assignment_outlined,
          BadgeTone.success
        ),
      RecordCategory.imaging => (Icons.image_outlined, BadgeTone.warning),
      RecordCategory.vitals => (Icons.monitor_heart_outlined, BadgeTone.neutral),
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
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
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                record.title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${record.providerName} • ${record.facilityName}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                record.summary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
