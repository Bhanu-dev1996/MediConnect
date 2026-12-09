import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class DoctorDiscoveryScreen extends ConsumerStatefulWidget {
  const DoctorDiscoveryScreen({super.key});

  @override
  ConsumerState<DoctorDiscoveryScreen> createState() =>
      _DoctorDiscoveryScreenState();
}

class _DoctorDiscoveryScreenState extends ConsumerState<DoctorDiscoveryScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(doctorFilterProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFilterSheet(List<String> specialties) async {
    final current = ref.read(doctorFilterProvider);
    final facilities = ref.read(facilitiesProvider).value ?? [];

    String specialty = current.specialty;
    int consultMode = current.telehealthOnly
        ? 2
        : (current.inPersonOnly ? 1 : 0); // 0=Any, 1=In-Person, 2=Video
    double maxFee = current.maxFee;
    int minExp = current.minExperience;
    String facilityName = current.facilityName;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final textTheme = Theme.of(sheetCtx).textTheme;
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            var count = 0;
            if (specialty != 'All') count++;
            if (consultMode != 0) count++;
            if (maxFee < 200) count++;
            if (minExp > 0) count++;
            if (facilityName != 'All') count++;

            final specialtyOptions = [
              'All',
              for (final s in specialties)
                if (s.toLowerCase() != 'all') s,
            ];

            final facilityOptions = <String>[
              'All',
              for (final f in facilities) f.name,
            ];
            if (!facilityOptions.contains(facilityName)) {
              facilityName = 'All';
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Filter Doctors',
                                style: textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Refine results by specialty, fee, and availability.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Specialties',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final spec in specialtyOptions)
                          ChoiceChip(
                            label: Text(
                              spec == 'All' ? 'All Specialties' : spec,
                            ),
                            selected: specialty == spec,
                            onSelected: (_) =>
                                setSheetState(() => specialty = spec),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Consultation Type',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final opt in const [
                          (0, 'Any'),
                          (1, 'In-Person'),
                          (2, 'Video'),
                        ])
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: opt.$1 == 2 ? 0 : 8,
                              ),
                              child: ChoiceChip(
                                label: Center(child: Text(opt.$2)),
                                selected: consultMode == opt.$1,
                                onSelected: (_) =>
                                    setSheetState(() => consultMode = opt.$1),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Consultation Fee',
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          maxFee >= 200
                              ? '₹0 - ₹200+'
                              : 'Up to ₹${maxFee.round()}',
                          style: textTheme.labelLarge?.copyWith(
                            color: primaryColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: maxFee.clamp(40, 200),
                      min: 40,
                      max: 200,
                      divisions: 16,
                      activeColor: primaryColor,
                      onChanged: (v) => setSheetState(() => maxFee = v),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Experience',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final exp in const [
                          (0, 'Any'),
                          (5, '5+ yrs'),
                          (10, '10+ yrs'),
                          (15, '15+ yrs'),
                        ])
                          ChoiceChip(
                            label: Text(exp.$2),
                            selected: minExp == exp.$1,
                            onSelected: (_) =>
                                setSheetState(() => minExp = exp.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: facilityName,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Facility',
                        prefixIcon: Icon(LucideIcons.building2, size: 18),
                      ),
                      items: facilityOptions
                          .map(
                            (name) => DropdownMenuItem<String>(
                              value: name,
                              child: Text(
                                name == 'All' ? 'All Healora Facilities' : name,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setSheetState(() => facilityName = v);
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setSheetState(() {
                                specialty = 'All';
                                consultMode = 0;
                                maxFee = 200;
                                minExp = 0;
                                facilityName = 'All';
                              });
                            },
                            child: const Text('Reset Filters'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: isDark
                                  ? AppColors.darkBackground
                                  : Colors.white,
                            ),
                            onPressed: () {
                              ref
                                  .read(doctorFilterProvider.notifier)
                                  .applySheetFilters(
                                    specialty: specialty,
                                    inPersonOnly: consultMode == 1,
                                    telehealthOnly: consultMode == 2,
                                    maxFee: maxFee,
                                    minExperience: minExp,
                                    facilityName: facilityName,
                                  );
                              Navigator.of(sheetCtx).pop();
                            },
                            child: Text(
                              count > 0
                                  ? 'Apply Filters ($count)'
                                  : 'Apply Filters',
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
      },
    );
  }

  Future<void> _openSortSheet() async {
    var chosen = ref.read(doctorFilterProvider).sortBy;
    await showModalBottomSheet<void>(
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
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Sort Doctors',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final opt in DoctorSortOption.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setSheetState(() => chosen = opt),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: chosen == opt
                                  ? (isDark
                                      ? const Color(0xFF0E3E3A)
                                      : AppColors.primaryContainer)
                                  : surfaceColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: chosen == opt
                                    ? primaryColor
                                    : borderColor,
                                width: chosen == opt ? 1.6 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        opt.label,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        opt.description,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  chosen == opt
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  color:
                                      chosen == opt ? primaryColor : subtleText,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor:
                            isDark ? AppColors.darkBackground : Colors.white,
                      ),
                      onPressed: () {
                        ref
                            .read(doctorFilterProvider.notifier)
                            .setSortOption(chosen);
                        Navigator.of(sheetCtx).pop();
                      },
                      child: const Text('Apply Sorting'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final filter = ref.watch(doctorFilterProvider);
    final doctorsAsync = ref.watch(doctorsProvider);
    final popularAsync = ref.watch(popularDoctorsProvider);
    final specialtiesAsync = ref.watch(specialtiesProvider);
    final savedIds = ref.watch(savedDoctorIdsProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final specialties = specialtiesAsync.value ?? const <String>[];

    return Scaffold(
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
                          'Find Doctors',
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Browse clinicians and simulated availability',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    key: const Key('savedDoctorsNavButton'),
                    onTap: () => context.push('/doctors/saved'),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            LucideIcons.bookmark,
                            size: 19,
                            color: primaryColor,
                          ),
                          if (savedIds.isNotEmpty)
                            Positioned(
                              top: 7,
                              right: 7,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: primaryColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Search & Filters row
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('doctorSearchField'),
                      controller: _searchController,
                      onChanged: (value) {
                        ref.read(doctorFilterProvider.notifier).setQuery(value);
                      },
                      decoration: InputDecoration(
                        hintText: 'Search doctor, specialty, or clinic...',
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        suffixIcon: filter.query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchController.clear();
                                  ref
                                      .read(doctorFilterProvider.notifier)
                                      .setQuery('');
                                },
                                icon: const Icon(Icons.close_rounded, size: 18),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    key: const Key('doctorFiltersSheetButton'),
                    onTap: () => _openFilterSheet(specialties),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: filter.activeFilterCount > 0
                            ? primaryColor
                            : surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: filter.activeFilterCount > 0
                              ? primaryColor
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.slidersHorizontal,
                            size: 16,
                            color: filter.activeFilterCount > 0
                                ? (isDark
                                    ? AppColors.darkBackground
                                    : Colors.white)
                                : primaryColor,
                          ),
                          if (filter.activeFilterCount > 0) ...[
                            const SizedBox(width: 5),
                            Text(
                              '${filter.activeFilterCount}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppColors.darkBackground
                                    : Colors.white,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Specialty quick strip
            SizedBox(
              height: 40,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All Specialties'),
                      selected: filter.specialty == 'All',
                      onSelected: (_) => ref
                          .read(doctorFilterProvider.notifier)
                          .setSpecialty('All'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Video'),
                      selected: filter.telehealthOnly,
                      onSelected: (_) => ref
                          .read(doctorFilterProvider.notifier)
                          .toggleTelehealthOnly(),
                    ),
                  ),
                  for (final spec in specialties)
                    if (spec.toLowerCase() != 'all')
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(spec),
                          selected: filter.specialty == spec,
                          onSelected: (_) => ref
                              .read(doctorFilterProvider.notifier)
                              .setSpecialty(spec),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: doctorsAsync.when(
                loading: () => ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: const [BookingDoctorsLoadingSkeleton()],
                ),
                error: (_, _) => EmptyStateView(
                  icon: Icons.cloud_off_rounded,
                  title: 'Something went wrong',
                  message:
                      'Unable to load doctors right now. Check your connection and try again.',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(doctorsProvider),
                ),
                data: (doctors) {
                  if (doctors.isEmpty) {
                    return EmptyStateView(
                      icon: Icons.person_search_rounded,
                      title: 'No doctors match your filters',
                      message:
                          'Try adjusting your search keywords, specialty, or consultation filters.',
                      actionLabel: 'Reset Filters',
                      onAction: () {
                        _searchController.clear();
                        ref.read(doctorFilterProvider.notifier).reset();
                      },
                    );
                  }

                  final featured = (popularAsync.value ?? doctors).take(3).toList();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
                    children: [
                      if (isOffline) ...[
                        const BookingInfoBanner.amber(
                          icon: Icons.wifi_off_rounded,
                          text:
                              'Offline Cached View — Showing previously fetched clinician directory.',
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (!filter.hasActiveFilters && featured.isNotEmpty) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Featured Doctors',
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              'Demo Profiles',
                              style: textTheme.labelSmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 178,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: featured.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, idx) {
                              final doc = featured[idx];
                              final isSaved = savedIds.contains(doc.id);
                              return _FeaturedDoctorCard(
                                doctor: doc,
                                isSaved: isSaved,
                                onToggleSave: () => ref
                                    .read(savedDoctorIdsProvider.notifier)
                                    .toggleSaved(doc.id),
                                onBookTap: () =>
                                    context.push('/doctors/${doc.id}/book'),
                                onTap: () => context.push('/doctors/${doc.id}'),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${doctors.length} doctor${doctors.length == 1 ? '' : 's'} available',
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const Key('doctorSortSheetButton'),
                            onPressed: _openSortSheet,
                            icon: Icon(
                              LucideIcons.arrowUpDown,
                              size: 14,
                              color: primaryColor,
                            ),
                            label: Text(
                              'Sort: ${filter.sortBy.label.split(':').first}',
                              style: TextStyle(color: primaryColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final doctor in doctors)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _DoctorCard(
                            doctor: doctor,
                            isSaved: savedIds.contains(doctor.id),
                            onToggleSave: () => ref
                                .read(savedDoctorIdsProvider.notifier)
                                .toggleSaved(doctor.id),
                            onViewProfile: () =>
                                context.push('/doctors/${doctor.id}'),
                            onBookTap: () =>
                                context.push('/doctors/${doctor.id}/book'),
                          ),
                        ),
                    ],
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

class _FeaturedDoctorCard extends StatelessWidget {
  const _FeaturedDoctorCard({
    required this.doctor,
    required this.isSaved,
    required this.onToggleSave,
    required this.onBookTap,
    required this.onTap,
  });

  final Doctor doctor;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onBookTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 248,
        padding: const EdgeInsets.all(14),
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
                CircleAvatar(
                  radius: 21,
                  backgroundColor: Color(doctor.accentHex).withValues(alpha: 0.14),
                  child: Text(
                    doctor.initials,
                    style: TextStyle(
                      color: Color(doctor.accentHex),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        doctor.specialty,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: onToggleSave,
                  child: Icon(
                    isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 19,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '★ ${doctor.rating.toStringAsFixed(1)} (${doctor.reviewCount})',
                  style: textTheme.labelSmall?.copyWith(color: subtleText),
                ),
                Text(
                  DateFormatters.currency(doctor.consultationFee),
                  style: textTheme.titleSmall?.copyWith(
                    color: primaryColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const Spacer(),
            FilledButton(
              onPressed: onBookTap,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 38),
                backgroundColor: primaryColor,
                foregroundColor:
                    isDark ? AppColors.darkBackground : Colors.white,
              ),
              child: const Text('Book Appointment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({
    required this.doctor,
    required this.isSaved,
    required this.onToggleSave,
    required this.onViewProfile,
    required this.onBookTap,
  });

  final Doctor doctor;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onViewProfile;
  final VoidCallback onBookTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final nextSlot =
        doctor.availableSlots.isNotEmpty ? doctor.availableSlots.first : null;

    return InkWell(
      onTap: onViewProfile,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Color(doctor.accentHex).withValues(alpha: 0.14),
                child: Text(
                  doctor.initials,
                  style: TextStyle(
                    color: Color(doctor.accentHex),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor.fullName,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${doctor.specialty} • ${doctor.experienceYears} yrs exp',
                      style: textTheme.bodySmall?.copyWith(
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      doctor.clinicName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isSaved ? 'Remove bookmark' : 'Save doctor',
                onPressed: onToggleSave,
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusBadge(
                label: doctor.supportsTelehealth
                    ? 'In-Person & Video'
                    : 'In-Person Only',
                tone: doctor.supportsTelehealth
                    ? BadgeTone.info
                    : BadgeTone.neutral,
                icon: doctor.supportsTelehealth
                    ? Icons.videocam_outlined
                    : Icons.local_hospital_outlined,
              ),
              StatusBadge(
                label: nextSlot != null
                    ? 'Next: ${DateFormatters.dateTime(nextSlot)}'
                    : 'No open slots',
                tone: nextSlot != null ? BadgeTone.success : BadgeTone.warning,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Consultation Fee',
                    style: textTheme.labelSmall?.copyWith(color: subtleText),
                  ),
                  Text(
                    DateFormatters.currency(doctor.consultationFee),
                    style: textTheme.titleMedium?.copyWith(
                      color: primaryColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: onViewProfile,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('View Profile'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: onBookTap,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  child: const Text('Book'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    );
  }
}
