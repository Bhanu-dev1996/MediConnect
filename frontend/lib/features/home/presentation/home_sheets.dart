import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/domain/models/health_reading.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

const List<String> allPhase2Specialties = [
  'General Practice',
  'Cardiology',
  'Dermatology',
  'Neurology',
  'Orthopedics',
  'Dentistry',
  'Ophthalmology',
  'Pediatrics',
  'ENT',
  'Gynecology',
  'Psychiatry',
  'Pulmonology',
  'Gastroenterology',
  'Urology',
  'Physiotherapy',
];

Future<void> showGlobalSearchSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _GlobalSearchSheet(),
  );
}

class _GlobalSearchSheet extends ConsumerStatefulWidget {
  const _GlobalSearchSheet();

  @override
  ConsumerState<_GlobalSearchSheet> createState() => _GlobalSearchSheetState();
}

class _GlobalSearchSheetState extends ConsumerState<_GlobalSearchSheet> {
  final _queryController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doctors = ref.watch(popularDoctorsProvider).value ?? [];
    final facilities = ref.watch(facilitiesProvider).value ?? [];
    final articles = ref.watch(healthArticlesControllerProvider).value ?? [];
    final q = _query.trim().toLowerCase();

    final matchingDoctors = q.length < 2
        ? doctors.take(3).toList()
        : doctors
            .where(
              (d) =>
                  d.fullName.toLowerCase().contains(q) ||
                  d.specialty.toLowerCase().contains(q),
            )
            .toList();
    final matchingSpecialties = q.length < 2
        ? allPhase2Specialties.take(4).toList()
        : allPhase2Specialties
            .where((s) => s.toLowerCase().contains(q))
            .toList();
    final matchingFacilities = q.length < 2
        ? facilities
        : facilities
            .where(
              (f) =>
                  f.name.toLowerCase().contains(q) ||
                  f.category.label.toLowerCase().contains(q),
            )
            .toList();
    final matchingArticles = q.length < 2
        ? articles.take(2).toList()
        : articles
            .where(
              (a) =>
                  a.title.toLowerCase().contains(q) ||
                  a.category.toLowerCase().contains(q),
            )
            .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      maxChildSize: 0.92,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _queryController,
                autofocus: true,
                onChanged: (val) => setState(() => _query = val),
                decoration: InputDecoration(
                  hintText: 'Search doctors, specialties, facilities, articles...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _queryController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    if (matchingDoctors.isEmpty &&
                        matchingSpecialties.isEmpty &&
                        matchingFacilities.isEmpty &&
                        matchingArticles.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          'No matching results found. Try another keyword.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (matchingDoctors.isNotEmpty) ...[
                      Text(
                        'Doctors',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      for (final doc in matchingDoctors)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            child: Text(doc.initials),
                          ),
                          title: Text(doc.fullName),
                          subtitle: Text(
                            '${doc.specialty} • ${DateFormatters.currency(doc.consultationFee)}',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            context.push('/doctors/${doc.id}');
                          },
                        ),
                      const SizedBox(height: 10),
                    ],
                    if (matchingSpecialties.isNotEmpty) ...[
                      Text(
                        'Specialties',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in matchingSpecialties)
                            ActionChip(
                              label: Text(s),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                ref
                                    .read(doctorFilterProvider.notifier)
                                    .setSpecialty(s);
                                context.go('/doctors');
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (matchingFacilities.isNotEmpty) ...[
                      Text(
                        'Facilities',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      for (final facility in matchingFacilities)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(LucideIcons.building2),
                          title: Text(facility.name),
                          subtitle: Text(
                            '${facility.category.label} • ${facility.distanceKm} km',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            showFacilityDetailSheet(context, ref, facility);
                          },
                        ),
                      const SizedBox(height: 10),
                    ],
                    if (matchingArticles.isNotEmpty) ...[
                      Text(
                        'Health Tips',
                        style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      for (final article in matchingArticles)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(LucideIcons.bookOpen),
                          title: Text(
                            article.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${article.category} • ${article.readingTimeMinutes} min read',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            showArticleDetailSheet(context, ref, article);
                          },
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showQuickActionsSheet(BuildContext context, WidgetRef ref) {
  final upcoming = (ref.read(appointmentsControllerProvider).value ?? [])
      .where((a) => a.isUpcoming && a.canJoinConsultation)
      .toList();

  final items = [
    ('Book Visit', LucideIcons.calendarPlus, () => context.go('/doctors')),
    (
      'Consult',
      LucideIcons.video,
      () {
        if (upcoming.isNotEmpty) {
          context.push('/consultation/${upcoming.first.id}');
        } else {
          context.go('/appointments');
        }
      },
    ),
    ('Find Doctors', LucideIcons.stethoscope, () => context.go('/doctors')),
    ('Records', LucideIcons.fileText, () => context.go('/records')),
    ('Medications', LucideIcons.pill, () => context.push('/medications')),
    (
      'Add Reading',
      LucideIcons.activity,
      () => showAddHealthReadingSheet(context, ref),
    ),
    (
      'Facilities',
      LucideIcons.building2,
      () {
        final facilities = ref.read(facilitiesProvider).value ?? [];
        if (facilities.isNotEmpty) {
          showFacilityDetailSheet(context, ref, facilities.first);
        }
      },
    ),
    (
      'Health Tips',
      LucideIcons.bookOpen,
      () {
        final articles =
            ref.read(healthArticlesControllerProvider).value ?? [];
        if (articles.isNotEmpty) {
          showArticleDetailSheet(context, ref, articles.first);
        }
      },
    ),
    ('Support', LucideIcons.lifeBuoy, () => context.push('/support')),
  ];

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Quick Actions',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.15,
                children: [
                  for (final (label, icon, onTap) in items)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        onTap();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : AppColors.primaryContainer,
                              child: Icon(icon, size: 17, color: primaryColor),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(sheetCtx)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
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
}

Future<void> showSpecialtiesSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Healthcare Specialties',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Select a specialty to browse matching doctors.',
                style: Theme.of(sheetCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final specialty in allPhase2Specialties)
                    ActionChip(
                      label: Text(specialty),
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        ref
                            .read(doctorFilterProvider.notifier)
                            .setSpecialty(specialty);
                        context.go('/doctors');
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showAddHealthReadingSheet(
  BuildContext context,
  WidgetRef ref, {
  HealthMetricType initialType = HealthMetricType.heartRate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddHealthReadingSheet(initialType: initialType),
  );
}

class _AddHealthReadingSheet extends ConsumerStatefulWidget {
  const _AddHealthReadingSheet({required this.initialType});

  final HealthMetricType initialType;

  @override
  ConsumerState<_AddHealthReadingSheet> createState() =>
      _AddHealthReadingSheetState();
}

class _AddHealthReadingSheetState
    extends ConsumerState<_AddHealthReadingSheet> {
  final _formKey = GlobalKey<FormState>();
  final _valueController = TextEditingController();
  final _secondaryController = TextEditingController();
  final _notesController = TextEditingController();
  late HealthMetricType _metric = widget.initialType;
  bool _saving = false;

  @override
  void dispose() {
    _valueController.dispose();
    _secondaryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;

    setState(() => _saving = true);
    final reading = HealthReading(
      id: 'hr-${DateTime.now().millisecondsSinceEpoch}',
      patientId: patient.id,
      metricType: _metric,
      value: double.parse(_valueController.text.trim()),
      secondaryValue: _metric == HealthMetricType.bloodPressure
          ? double.parse(_secondaryController.text.trim())
          : null,
      unit: _metric.defaultUnit,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      measuredAt: DateTime.now(),
    );
    await ref
        .read(healthReadingsControllerProvider.notifier)
        .addReading(reading);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Health Reading',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Self-reported demo wellness entry (for tracking only, not diagnosis).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<HealthMetricType>(
                initialValue: _metric,
                decoration: const InputDecoration(labelText: 'Metric'),
                items: [
                  for (final m in HealthMetricType.values)
                    DropdownMenuItem(
                      value: m,
                      child: Text('${m.label} (${m.defaultUnit})'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _metric = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _valueController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _metric == HealthMetricType.bloodPressure
                            ? 'Systolic (mmHg)'
                            : 'Value (${_metric.defaultUnit})',
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Enter a valid number';
                        }
                        return null;
                      },
                    ),
                  ),
                  if (_metric == HealthMetricType.bloodPressure) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _secondaryController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Diastolic (mmHg)',
                        ),
                        validator: (v) {
                          final parsed = double.tryParse((v ?? '').trim());
                          if (parsed == null || parsed <= 0) {
                            return 'Enter a valid number';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Optional notes',
                  hintText: 'e.g., After morning walk',
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving...' : 'Save Reading'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showFacilityDetailSheet(
  BuildContext context,
  WidgetRef ref,
  HealthcareFacility facility,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                facility.category.label.toUpperCase(),
                style: Theme.of(sheetCtx).textTheme.labelSmall?.copyWith(
                      color: Theme.of(sheetCtx).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                facility.name,
                style: Theme.of(sheetCtx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                '${facility.address} • ${facility.distanceKm} km away (Simulated)',
                style: Theme.of(sheetCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Text(facility.description),
              const SizedBox(height: 10),
              Text(
                'Hours: ${facility.operatingHours}',
                style: Theme.of(sheetCtx)
                    .textTheme
                    .labelMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in facility.services) Chip(label: Text(s)),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  if (facility.specialties.isNotEmpty) {
                    ref
                        .read(doctorFilterProvider.notifier)
                        .setSpecialty(facility.specialties.first);
                  }
                  context.go('/doctors');
                },
                child: const Text('View Doctors'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showArticleDetailSheet(
  BuildContext context,
  WidgetRef ref,
  HealthArticle article,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        expand: false,
        builder: (_, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Chip(label: Text(article.category)),
                  Text(
                    '${article.readingTimeMinutes} min read',
                    style: Theme.of(sheetCtx).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                article.title,
                style: Theme.of(sheetCtx).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'By ${article.authorName}',
                style: Theme.of(sheetCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Text(
                article.content,
                style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                      height: 1.55,
                    ),
              ),
            ],
          );
        },
      );
    },
  );
}
