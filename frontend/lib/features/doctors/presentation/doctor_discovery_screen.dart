import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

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

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(doctorFilterProvider);
    final doctorsAsync = ref.watch(doctorsProvider);
    final specialtiesAsync = ref.watch(specialtiesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find a Doctor'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              key: const Key('doctorSearchField'),
              controller: _searchController,
              onChanged: (value) {
                ref.read(doctorFilterProvider.notifier).setQuery(value);
              },
              decoration: InputDecoration(
                hintText: 'Search doctor, specialty, or clinic...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: filter.query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          ref.read(doctorFilterProvider.notifier).setQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: specialtiesAsync.when(
              data: (specialties) => ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Telehealth'),
                      avatar: const Icon(Icons.videocam_outlined, size: 16),
                      selected: filter.telehealthOnly,
                      onSelected: (_) {
                        ref
                            .read(doctorFilterProvider.notifier)
                            .toggleTelehealthOnly();
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Open Slots'),
                      avatar: const Icon(Icons.event_available_outlined, size: 16),
                      selected: filter.availableOnly,
                      onSelected: (_) {
                        ref
                            .read(doctorFilterProvider.notifier)
                            .toggleAvailableOnly();
                      },
                    ),
                  ),
                  for (final specialty in specialties)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(specialty),
                        selected: filter.specialty == specialty,
                        onSelected: (_) {
                          ref
                              .read(doctorFilterProvider.notifier)
                              .setSpecialty(specialty);
                        },
                      ),
                    ),
                ],
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: AsyncValueView<List<Doctor>>(
              value: doctorsAsync,
              loadingLabel: 'Loading doctors...',
              onRetry: () => ref.invalidate(doctorsProvider),
              builder: (doctors) {
                if (doctors.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.person_search_rounded,
                    title: 'No doctors match your filters',
                    message:
                        'Try adjusting your search keywords, specialty, or telehealth filter.',
                    actionLabel: 'Reset Filters',
                    onAction: () {
                      _searchController.clear();
                      ref.read(doctorFilterProvider.notifier).reset();
                    },
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: doctors.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doctor = doctors[index];
                    return _DoctorCard(
                      doctor: doctor,
                      onTap: () => context.push('/doctors/${doctor.id}'),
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

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({
    required this.doctor,
    required this.onTap,
  });

  final Doctor doctor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final nextSlot =
        doctor.availableSlots.isNotEmpty ? doctor.availableSlots.first : null;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 26,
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
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${doctor.specialty} • ${doctor.experienceYears} yrs exp',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          doctor.clinicName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFD97706),
                            size: 18,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            doctor.rating.toStringAsFixed(1),
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormatters.currency(doctor.consultationFee),
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(
                    label: doctor.supportsTelehealth
                        ? 'Video & In-Person'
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
                    tone: nextSlot != null
                        ? BadgeTone.success
                        : BadgeTone.warning,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
