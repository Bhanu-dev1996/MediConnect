import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';
import 'package:mediconnect/features/medications/controllers/medications_controller.dart';

class MedicationsScreen extends ConsumerWidget {
  const MedicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medsAsync = ref.watch(medicationsControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medications & Reminders'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/prescriptions'),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: const Text('Prescriptions'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AsyncValueView<List<MedicationSchedule>>(
        value: medsAsync,
        loadingLabel: 'Loading medication schedule...',
        onRetry: () =>
            ref.read(medicationsControllerProvider.notifier).refresh(),
        builder: (schedules) {
          if (schedules.isEmpty) {
            return EmptyStateView(
              icon: Icons.alarm_off_rounded,
              title: 'No medication schedules',
              message:
                  'Active prescription schedules and reminders will appear here.',
              actionLabel: 'View Prescriptions',
              onAction: () => context.push('/prescriptions'),
            );
          }

          final takenCount = schedules.where((s) => s.takenToday).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Card(
                color: AppColors.primaryContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.medication_liquid_rounded,
                        color: AppColors.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Today\'s Adherence',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '$takenCount of ${schedules.length} scheduled doses marked taken',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              for (final item in schedules) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: StatusBadge(
                                  label:
                                      '${item.timeSlot.label} • ${item.scheduledTimeLabel}',
                                  tone: item.takenToday
                                      ? BadgeTone.success
                                      : BadgeTone.info,
                                  icon: Icons.schedule_rounded,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Reminder',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                AppSwitch(
                                  switchKey: Key('medReminderSwitch_${item.id}'),
                                  value: item.reminderEnabled,
                                  onChanged: (_) => ref
                                      .read(medicationsControllerProvider
                                          .notifier)
                                      .toggleReminder(item.id),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.medicationName,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          item.dosage,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: item.takenToday
                              ? OutlinedButton.icon(
                                  key: Key('medTakenButton_${item.id}'),
                                  onPressed: () => ref
                                      .read(medicationsControllerProvider
                                          .notifier)
                                      .toggleTakenToday(item.id),
                                  icon: const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.success,
                                    size: 18,
                                  ),
                                  label: const Text('Taken Today'),
                                )
                              : FilledButton.tonalIcon(
                                  key: Key('medTakenButton_${item.id}'),
                                  onPressed: () => ref
                                      .read(medicationsControllerProvider
                                          .notifier)
                                      .toggleTakenToday(item.id),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Mark Taken'),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
      ),
    );
  }
}
