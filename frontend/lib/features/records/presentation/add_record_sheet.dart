import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';

class AddRecordSheet extends ConsumerStatefulWidget {
  const AddRecordSheet({super.key});

  @override
  ConsumerState<AddRecordSheet> createState() => _AddRecordSheetState();
}

class _AddRecordSheetState extends ConsumerState<AddRecordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  final _facilityController = TextEditingController();
  final _summaryController = TextEditingController();
  final _attachmentController = TextEditingController();

  RecordCategory _category = RecordCategory.labResult;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    _facilityController.dispose();
    _summaryController.dispose();
    _attachmentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);
    try {
      await ref.read(recordsControllerProvider.notifier).addRecord(
            title: _titleController.text,
            category: _category,
            providerName: _providerController.text,
            facilityName: _facilityController.text,
            recordedDate: DateTime.now(),
            summary: _summaryController.text,
            attachmentLabel: _attachmentController.text,
          );
      if (mounted) Navigator.of(context).pop(true);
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
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Medical Record',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('addRecordTitleField'),
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Record title',
                  hintText: 'e.g., Vitamin D Blood Test',
                ),
                validator: (v) => (v?.trim().length ?? 0) < 3
                    ? 'Enter at least 3 characters'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<RecordCategory>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final cat in RecordCategory.values)
                    DropdownMenuItem(value: cat, child: Text(cat.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('addRecordProviderField'),
                controller: _providerController,
                decoration: const InputDecoration(
                  labelText: 'Doctor or source',
                  hintText: 'e.g., Dr. Marcus Chen',
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Provider name is required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _facilityController,
                decoration: const InputDecoration(
                  labelText: 'Facility (optional)',
                  hintText: 'e.g., Quest Diagnostics',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('addRecordSummaryField'),
                controller: _summaryController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes / Summary',
                  alignLabelWithHint: true,
                ),
                validator: (v) => (v?.trim().length ?? 0) < 5
                    ? 'Enter at least 5 characters'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _attachmentController,
                decoration: const InputDecoration(
                  labelText: 'Attachment label (optional)',
                  hintText: 'e.g., vitamin_d_report.pdf',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('saveRecordButton'),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Record'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
