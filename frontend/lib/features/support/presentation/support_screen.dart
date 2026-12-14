import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/support_ticket.dart';
import 'package:mediconnect/features/support/controllers/support_controller.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();

  String _faqQuery = '';
  String _category = 'Appointments';
  bool _isSubmitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitTicket() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);
    try {
      final ticket = await ref.read(supportRepositoryProvider).submitTicket(
            subject: _subjectController.text,
            category: _category,
            message: _messageController.text,
          );
      await recordSupportTicketLocally(
        RecentSupportRequest(
          id: ticket.id,
          subject: ticket.subject,
          status: 'Open',
          updatedAt: DateFormat('d MMMM yyyy').format(ticket.createdAt),
          category: ticket.category,
          message: ticket.message,
        ),
      );
      if (!mounted) return;
      _subjectController.clear();
      _messageController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Support request ${ticket.id} submitted.'),
        ),
      );
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final faqsAsync = ref.watch(faqsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
          TextField(
            key: const Key('faqSearchField'),
            onChanged: (v) => setState(() => _faqQuery = v.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Search FAQs...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Frequently Asked Questions',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          AsyncValueView<List<FaqItem>>(
            value: faqsAsync,
            onRetry: () => ref.invalidate(faqsProvider),
            builder: (faqs) {
              final filtered = faqs.where((f) {
                if (_faqQuery.isEmpty) return true;
                return f.question.toLowerCase().contains(_faqQuery) ||
                    f.answer.toLowerCase().contains(_faqQuery) ||
                    f.category.toLowerCase().contains(_faqQuery);
              }).toList();

              if (filtered.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No FAQs match your search.'),
                );
              }

              return Card(
                child: Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      ExpansionTile(
                        title: Text(
                          filtered[i].question,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          filtered[i].category,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(filtered[i].answer),
                          ),
                        ],
                      ),
                      if (i < filtered.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Contact Support',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Topic'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Appointments',
                          child: Text('Appointments'),
                        ),
                        DropdownMenuItem(
                          value: 'Billing',
                          child: Text('Billing & Invoices'),
                        ),
                        DropdownMenuItem(
                          value: 'Technical',
                          child: Text('Technical / Video Call'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('supportSubjectField'),
                      controller: _subjectController,
                      decoration: const InputDecoration(labelText: 'Subject'),
                      validator: (v) => (v?.trim().length ?? 0) < 4
                          ? 'Enter at least 4 characters'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('supportMessageField'),
                      controller: _messageController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'How can we help?',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) => (v?.trim().length ?? 0) < 10
                          ? 'Enter at least 10 characters'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const Key('submitSupportButton'),
                      onPressed: _isSubmitting ? null : _submitTicket,
                      child: const Text('Submit Request'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
