import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/healora_date_picker.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';

class UploadRecordScreen extends ConsumerStatefulWidget {
  const UploadRecordScreen({super.key});

  @override
  ConsumerState<UploadRecordScreen> createState() => _UploadRecordScreenState();
}

class _UploadRecordScreenState extends ConsumerState<UploadRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController(
    text: 'Lipid & HbA1c Blood Panel',
  );
  final _providerController = TextEditingController(text: 'Dr. Priya Sharma');
  final _facilityController = TextEditingController(text: 'Healora Care Centre');
  final _notesController = TextEditingController(
    text:
        'Fasting morning blood draw for routine preventive screening checkup.',
  );

  int _step = 1; // 1: Select File, 2: Record Information, 3: Upload Progress
  String _selectedSource = 'device';
  String _selectedFileName = 'blood_panel_dec2026_demo.pdf';
  String _selectedFileMeta = 'PDF Document • 1.2 MB';
  RecordCategory _category = RecordCategory.labResult;
  DateTime _recordedDate = DateTime.now();

  double _uploadProgress = 1.0;
  bool _uploadFailed = false;
  bool _isUploading = false;
  MedicalRecord? _uploadedRecord;

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    _facilityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _pickSource(String source) {
    setState(() {
      _selectedSource = source;
      switch (source) {
        case 'device':
          _selectedFileName = 'blood_panel_dec2026_demo.pdf';
          _selectedFileMeta = 'PDF Document • 1.2 MB';
        case 'gallery':
          _selectedFileName = 'prescription_scan_demo.jpg';
          _selectedFileMeta = 'JPG Image • 840 KB';
        case 'camera':
          _selectedFileName = 'camera_scan_demo.png';
          _selectedFileMeta = 'PNG Scan • 1.5 MB';
      }
    });
  }

  Future<void> _startUpload({bool simulateError = false}) async {
    setState(() {
      _step = 3;
      _isUploading = true;
      _uploadFailed = false;
      _uploadProgress = 0.45;
    });

    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    if (simulateError) {
      setState(() {
        _isUploading = false;
        _uploadFailed = true;
        _uploadProgress = 0.65;
      });
      return;
    }

    try {
      final created = await ref.read(recordsControllerProvider.notifier).addRecord(
            title: _titleController.text,
            category: _category,
            providerName: _providerController.text,
            facilityName: _facilityController.text,
            recordedDate: _recordedDate,
            summary: _notesController.text,
            attachmentLabel: _selectedFileName,
          );
      if (!mounted) return;
      setState(() {
        _uploadedRecord = created;
        _uploadProgress = 1.0;
        _isUploading = false;
        _uploadFailed = false;
      });
    } on AppException {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _uploadFailed = true;
      });
    }
  }

  void _goBack() {
    if (_step > 1) {
      setState(() => _step -= 1);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/records');
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      1 => 'Upload Record',
      2 => 'Record Information',
      3 => 'Uploading Record',
      _ => 'Upload Record',
    };

    return PopScope(
      canPop: _step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              BookingStepHeader(title: title, onBack: _goBack),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: switch (_step) {
                      1 => _buildSelectFileStep(context),
                      2 => _buildRecordInfoStep(context),
                      3 => _buildUploadProgressStep(context),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                ),
              ),
              _buildBottomBar(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectFileStep(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final sources = [
      (
        'device',
        'Upload from Device',
        'Select a PDF or scanned medical file',
        LucideIcons.upload,
      ),
      (
        'gallery',
        'Select from Gallery',
        'Choose existing report photos (JPG, PNG)',
        LucideIcons.image,
      ),
      (
        'camera',
        'Capture Document using Camera',
        'Simulated document scanner capture',
        LucideIcons.camera,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        const BookingInfoBanner.mint(
          icon: LucideIcons.lock,
          text:
              'Files are stored for your portfolio demo with simulated local-only encryption.',
        ),
        const SizedBox(height: 18),
        Text(
          'Choose Source',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (final src in sources)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _pickSource(src.$1),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _selectedSource == src.$1
                      ? (isDark
                          ? const Color(0xFF0E3E3A)
                          : AppColors.primaryContainer)
                      : surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _selectedSource == src.$1 ? primaryColor : borderColor,
                    width: _selectedSource == src.$1 ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(src.$4, size: 19, color: primaryColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            src.$2,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            src.$3,
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: subtleText),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Accepted: PDF, JPG, PNG',
              style: textTheme.labelSmall?.copyWith(color: subtleText),
            ),
            Text(
              'Max 10 MB',
              style: textTheme.labelSmall?.copyWith(color: subtleText),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Selected File Preview',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 20,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedFileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _selectedFileMeta,
                      style: textTheme.labelSmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Reset sample file',
                onPressed: () => _pickSource('device'),
                icon: const Icon(LucideIcons.refreshCw, size: 17),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRecordInfoStep(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 18,
                  color: primaryColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedFileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _selectedFileMeta,
                        style: textTheme.labelSmall?.copyWith(color: subtleText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('uploadRecordTitleField'),
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Document Title'),
            validator: (v) => (v?.trim().length ?? 0) < 3
                ? 'Enter at least 3 characters'
                : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<RecordCategory>(
            initialValue: _category,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Record Category'),
            items: [
              for (final cat in RecordCategory.values)
                DropdownMenuItem(value: cat, child: Text(cat.label)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final picked = await showHealoraDatePicker(
                context: context,
                title: 'Select Record Date',
                initialDate: _recordedDate,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null && mounted) {
                setState(() => _recordedDate = picked);
              }
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Record Date',
                suffixIcon: Icon(LucideIcons.calendar, size: 18),
              ),
              child: Text(DateFormatters.shortDate(_recordedDate)),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('uploadRecordProviderField'),
            controller: _providerController,
            decoration: const InputDecoration(labelText: "Doctor's Name"),
            validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'Provider name is required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _facilityController,
            decoration: const InputDecoration(labelText: 'Healthcare Facility'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('uploadRecordNotesField'),
            controller: _notesController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notes',
              alignLabelWithHint: true,
            ),
            validator: (v) => (v?.trim().length ?? 0) < 5
                ? 'Enter at least 5 characters'
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildUploadProgressStep(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const BookingInfoBanner.mint(
          icon: LucideIcons.shieldCheck,
          text:
              'Simulated portfolio transfer — verifying metadata and indexing into your records.',
        ),
        const SizedBox(height: 16),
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
                  Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 20,
                    color: primaryColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedFileName,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _selectedFileMeta,
                          style: textTheme.labelSmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _uploadProgress,
                minHeight: 7,
                borderRadius: BorderRadius.circular(999),
                valueColor: AlwaysStoppedAnimation<Color>(
                  _uploadFailed ? AppColors.error : primaryColor,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _uploadFailed
                        ? 'Upload interrupted'
                        : (_isUploading
                            ? 'Uploading...'
                            : '${(_uploadProgress * 100).round()}% complete'),
                    style: textTheme.labelSmall?.copyWith(
                      color: _uploadFailed ? AppColors.error : primaryColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _uploadFailed ? 'Paused' : 'Done',
                    style: textTheme.labelSmall?.copyWith(color: subtleText),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Upload Status Notes',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (!_uploadFailed && !_isUploading && _uploadedRecord != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF143524) : AppColors.successBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF1D4D34)
                    : const Color(0xFFBBF7D0),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: isDark ? AppColors.success : AppColors.successText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Upload Complete',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.success : AppColors.successText,
                    ),
                  ),
                ),
                FilledButton(
                  key: const Key('viewUploadedRecordButton'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(74, 34),
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () =>
                      context.go('/records/${_uploadedRecord!.id}'),
                  child: const Text('View'),
                ),
              ],
            ),
          ),
        if (_uploadFailed)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF3E181B) : AppColors.errorBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF7F1D1D)
                    : const Color(0xFFFECACA),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Upload Failed',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.error,
                    ),
                  ),
                ),
                FilledButton(
                  key: const Key('retryUploadButton'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(74, 34),
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _startUpload(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final fg = isDark ? AppColors.darkBackground : Colors.white;

    switch (_step) {
      case 1:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('uploadStep1ContinueButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () => setState(() => _step = 2),
            child: const Text('Continue'),
          ),
        );
      case 2:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('uploadStep2SaveButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () {
              if (_formKey.currentState?.validate() ?? false) {
                _startUpload();
              }
            },
            child: const Text('Save Record'),
          ),
        );
      case 3:
        return BookingPinnedBottomBar(
          child: OutlinedButton(
            onPressed: () => context.go('/records'),
            child: const Text('Back to Medical Records'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class RecordDocumentViewerScreen extends ConsumerStatefulWidget {
  const RecordDocumentViewerScreen({
    super.key,
    required this.recordId,
  });

  final String recordId;

  @override
  ConsumerState<RecordDocumentViewerScreen> createState() =>
      _RecordDocumentViewerScreenState();
}

class _RecordDocumentViewerScreenState
    extends ConsumerState<RecordDocumentViewerScreen> {
  double _zoom = 1.0;

  @override
  Widget build(BuildContext context) {
    final recordAsync = ref.watch(recordDetailProvider(widget.recordId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: AsyncValueView<MedicalRecord?>(
          value: recordAsync,
          onRetry: () => ref.invalidate(recordDetailProvider(widget.recordId)),
          builder: (record) {
            if (record == null) {
              return EmptyStateView(
                icon: Icons.broken_image_outlined,
                title: 'Document unavailable',
                message: 'This document preview could not be loaded.',
                actionLabel: 'Back to Record Details',
                onAction: () => context.go('/records'),
              );
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/records/${record.id}');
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
                      const SizedBox(width: 10),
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
                            Text(
                              'Verified Demo File',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.success
                                    : AppColors.successText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Download',
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Downloaded ${record.attachmentLabel ?? "medical_report.pdf"} (Simulated)',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(LucideIcons.download, size: 18),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Transform.scale(
                      scale: _zoom,
                      alignment: Alignment.topCenter,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HEALORA DIAGNOSTIC LABORATORY',
                              style: textTheme.labelSmall?.copyWith(
                                color: primaryColor,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              record.title,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${record.providerName} • ${record.facilityName}',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                            const Divider(height: 24),
                            if (record.findings.isEmpty)
                              Text(record.summary, style: textTheme.bodyMedium)
                            else
                              for (final f in record.findings)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          f.label,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        f.unit != null
                                            ? '${f.value} ${f.unit}'
                                            : f.value,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: f.isAbnormal
                                              ? AppColors.warningText
                                              : primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    border: Border(top: BorderSide(color: borderColor)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => setState(
                              () => _zoom = (_zoom - 0.1).clamp(0.8, 1.4),
                            ),
                            icon: const Icon(LucideIcons.zoomOut, size: 18),
                          ),
                          Text(
                            '${(_zoom * 100).round()}%',
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(
                              () => _zoom = (_zoom + 0.1).clamp(0.8, 1.4),
                            ),
                            icon: const Icon(LucideIcons.zoomIn, size: 18),
                          ),
                        ],
                      ),
                      Text(
                        'Page 1 / 1',
                        style: textTheme.labelSmall?.copyWith(color: subtleText),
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

class EditRecordScreen extends ConsumerStatefulWidget {
  const EditRecordScreen({
    super.key,
    required this.recordId,
  });

  final String recordId;

  @override
  ConsumerState<EditRecordScreen> createState() => _EditRecordScreenState();
}

class _EditRecordScreenState extends ConsumerState<EditRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  final _facilityController = TextEditingController();
  final _notesController = TextEditingController();

  bool _initialized = false;
  bool _isSaving = false;
  late RecordCategory _category;
  late DateTime _recordedDate;

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    _facilityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _initFromRecord(MedicalRecord record) {
    if (_initialized) return;
    _initialized = true;
    _titleController.text = record.title;
    _providerController.text = record.providerName;
    _facilityController.text = record.facilityName;
    _notesController.text = record.summary;
    _category = record.category;
    _recordedDate = record.recordedDate;
  }

  Future<void> _saveChanges(MedicalRecord record) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(recordsControllerProvider.notifier).updateRecord(
            record.copyWith(
              title: _titleController.text.trim(),
              category: _category,
              providerName: _providerController.text.trim(),
              facilityName: _facilityController.text.trim(),
              recordedDate: _recordedDate,
              summary: _notesController.text.trim(),
            ),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record updated.')),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        context.go('/records/${record.id}');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recordAsync = ref.watch(recordDetailProvider(widget.recordId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

    return Scaffold(
      body: SafeArea(
        child: AsyncValueView<MedicalRecord?>(
          value: recordAsync,
          onRetry: () => ref.invalidate(recordDetailProvider(widget.recordId)),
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
            _initFromRecord(record);

            return Column(
              children: [
                BookingStepHeader(
                  title: 'Edit Record',
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                      children: [
                        TextFormField(
                          controller: _titleController,
                          decoration: const InputDecoration(
                            labelText: 'Document Title',
                          ),
                          validator: (v) => (v?.trim().length ?? 0) < 3
                              ? 'Enter at least 3 characters'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<RecordCategory>(
                          initialValue: _category,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Record Category',
                          ),
                          items: [
                            for (final cat in RecordCategory.values)
                              DropdownMenuItem(
                                value: cat,
                                child: Text(cat.label),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _category = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            final picked = await showHealoraDatePicker(
                              context: context,
                              title: 'Select Record Date',
                              initialDate: _recordedDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null && mounted) {
                              setState(() => _recordedDate = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Record Date',
                              suffixIcon: Icon(LucideIcons.calendar, size: 18),
                            ),
                            child: Text(DateFormatters.shortDate(_recordedDate)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _providerController,
                          decoration: const InputDecoration(
                            labelText: "Doctor's Name",
                          ),
                          validator: (v) => (v?.trim().isEmpty ?? true)
                              ? 'Provider name is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _facilityController,
                          decoration: const InputDecoration(
                            labelText: 'Healthcare Facility',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _notesController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Notes',
                            alignLabelWithHint: true,
                          ),
                          validator: (v) => (v?.trim().length ?? 0) < 5
                              ? 'Enter at least 5 characters'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                BookingPinnedBottomBar(
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('editRecordSaveChangesButton'),
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: isDark
                                ? AppColors.darkBackground
                                : Colors.white,
                          ),
                          onPressed:
                              _isSaving ? null : () => _saveChanges(record),
                          child: const Text('Save Changes'),
                        ),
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
