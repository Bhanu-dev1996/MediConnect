import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class FacilityDetailScreen extends ConsumerStatefulWidget {
  const FacilityDetailScreen({
    super.key,
    required this.facilityId,
  });

  final String facilityId;

  @override
  ConsumerState<FacilityDetailScreen> createState() =>
      _FacilityDetailScreenState();
}

class _FacilityDetailScreenState extends ConsumerState<FacilityDetailScreen> {
  late Future<(HealthcareFacility?, List<Doctor>)> _loadFuture;
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    _loadFuture = _load();
  }

  @override
  void didUpdateWidget(covariant FacilityDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.facilityId != widget.facilityId) {
      _loadFuture = _load();
    }
  }

  Future<(HealthcareFacility?, List<Doctor>)> _load() async {
    final discoveryRepo = ref.read(discoveryRepositoryProvider);
    final doctorRepo = ref.read(doctorRepositoryProvider);
    final facility = await discoveryRepo.fetchFacilityById(widget.facilityId);
    if (facility == null) return (null, const <Doctor>[]);
    final allDoctors = await doctorRepo.fetchDoctors();
    final matched = allDoctors
        .where(
          (d) =>
              facility.doctorIds.contains(d.id) ||
              facility.specialties.contains(d.specialty),
        )
        .toList();
    return (facility, matched);
  }

  void _showNotice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = ref.watch(dashboardOfflineProvider);

    return FutureBuilder<(HealthcareFacility?, List<Doctor>)>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Facility Details')),
            body: Center(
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
                    const Text('Unable to load facility details.'),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => setState(() => _loadFuture = _load()),
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final facility = snapshot.data?.$1;
        final doctors = snapshot.data?.$2 ?? const <Doctor>[];

        if (facility == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Facility Details')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Facility not found.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go('/facilities'),
                    child: const Text('Browse Facilities'),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                if (isOffline)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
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
                      "You're offline. Showing cached demo facility information.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 720;
                      return Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 860 : 720,
                          ),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                            children: [
                              Row(
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      if (Navigator.of(context).canPop()) {
                                        Navigator.of(context).pop();
                                      } else {
                                        context.go('/facilities');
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
                                      child: const Icon(
                                        Icons.arrow_back_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Facility Details',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF0E3E3A)
                                          : AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Simulated Demo Facility',
                                      style: TextStyle(
                                        color: primaryColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Container(
                                constraints: const BoxConstraints(
                                  minHeight: 170,
                                ),
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isDark
                                        ? const [
                                            Color(0xFF0E4D47),
                                            Color(0xFF0A3330),
                                          ]
                                        : const [
                                            AppColors.primary,
                                            Color(0xFF0F6B60),
                                          ],
                                  ),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            facility.category.label
                                                .toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            facility.operatingHours
                                                    .toLowerCase()
                                                    .contains('24')
                                                ? 'Open 24h'
                                                : 'Open Today',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      facility.name,
                                      style: textTheme.headlineSmall?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 17,
                                          color: Color(0xFFFBBF24),
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            '${facility.rating.toStringAsFixed(1)} • ${facility.distanceKm} km away (Simulated)',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall?.copyWith(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: _QuickFacilityAction(
                                      key: const Key('facilityCallButton'),
                                      icon: LucideIcons.phone,
                                      label: 'Call Demo',
                                      primaryColor: primaryColor,
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      onTap: () => _showNotice(
                                        'Simulated demo number: ${facility.phone}',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _QuickFacilityAction(
                                      key: const Key(
                                        'facilityDirectionsButton',
                                      ),
                                      icon: LucideIcons.navigation,
                                      label: 'Directions',
                                      primaryColor: primaryColor,
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      onTap: () => _showNotice(
                                        'Directions preview (simulated): ${facility.address}',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _QuickFacilityAction(
                                      key: const Key('facilityShareButton'),
                                      icon: LucideIcons.share2,
                                      label: 'Share',
                                      primaryColor: primaryColor,
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      onTap: () => _showNotice(
                                        'Sharing "${facility.name}" (simulated)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _QuickFacilityAction(
                                      key: const Key('facilitySaveButton'),
                                      icon: _isSaved
                                          ? Icons.bookmark_rounded
                                          : Icons.bookmark_border_rounded,
                                      label: _isSaved ? 'Saved' : 'Save',
                                      primaryColor: primaryColor,
                                      surfaceColor: _isSaved
                                          ? (isDark
                                              ? const Color(0xFF0E3E3A)
                                              : AppColors.primaryContainer)
                                          : surfaceColor,
                                      borderColor:
                                          _isSaved ? primaryColor : borderColor,
                                      onTap: () {
                                        setState(() => _isSaved = !_isSaved);
                                        _showNotice(
                                          _isSaved
                                              ? '${facility.name} saved.'
                                              : 'Removed from saved facilities.',
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'About This Facility',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                facility.description,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: subtleText,
                                  height: 1.45,
                                ),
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
                                  children: [
                                    _DetailInfoRow(
                                      icon: LucideIcons.mapPin,
                                      title: 'Demo Address',
                                      value: facility.address,
                                      primaryColor: primaryColor,
                                    ),
                                    Divider(height: 20, color: borderColor),
                                    _DetailInfoRow(
                                      icon: LucideIcons.clock,
                                      title: 'Operating Hours',
                                      value: facility.operatingHours,
                                      primaryColor: primaryColor,
                                    ),
                                    Divider(height: 20, color: borderColor),
                                    _DetailInfoRow(
                                      icon: LucideIcons.phone,
                                      title: 'Demo Contact',
                                      value: facility.phone,
                                      primaryColor: primaryColor,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              if (isWide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _FacilityTagsSection(
                                        facility: facility,
                                        primaryColor: primaryColor,
                                        onSelectSpecialty: (s) {
                                          ref
                                              .read(
                                                doctorFilterProvider.notifier,
                                              )
                                              .setSpecialty(s);
                                          context.go('/doctors');
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 18),
                                    Expanded(
                                      child: _DoctorsAndAmenitiesSection(
                                        facility: facility,
                                        doctors: doctors,
                                        primaryColor: primaryColor,
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                _FacilityTagsSection(
                                  facility: facility,
                                  primaryColor: primaryColor,
                                  onSelectSpecialty: (s) {
                                    ref
                                        .read(doctorFilterProvider.notifier)
                                        .setSpecialty(s);
                                    context.go('/doctors');
                                  },
                                ),
                                const SizedBox(height: 18),
                                _DoctorsAndAmenitiesSection(
                                  facility: facility,
                                  doctors: doctors,
                                  primaryColor: primaryColor,
                                ),
                              ],
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF3B1219)
                                      : const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color:
                                        AppColors.error.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      LucideIcons.triangleAlert,
                                      size: 18,
                                      color: AppColors.error,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Emergency Care Notice',
                                            style:
                                                textTheme.labelLarge?.copyWith(
                                              color: AppColors.error,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'For life-threatening emergencies, call your local emergency number immediately. All facility details shown here are demo data.',
                                            style: textTheme.bodySmall?.copyWith(
                                              color: isDark
                                                  ? AppColors.darkTextSecondary
                                                  : AppColors.textSecondary,
                                              height: 1.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    border: Border(top: BorderSide(color: borderColor)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              key: const Key('facilityViewDoctorsButton'),
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: isDark
                                    ? AppColors.darkBackground
                                    : Colors.white,
                              ),
                              onPressed: () {
                                if (facility.specialties.isNotEmpty) {
                                  ref
                                      .read(doctorFilterProvider.notifier)
                                      .setSpecialty(facility.specialties.first);
                                }
                                context.go('/doctors');
                              },
                              child: const Text('View Doctors'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuickFacilityAction extends StatelessWidget {
  const _QuickFacilityAction({
    super.key,
    required this.icon,
    required this.label,
    required this.primaryColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color primaryColor;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: primaryColor),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilityTagsSection extends StatelessWidget {
  const _FacilityTagsSection({
    required this.facility,
    required this.primaryColor,
    required this.onSelectSpecialty,
  });

  final HealthcareFacility facility;
  final Color primaryColor;
  final ValueChanged<String> onSelectSpecialty;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Services Offered',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in facility.services) Chip(label: Text(s)),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Specialties Available',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in facility.specialties)
              ActionChip(
                label: Text(s),
                onPressed: () => onSelectSpecialty(s),
              ),
          ],
        ),
      ],
    );
  }
}

class _DoctorsAndAmenitiesSection extends StatelessWidget {
  const _DoctorsAndAmenitiesSection({
    required this.facility,
    required this.doctors,
    required this.primaryColor,
  });

  final HealthcareFacility facility;
  final List<Doctor> doctors;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (doctors.isNotEmpty) ...[
          Text(
            'Associated Doctors (Demo)',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final doc in doctors)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(child: Text(doc.initials)),
                title: Text(doc.fullName),
                subtitle: Text(doc.specialty),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/doctors/${doc.id}'),
              ),
            ),
          const SizedBox(height: 14),
        ],
        Text(
          'Amenities',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in facility.amenities)
              Chip(
                avatar: Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: primaryColor,
                ),
                label: Text(a),
              ),
          ],
        ),
      ],
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.primaryColor,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: primaryColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
