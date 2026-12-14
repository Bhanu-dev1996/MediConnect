import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/healora_date_picker.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

class DoctorAvailabilityScreen extends ConsumerStatefulWidget {
  const DoctorAvailabilityScreen({
    super.key,
    required this.doctorId,
  });

  final String doctorId;

  @override
  ConsumerState<DoctorAvailabilityScreen> createState() =>
      _DoctorAvailabilityScreenState();
}

class _DoctorAvailabilityScreenState
    extends ConsumerState<DoctorAvailabilityScreen> {
  VisitType _visitType = VisitType.inPerson;
  DateTime? _selectedDate;
  DateTime? _selectedSlot;

  void _syncInitialSlot(Doctor doctor) {
    if (_selectedDate != null) return;
    if (doctor.availableSlots.isNotEmpty) {
      final first = doctor.availableSlots.first;
      _selectedDate = DateTime(first.year, first.month, first.day);
      _selectedSlot = first;
    } else {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctorAsync = ref.watch(doctorDetailProvider(widget.doctorId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: AsyncValueView<Doctor?>(
          value: doctorAsync,
          onRetry: () => ref.invalidate(doctorDetailProvider(widget.doctorId)),
          builder: (doctor) {
            if (doctor == null) {
              return EmptyStateView(
                icon: Icons.person_off_outlined,
                title: 'Doctor not found',
                message: 'Availability could not be loaded for this doctor.',
                actionLabel: 'Back to Doctors',
                onAction: () => context.go('/doctors'),
              );
            }

            _syncInitialSlot(doctor);
            final effectiveDate = _selectedDate!;

            final slotDates = <DateTime>[];
            for (final slot in doctor.availableSlots) {
              final d = DateTime(slot.year, slot.month, slot.day);
              if (!slotDates.any((x) => x.isAtSameMomentAs(d))) {
                slotDates.add(d);
              }
            }
            slotDates.sort();

            final displayDays = <DateTime>[
              for (var i = 0; i < 6; i++)
                DateTime(
                  effectiveDate.year,
                  effectiveDate.month,
                  effectiveDate.day,
                ).add(Duration(days: i)),
            ];
            for (final sd in slotDates) {
              if (!displayDays.any((x) => x.isAtSameMomentAs(sd))) {
                displayDays.add(sd);
              }
            }
            displayDays.sort();

            final daySlots = doctor.availableSlots.where((s) {
              return s.year == effectiveDate.year &&
                  s.month == effectiveDate.month &&
                  s.day == effectiveDate.day;
            }).toList();

            final morning = daySlots.where((s) => s.hour < 12).toList();
            final afternoon =
                daySlots.where((s) => s.hour >= 12 && s.hour < 17).toList();
            final evening = daySlots.where((s) => s.hour >= 17).toList();

            return Column(
              children: [
                BookingStepHeader(
                  title: 'Doctor Availability',
                  onBack: () {
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      context.go('/doctors');
                    }
                  },
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        children: [
                          DoctorMiniSummaryCard(doctor: doctor, caption: ''),
                          const SizedBox(height: 16),
                          Text(
                            'Consultation Type & Facility',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: const Text('In-Person'),
                                  selected: _visitType == VisitType.inPerson,
                                  onSelected: (_) => setState(
                                    () => _visitType = VisitType.inPerson,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ChoiceChip(
                                  label: const Text('Video Visit'),
                                  selected: _visitType == VisitType.video &&
                                      doctor.supportsTelehealth,
                                  onSelected: doctor.supportsTelehealth
                                      ? (_) => setState(
                                            () => _visitType = VisitType.video,
                                          )
                                      : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.mapPin,
                                  size: 16,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    doctor.clinicName,
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  DateFormat('MMMM y').format(effectiveDate),
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final picked = await showHealoraDatePicker(
                                    context: context,
                                    title: 'Select Appointment Date',
                                    initialDate: effectiveDate,
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now()
                                        .add(const Duration(days: 60)),
                                  );
                                  if (picked != null && mounted) {
                                    final d = DateTime(
                                      picked.year,
                                      picked.month,
                                      picked.day,
                                    );
                                    setState(() {
                                      _selectedDate = d;
                                      _selectedSlot =
                                          doctor.availableSlots.where((s) {
                                        return s.year == d.year &&
                                            s.month == d.month &&
                                            s.day == d.day;
                                      }).firstOrNull;
                                    });
                                  }
                                },
                                icon: Icon(
                                  LucideIcons.calendar,
                                  size: 15,
                                  color: primaryColor,
                                ),
                                label: Text(
                                  'Pick Date',
                                  style: TextStyle(color: primaryColor),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 68,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: displayDays.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final day = displayDays[idx];
                                final isSelected =
                                    day.year == effectiveDate.year &&
                                        day.month == effectiveDate.month &&
                                        day.day == effectiveDate.day;
                                final hasOpen = doctor.availableSlots.any(
                                  (s) =>
                                      s.year == day.year &&
                                      s.month == day.month &&
                                      s.day == day.day,
                                );
                                return InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    final first = doctor.availableSlots
                                        .where(
                                          (s) =>
                                              s.year == day.year &&
                                              s.month == day.month &&
                                              s.day == day.day,
                                        )
                                        .firstOrNull;
                                    setState(() {
                                      _selectedDate = day;
                                      _selectedSlot = first;
                                    });
                                  },
                                  child: Container(
                                    width: 60,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? primaryColor
                                          : surfaceColor,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSelected
                                            ? primaryColor
                                            : borderColor,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          DateFormat('E').format(day),
                                          style: textTheme.labelSmall?.copyWith(
                                            color: isSelected
                                                ? (isDark
                                                    ? AppColors.darkBackground
                                                    : Colors.white)
                                                : subtleText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          day.day.toString().padLeft(2, '0'),
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: isSelected
                                                ? (isDark
                                                    ? AppColors.darkBackground
                                                    : Colors.white)
                                                : null,
                                          ),
                                        ),
                                        if (hasOpen)
                                          Container(
                                            margin:
                                                const EdgeInsets.only(top: 3),
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isSelected
                                                  ? (isDark
                                                      ? AppColors.darkBackground
                                                      : Colors.white)
                                                  : primaryColor,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (daySlots.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: isDark
                                        ? const Color(0xFF0E3E3A)
                                        : AppColors.primaryContainer,
                                    child: Icon(
                                      LucideIcons.calendarX,
                                      color: primaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No appointment slots',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'No openings remain on ${DateFormatters.shortDate(effectiveDate)}.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                    ),
                                  ),
                                  if (slotDates.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton(
                                      onPressed: () {
                                        final nextDay = slotDates.first;
                                        setState(() {
                                          _selectedDate = nextDay;
                                          _selectedSlot = doctor.availableSlots
                                              .where(
                                                (s) =>
                                                    s.year == nextDay.year &&
                                                    s.month == nextDay.month &&
                                                    s.day == nextDay.day,
                                              )
                                              .firstOrNull;
                                        });
                                      },
                                      child: Text(
                                        'Jump to ${DateFormatters.weekdayDate(slotDates.first)}',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            )
                          else ...[
                            if (morning.isNotEmpty)
                              _AvailabilityGroup(
                                title: 'Morning',
                                slots: morning,
                                selected: _selectedSlot,
                                onSelect: (s) =>
                                    setState(() => _selectedSlot = s),
                              ),
                            if (afternoon.isNotEmpty)
                              _AvailabilityGroup(
                                title: 'Afternoon',
                                slots: afternoon,
                                selected: _selectedSlot,
                                onSelect: (s) =>
                                    setState(() => _selectedSlot = s),
                              ),
                            if (evening.isNotEmpty)
                              _AvailabilityGroup(
                                title: 'Evening',
                                slots: evening,
                                selected: _selectedSlot,
                                onSelect: (s) =>
                                    setState(() => _selectedSlot = s),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                BookingPinnedBottomBar(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_selectedSlot != null) ...[
                        Text(
                          '${DateFormatters.dateTime(_selectedSlot!)} • ${doctor.clinicName}',
                          textAlign: TextAlign.center,
                          style: textTheme.labelSmall?.copyWith(
                            color: subtleText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      FilledButton(
                        key: const Key('availabilityContinueBookingButton'),
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor:
                              isDark ? AppColors.darkBackground : Colors.white,
                        ),
                        onPressed: _selectedSlot == null
                            ? null
                            : () => context.push(
                                  '/doctors/${doctor.id}/book?visitType=${_visitType == VisitType.video ? 'video' : 'inPerson'}',
                                ),
                        child: Text(
                          _selectedSlot == null
                              ? 'Select a Time Slot'
                              : 'Continue to Booking →',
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

class _AvailabilityGroup extends StatelessWidget {
  const _AvailabilityGroup({
    required this.title,
    required this.slots,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final List<DateTime> slots;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final slot in slots)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelect(slot),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: selected != null &&
                              selected!.isAtSameMomentAs(slot)
                          ? primaryColor
                          : surfaceColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected != null &&
                                selected!.isAtSameMomentAs(slot)
                            ? primaryColor
                            : borderColor,
                      ),
                    ),
                    child: Text(
                      DateFormatters.time(slot),
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected != null &&
                                selected!.isAtSameMomentAs(slot)
                            ? (isDark ? AppColors.darkBackground : Colors.white)
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

final _savedAllDoctorsProvider = FutureProvider<List<Doctor>>(
  (ref) => ref.read(doctorRepositoryProvider).fetchDoctors(),
  retry: (_, _) => null,
);

class SavedDoctorsScreen extends ConsumerStatefulWidget {
  const SavedDoctorsScreen({super.key});

  @override
  ConsumerState<SavedDoctorsScreen> createState() => _SavedDoctorsScreenState();
}

class _SavedDoctorsScreenState extends ConsumerState<SavedDoctorsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final savedIds = ref.watch(savedDoctorIdsProvider);
    final doctorsAsync = ref.watch(popularDoctorsProvider);
    final allDoctorsAsync = ref.watch(_savedAllDoctorsProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final sourceDoctors = allDoctorsAsync.value ?? doctorsAsync.value ?? [];
    final q = _searchController.text.trim().toLowerCase();
    final savedDoctors = sourceDoctors.where((d) {
      if (!savedIds.contains(d.id)) return false;
      if (q.isEmpty) return true;
      return d.fullName.toLowerCase().contains(q) ||
          d.specialty.toLowerCase().contains(q) ||
          d.clinicName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            BookingStepHeader(
              title: 'Saved Doctors',
              onBack: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  context.go('/doctors');
                }
              },
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search saved doctors',
                          prefixIcon: Icon(LucideIcons.search, size: 18),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${savedDoctors.length} saved doctor${savedDoctors.length == 1 ? '' : 's'}',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 12),
                      if (savedDoctors.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 42),
                          child: Column(
                            children: [
                              CircleAvatar(
                                radius: 34,
                                backgroundColor: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer,
                                child: Icon(
                                  LucideIcons.bookmark,
                                  size: 28,
                                  color: primaryColor,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'No saved doctors yet',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Bookmark clinicians while browsing to compare fees, slots, and book faster later.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(160, 44),
                                  backgroundColor: primaryColor,
                                  foregroundColor: isDark
                                      ? AppColors.darkBackground
                                      : Colors.white,
                                ),
                                onPressed: () => context.go('/doctors'),
                                child: const Text('Explore Doctors'),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final doc in savedDoctors)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => context.push('/doctors/${doc.id}'),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: surfaceColor,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: Color(doc.accentHex)
                                            .withValues(alpha: 0.14),
                                        child: Text(
                                          doc.initials,
                                          style: TextStyle(
                                            color: Color(doc.accentHex),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              doc.fullName,
                                              style: textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              '${doc.specialty} • ${doc.clinicName}',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                color: subtleText,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${DateFormatters.currency(doc.consultationFee)} • ${doc.experienceYears} yrs exp',
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
                                                color: primaryColor,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Remove bookmark',
                                        onPressed: () => ref
                                            .read(savedDoctorIdsProvider.notifier)
                                            .toggleSaved(doc.id),
                                        icon: Icon(
                                          Icons.bookmark_rounded,
                                          color: primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              context.push('/doctors/${doc.id}'),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 40),
                                          ),
                                          child: const Text('View Profile'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () => context.push(
                                            '/doctors/${doc.id}/book',
                                          ),
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 40),
                                            backgroundColor: primaryColor,
                                            foregroundColor: isDark
                                                ? AppColors.darkBackground
                                                : Colors.white,
                                          ),
                                          child: const Text('Book Appointment'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            ),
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
