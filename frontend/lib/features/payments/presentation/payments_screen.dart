import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/features/payments/controllers/payments_controller.dart';

class PaymentsScreen extends ConsumerWidget {
  const PaymentsScreen({super.key});

  void _showInvoiceDetail(BuildContext context, PaymentInvoice invoice) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Invoice ${invoice.id}',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                StatusBadge(
                  label: invoice.status.label,
                  tone: BadgeTone.success,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Service: ${invoice.title}'),
            const SizedBox(height: 4),
            Text('Clinician: ${invoice.doctorName}'),
            const SizedBox(height: 4),
            Text('Issued: ${DateFormatters.shortDate(invoice.issuedAt)}'),
            const SizedBox(height: 4),
            Text(
              'Method: ${invoice.method.label}${invoice.methodDetail != null ? ' (${invoice.methodDetail})' : ''}',
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Paid',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                Text(
                  DateFormatters.currency(invoice.amount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Demo invoice: No real payment card or insurance claim was billed.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoicesAsync = ref.watch(paymentsControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Payments & Invoices')),
      body: SafeArea(
        top: false,
        child: AsyncValueView<List<PaymentInvoice>>(
        value: invoicesAsync,
        loadingLabel: 'Loading payment history...',
        onRetry: () => ref.read(paymentsControllerProvider.notifier).refresh(),
        builder: (invoices) {
          if (invoices.isEmpty) {
            return const EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'No payment history yet',
              message:
                  'Invoices generated during appointment booking will appear here.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            itemCount: invoices.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final invoice = invoices[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(
                      Icons.receipt_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    invoice.title,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        '${invoice.doctorName} • ${DateFormatters.shortDate(invoice.issuedAt)}',
                      ),
                      const SizedBox(height: 6),
                      StatusBadge(
                        label: '${invoice.status.label} • ${invoice.method.label}',
                        tone: BadgeTone.success,
                      ),
                    ],
                  ),
                  trailing: Text(
                    DateFormatters.currency(invoice.amount),
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => _showInvoiceDetail(context, invoice),
                ),
              );
            },
          );
        },
      ),
      ),
    );
  }
}
