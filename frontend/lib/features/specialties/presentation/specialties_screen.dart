import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class SpecialtyMetadata {
  const SpecialtyMetadata({
    required this.name,
    required this.icon,
    required this.accent,
    required this.description,
    this.isPopular = false,
    this.isDiscoveryOnly = false,
  });

  final String name;
  final IconData icon;
  final Color accent;
  final String description;
  final bool isPopular;
  final bool isDiscoveryOnly;
}

const List<SpecialtyMetadata> healoraSpecialtiesCatalog = [
  SpecialtyMetadata(
    name: 'General Practice',
    icon: LucideIcons.stethoscope,
    accent: Color(0xFF087F72),
    description: 'Primary care, annual checkups & preventive screenings.',
    isPopular: true,
  ),
  SpecialtyMetadata(
    name: 'Cardiology',
    icon: LucideIcons.heartPulse,
    accent: Color(0xFFE11D48),
    description: 'Heart health, blood pressure & lipid wellness.',
    isPopular: true,
  ),
  SpecialtyMetadata(
    name: 'Dermatology',
    icon: LucideIcons.sparkles,
    accent: Color(0xFFD97706),
    description: 'Skin, hair & allergy consultations.',
    isPopular: true,
  ),
  SpecialtyMetadata(
    name: 'Neurology',
    icon: LucideIcons.brain,
    accent: Color(0xFF4F46E5),
    description: 'Headaches, sleep neurology & nerve health.',
  ),
  SpecialtyMetadata(
    name: 'Orthopedics',
    icon: LucideIcons.bone,
    accent: Color(0xFF0284C7),
    description: 'Joints, spine mobility & musculoskeletal recovery.',
  ),
  SpecialtyMetadata(
    name: 'Dentistry',
    icon: LucideIcons.smile,
    accent: Color(0xFF0891B2),
    description: 'Preventive oral hygiene & restorative care.',
  ),
  SpecialtyMetadata(
    name: 'Ophthalmology',
    icon: LucideIcons.eye,
    accent: Color(0xFF7C3AED),
    description: 'Vision screening & eye wellness checks.',
  ),
  SpecialtyMetadata(
    name: 'Pediatrics',
    icon: LucideIcons.baby,
    accent: Color(0xFF059669),
    description: 'Child health discovery (browse only in this phase).',
    isPopular: true,
    isDiscoveryOnly: true,
  ),
  SpecialtyMetadata(
    name: 'ENT',
    icon: LucideIcons.ear,
    accent: Color(0xFFEA580C),
    description: 'Ear, nose, sinus & throat evaluations.',
  ),
  SpecialtyMetadata(
    name: 'Gynecology',
    icon: LucideIcons.heartHandshake,
    accent: Color(0xFFDB2777),
    description: 'Women health & preventive screenings.',
  ),
  SpecialtyMetadata(
    name: 'Psychiatry',
    icon: LucideIcons.sun,
    accent: Color(0xFF9333EA),
    description: 'Stress, mood & behavioral wellbeing support.',
  ),
  SpecialtyMetadata(
    name: 'Pulmonology',
    icon: LucideIcons.wind,
    accent: Color(0xFF0D9488),
    description: 'Breathing, asthma & respiratory health.',
  ),
  SpecialtyMetadata(
    name: 'Gastroenterology',
    icon: LucideIcons.shield,
    accent: Color(0xFFB45309),
    description: 'Digestive health & nutritional balance.',
  ),
  SpecialtyMetadata(
    name: 'Urology',
    icon: LucideIcons.droplets,
    accent: Color(0xFF2563EB),
    description: 'Urinary & kidney wellness evaluations.',
  ),
  SpecialtyMetadata(
    name: 'Physiotherapy',
    icon: LucideIcons.activity,
    accent: Color(0xFF16A34A),
    description: 'Physical rehab, posture & strength recovery.',
  ),
];

class SpecialtiesScreen extends ConsumerStatefulWidget {
  const SpecialtiesScreen({super.key});

  @override
  ConsumerState<SpecialtiesScreen> createState() => _SpecialtiesScreenState();
}

class _SpecialtiesScreenState extends ConsumerState<SpecialtiesScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _isListView = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSpecialty(SpecialtyMetadata item) {
    if (item.isDiscoveryOnly) {
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheetCtx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Pediatrics Discovery',
                    style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pediatrics is discovery-only in Phase 2: you can browse seeded pediatricians, without creating child or dependent accounts yet.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('continueToPediatricsButton'),
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      ref
                          .read(doctorFilterProvider.notifier)
                          .setSpecialty(item.name);
                      context.go('/doctors');
                    },
                    child: const Text('Browse Pediatricians'),
                  ),
                ],
              ),
            ),
          );
        },
      );
      return;
    }

    ref.read(doctorFilterProvider.notifier).setSpecialty(item.name);
    context.go('/doctors');
  }

  int _doctorCountFor(String specialtyName, List<Doctor> doctors) {
    return doctors
        .where(
          (d) =>
              d.specialty.toLowerCase() == specialtyName.toLowerCase() ||
              (specialtyName == 'General Practice' &&
                  d.specialty.toLowerCase() == 'general medicine'),
        )
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final doctorsAsync = ref.watch(popularDoctorsProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final doctors = doctorsAsync.value ?? const <Doctor>[];

    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? healoraSpecialtiesCatalog
        : healoraSpecialtiesCatalog
            .where(
              (item) =>
                  item.name.toLowerCase().contains(q) ||
                  item.description.toLowerCase().contains(q),
            )
            .toList();
    final popular =
        healoraSpecialtiesCatalog.where((s) => s.isPopular).toList();

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Healthcare Specialties',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('toggleSpecialtiesLayoutButton'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _isListView = !_isListView),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            _isListView
                                ? Icons.grid_view_rounded
                                : Icons.view_list_rounded,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A280A)
                          : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "You're offline. Showing cached specialty directory.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: doctorsAsync.when(
                    loading: () => LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 720 ? 5 : 3;
                        return GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.9,
                          ),
                          itemCount: 9,
                          itemBuilder: (_, _) => Container(
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurface
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                          ),
                        );
                      },
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 36,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 10),
                            const Text('Unable to load specialties.'),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () =>
                                  ref.invalidate(popularDoctorsProvider),
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (_) => LayoutBuilder(
                      builder: (context, constraints) {
                        final isTablet = constraints.maxWidth >= 720;
                        final gridCols = isTablet ? 5 : 3;

                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                          children: [
                            Text(
                              'Browse by specialty',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Select a medical specialty to view matching doctors.',
                              style:
                                  textTheme.bodySmall?.copyWith(color: subtleText),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              key: const Key('specialtiesSearchField'),
                              controller: _searchController,
                              onChanged: (v) => setState(() => _query = v),
                              decoration: InputDecoration(
                                hintText: 'Search 15 medical specialties...',
                                prefixIcon:
                                    const Icon(LucideIcons.search, size: 18),
                                suffixIcon: _query.isNotEmpty
                                    ? IconButton(
                                        key: const Key(
                                          'clearSpecialtiesSearchButton',
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _query = '');
                                        },
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            if (_query.isEmpty) ...[
                              const SizedBox(height: 18),
                              Text(
                                'Popular Specialties',
                                style: textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 112,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: popular.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (context, index) {
                                    final item = popular[index];
                                    final count =
                                        _doctorCountFor(item.name, doctors);
                                    return SizedBox(
                                      width: 152,
                                      child: _SpecialtyGridCard(
                                        item: item,
                                        doctorCount: count,
                                        surfaceColor: surfaceColor,
                                        borderColor: borderColor,
                                        subtleText: subtleText,
                                        onTap: () => _openSpecialty(item),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _query.isEmpty
                                      ? 'All Specialties (${filtered.length})'
                                      : 'Matching Specialties (${filtered.length})',
                                  style: textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (filtered.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: surfaceColor,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      LucideIcons.searchX,
                                      size: 28,
                                      color: primaryColor,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'No matching specialties',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    OutlinedButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                      child: const Text('Clear Search'),
                                    ),
                                  ],
                                ),
                              )
                            else if (_isListView)
                              Column(
                                children: [
                                  for (final item in filtered)
                                    Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: item.accent
                                              .withValues(alpha: 0.14),
                                          child: Icon(
                                            item.icon,
                                            size: 18,
                                            color: item.accent,
                                          ),
                                        ),
                                        title: Text(
                                          item.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        subtitle: Text(
                                          item.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        trailing: const Icon(
                                          Icons.chevron_right_rounded,
                                        ),
                                        onTap: () => _openSpecialty(item),
                                      ),
                                    ),
                                ],
                              )
                            else
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: gridCols,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: isTablet ? 1.05 : 0.88,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final item = filtered[index];
                                  return _SpecialtyGridCard(
                                    item: item,
                                    doctorCount:
                                        _doctorCountFor(item.name, doctors),
                                    surfaceColor: surfaceColor,
                                    borderColor: borderColor,
                                    subtleText: subtleText,
                                    onTap: () => _openSpecialty(item),
                                  );
                                },
                              ),
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: primaryColor.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        LucideIcons.helpCircle,
                                        size: 18,
                                        color: primaryColor,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Not sure which specialty you need?',
                                          style: textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: primaryColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Start with General Practice or explore all available clinicians.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: primaryColor,
                                      foregroundColor: isDark
                                          ? AppColors.darkBackground
                                          : Colors.white,
                                    ),
                                    onPressed: () {
                                      ref
                                          .read(doctorFilterProvider.notifier)
                                          .reset();
                                      context.go('/doctors');
                                    },
                                    child: const Text('Browse All Doctors'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecialtyGridCard extends StatelessWidget {
  const _SpecialtyGridCard({
    required this.item,
    required this.doctorCount,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTap,
  });

  final SpecialtyMetadata item;
  final int doctorCount;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: item.accent.withValues(alpha: 0.14),
              child: Icon(item.icon, size: 18, color: item.accent),
            ),
            const SizedBox(height: 8),
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.isDiscoveryOnly
                  ? 'Discovery'
                  : '$doctorCount ${doctorCount == 1 ? 'doctor' : 'doctors'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 10.5,
                color: subtleText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
