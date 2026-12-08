import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/prescription.dart';
import 'package:mediconnect/features/prescriptions/controllers/prescriptions_controller.dart';

class PrescriptionsScreen extends ConsumerStatefulWidget {
  const PrescriptionsScreen({super.key});

  @override
  ConsumerState<PrescriptionsScreen> createState() =>
      _PrescriptionsScreenState();
}

class _PrescriptionsScreenState extends ConsumerState<PrescriptionsScreen> {
  bool _showActive = true;
  final Set<String> _pendingIds = {};

  Future<void> _handleRefill(Prescription rx) async {
    setState(() => _pendingIds.add(rx.id));
    try {
      await ref
          .read(prescriptionsControllerProvider.notifier)
          .requestRefill(rx.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Refill requested for ${rx.medicationName}. Pharmacy status updated.',
          ),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _pendingIds.remove(rx.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rxAsync = ref.watch(prescriptionsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Prescriptions')),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Active')),
                  ButtonSegment(value: false, label: Text('History')),
                ],
                selected: {_showActive},
                onSelectionChanged: (sel) {
                  setState(() => _showActive = sel.first);
                },
              ),
            ),
          ),
          Expanded(
            child: AsyncValueView<List<Prescription>>(
              value: rxAsync,
              loadingLabel: 'Loading prescriptions...',
              onRetry: () =>
                  ref.read(prescriptionsControllerProvider.notifier).refresh(),
              builder: (prescriptions) {
                final filtered = prescriptions
                    .where((rx) => _showActive ? rx.isCurrent : !rx.isCurrent)
                    .toList();

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.medication_outlined,
                    title: _showActive
                        ? 'No active prescriptions'
                        : 'No past prescriptions',
                    message: _showActive
                        ? 'Prescriptions ordered by your care team will appear here.'
                        : 'Completed or expired prescriptions will appear here.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final rx = filtered[index];
                    return _PrescriptionCard(
                      prescription: rx,
                      isSubmitting: _pendingIds.contains(rx.id),
                      onRequestRefill: () => _handleRefill(rx),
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

class _PrescriptionCard extends StatelessWidget {
  const _PrescriptionCard({
    required this.prescription,
    required this.isSubmitting,
    required this.onRequestRefill,
  });

  final Prescription prescription;
  final bool isSubmitting;
  final VoidCallback onRequestRefill;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tone = switch (prescription.status) {
      PrescriptionStatus.active => BadgeTone.success,
      PrescriptionStatus.refillRequested => BadgeTone.warning,
      PrescriptionStatus.completed => BadgeTone.neutral,
      PrescriptionStatus.expired => BadgeTone.error,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${prescription.medicationName} • ${prescription.dosage}',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        prescription.frequency,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(label: prescription.status.label, tone: tone),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              prescription.instructions,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'Prescribed by ${prescription.doctorName}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  'Expires ${DateFormatters.shortDate(prescription.expiryDate)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            if (prescription.isCurrent) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: StatusBadge(
                      label:
                          '${prescription.refillsRemaining} refill${prescription.refillsRemaining == 1 ? '' : 's'} left',
                      tone: prescription.refillsRemaining > 0
                          ? BadgeTone.info
                          : BadgeTone.neutral,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (prescription.status == PrescriptionStatus.refillRequested)
                    const Text(
                      'Pending pharmacy',
                      style: TextStyle(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    )
                  else
                    FilledButton.tonal(
                      key: Key('refillButton_${prescription.id}'),
                      onPressed: prescription.canRequestRefill && !isSubmitting
                          ? onRequestRefill
                          : null,
                      child: isSubmitting
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              prescription.refillsRemaining > 0
                                  ? 'Request Refill'
                                  : 'Visit Required',
                            ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
