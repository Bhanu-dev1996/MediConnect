import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/payments/controllers/payments_controller.dart';
import 'package:qr_flutter/qr_flutter.dart';

final _allBookingDoctorsProvider = FutureProvider<List<Doctor>>(
  (ref) => ref.read(doctorRepositoryProvider).fetchDoctors(),
  retry: (_, _) => null,
);

class BookAppointmentScreen extends ConsumerStatefulWidget {
  const BookAppointmentScreen({
    super.key,
    this.doctorId,
    this.initialVisitType,
  });

  final String? doctorId;
  final VisitType? initialVisitType;

  @override
  ConsumerState<BookAppointmentScreen> createState() =>
      _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends ConsumerState<BookAppointmentScreen> {
  final _step1SearchController = TextEditingController();
  final _step2SearchController = TextEditingController();
  final _patientFormKey = GlobalKey<FormState>();
  final _patientNameController = TextEditingController();
  final _patientPhoneController = TextEditingController();
  final _reasonController = TextEditingController();
  final _notesController = TextEditingController();

  late int _currentStep;
  bool _prefilledFromDoctorId = false;
  bool _prefilledPatient = false;

  // Step 1 / 2 selections
  String _selectedSpecialty = 'All';
  bool _under70Only = false;
  bool _videoOnlyFilter = false;
  HealthcareFacility? _preferredFacility;
  Doctor? _selectedDoctor;

  // Step 3 / 4 selections
  VisitType _visitType = VisitType.inPerson;
  DateTime? _selectedDate;
  DateTime? _selectedSlot;

  // Step 5 selections
  DateTime? _patientDob;
  bool _showStep5ValidationBanner = false;

  // Step 7 / 8 / 9 state
  PaymentMethod _paymentMethod = PaymentMethod.card;
  bool _isSubmitting = false;
  String? _paymentFailureMessage;
  Appointment? _bookedAppointment;

  @override
  void initState() {
    super.initState();
    _currentStep = widget.doctorId != null ? 3 : 1;
    if (widget.initialVisitType != null) {
      _visitType = widget.initialVisitType!;
      _videoOnlyFilter = widget.initialVisitType == VisitType.video;
    }
  }

  @override
  void dispose() {
    _step1SearchController.dispose();
    _step2SearchController.dispose();
    _patientNameController.dispose();
    _patientPhoneController.dispose();
    _reasonController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _syncInitialPatient() {
    if (_prefilledPatient) return;
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    _prefilledPatient = true;
    _patientNameController.text = patient.fullName;
    _patientPhoneController.text = patient.phone;
    _patientDob = patient.dateOfBirth;
  }

  void _syncInitialDoctor(List<Doctor> doctors) {
    if (_prefilledFromDoctorId || doctors.isEmpty) return;
    if (widget.doctorId != null) {
      final match = doctors.where((d) => d.id == widget.doctorId).firstOrNull;
      if (match != null) {
        _prefilledFromDoctorId = true;
        _selectDoctor(match, preserveStep: true);
        return;
      }
    }
    if (_selectedDoctor == null) {
      _selectDoctor(doctors.first, preserveStep: true);
    }
  }

  void _selectDoctor(Doctor doctor, {bool preserveStep = false}) {
    _selectedDoctor = doctor;
    if (!doctor.supportsTelehealth) {
      _visitType = VisitType.inPerson;
    }
    if (doctor.availableSlots.isNotEmpty) {
      final first = doctor.availableSlots.first;
      _selectedSlot = first;
      _selectedDate = DateTime(first.year, first.month, first.day);
    } else {
      _selectedSlot = null;
      _selectedDate = null;
    }
    if (!preserveStep && mounted) {
      setState(() {});
    }
  }

  void _goBack() {
    if (_currentStep <= 1) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        context.go('/home');
      }
      return;
    }
    if (_currentStep == 9) {
      setState(() => _currentStep = 8);
      return;
    }
    if (_currentStep == 8) {
      context.go('/appointments');
      return;
    }
    setState(() {
      _paymentFailureMessage = null;
      _currentStep = _currentStep - 1;
    });
  }

  String _bookingReferenceFor(Appointment appt) {
    final cleaned = appt.id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    final suffix = cleaned.length >= 4
        ? cleaned.substring(cleaned.length - 4)
        : cleaned.padLeft(4, '0');
    return 'HLR-DEMO-$suffix';
  }

  Future<void> _submitBooking(Doctor doctor) async {
    final slot = _selectedSlot ??
        (doctor.availableSlots.isNotEmpty ? doctor.availableSlots.first : null);
    if (slot == null) return;

    final effectiveVisitType =
        doctor.supportsTelehealth ? _visitType : VisitType.inPerson;
    final notes = _notesController.text.trim();
    final combinedReason = notes.isEmpty
        ? _reasonController.text.trim()
        : '${_reasonController.text.trim()} • Notes: $notes';

    setState(() {
      _isSubmitting = true;
      _paymentFailureMessage = null;
    });

    try {
      final created = await ref
          .read(appointmentsControllerProvider.notifier)
          .bookAppointment(
            doctorId: doctor.id,
            scheduledAt: slot,
            visitType: effectiveVisitType,
            reason: combinedReason,
          );
      await ref.read(paymentsControllerProvider.notifier).processCheckout(
            appointmentId: created.id,
            title: '${doctor.specialty} (${effectiveVisitType.label})',
            doctorName: doctor.fullName,
            amount: doctor.consultationFee,
            method: _paymentMethod,
          );
      if (!mounted) return;
      setState(() {
        _bookedAppointment = created;
        _currentStep = 8;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _paymentFailureMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _paymentFailureMessage =
            'The simulated authorization did not go through. No charges were made.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _pickFacilitySheet(List<HealthcareFacility> facilities) async {
    final chosen = await showModalBottomSheet<HealthcareFacility?>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Preferred Facility',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  title: const Text('All available clinics'),
                  trailing: _preferredFacility == null
                      ? Icon(Icons.check_rounded, color: primaryColor)
                      : null,
                  onTap: () => Navigator.of(sheetCtx).pop(null),
                ),
                for (final fac in facilities)
                  ListTile(
                    title: Text(fac.name),
                    subtitle: Text('${fac.city} • ${fac.distanceKm} km'),
                    trailing: _preferredFacility?.id == fac.id
                        ? Icon(Icons.check_rounded, color: primaryColor)
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(fac),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => _preferredFacility = chosen);
  }

  @override
  Widget build(BuildContext context) {
    _syncInitialPatient();

    final doctorsAsync = ref.watch(_allBookingDoctorsProvider);
    final facilitiesAsync = ref.watch(facilitiesProvider);
    final specialtiesAsync = ref.watch(specialtiesProvider);

    final doctors = doctorsAsync.value ?? const <Doctor>[];
    _syncInitialDoctor(doctors);

    final facilities = facilitiesAsync.value ?? const <HealthcareFacility>[];
    final specialties = specialtiesAsync.value ?? const <String>[];
    final activeDoctor = _selectedDoctor ??
        (doctors.isNotEmpty ? doctors.first : null);

    return PopScope(
      canPop: _currentStep <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              if (_currentStep <= 7 || _currentStep == 9)
                BookingStepHeader(
                  title: _headerTitleFor(_currentStep),
                  stepNumber: _currentStep <= 7 ? _currentStep : null,
                  onBack: _goBack,
                ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: _buildBody(
                      context,
                      doctorsAsync: doctorsAsync,
                      doctors: doctors,
                      activeDoctor: activeDoctor,
                      facilities: facilities,
                      specialties: specialties,
                    ),
                  ),
                ),
              ),
              if (_currentStep != 8)
                _buildBottomBar(
                  context,
                  activeDoctor: activeDoctor,
                  doctors: doctors,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _headerTitleFor(int step) => switch (step) {
        1 => 'Book Appointment',
        2 => 'Select Doctor',
        3 => 'Consultation Type',
        4 => 'Select Date & Time',
        5 => 'Patient Information',
        6 => 'Review Appointment',
        7 => 'Simulated Payment',
        9 => 'Appointment Details',
        _ => 'Book Appointment',
      };

  Widget _buildBody(
    BuildContext context, {
    required AsyncValue<List<Doctor>> doctorsAsync,
    required List<Doctor> doctors,
    required Doctor? activeDoctor,
    required List<HealthcareFacility> facilities,
    required List<String> specialties,
  }) {
    return switch (_currentStep) {
      1 => _buildStep1Overview(
          context,
          doctors: doctors,
          activeDoctor: activeDoctor,
          facilities: facilities,
          specialties: specialties,
        ),
      2 => _buildStep2SelectDoctor(context, doctorsAsync: doctorsAsync),
      3 => _buildStep3ConsultationType(context, doctor: activeDoctor),
      4 => _buildStep4DateAndTime(context, doctor: activeDoctor),
      5 => _buildStep5PatientInfo(context),
      6 => _buildStep6Review(context, doctor: activeDoctor),
      7 => _buildStep7Payment(context, doctor: activeDoctor),
      8 => _buildStep8Confirmed(context, doctor: activeDoctor),
      9 => _buildStep9Details(context, doctor: activeDoctor),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _buildStep1Overview(
    BuildContext context, {
    required List<Doctor> doctors,
    required Doctor? activeDoctor,
    required List<HealthcareFacility> facilities,
    required List<String> specialties,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final visibleSpecialties = specialties
        .where((s) => s.toLowerCase() != 'all')
        .take(6)
        .toList();
    final recommended = doctors.take(2).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text(
          'Find the right care at a time that works for you.',
          style: textTheme.bodyMedium?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('bookingStep1SearchField'),
          controller: _step1SearchController,
          textInputAction: TextInputAction.search,
          onSubmitted: (value) {
            _step2SearchController.text = value;
            setState(() => _currentStep = 2);
          },
          decoration: InputDecoration(
            hintText: 'Search doctors, specialties, or clinics',
            prefixIcon: const Icon(LucideIcons.search, size: 18),
            suffixIcon: IconButton(
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              onPressed: () {
                _step2SearchController.text = _step1SearchController.text;
                setState(() => _currentStep = 2);
              },
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Consultation Type',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Step1VisitCard(
                key: const Key('bookingStep1InPersonCard'),
                icon: LucideIcons.building2,
                title: 'In-Person',
                subtitle: 'Clinic visit',
                selected: _visitType == VisitType.inPerson,
                onTap: () => setState(() {
                  _visitType = VisitType.inPerson;
                  _videoOnlyFilter = false;
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Step1VisitCard(
                key: const Key('bookingStep1VideoCard'),
                icon: LucideIcons.video,
                title: 'Video',
                subtitle: 'Remote consult',
                selected: _visitType == VisitType.video,
                onTap: () => setState(() {
                  _visitType = VisitType.video;
                  _videoOnlyFilter = true;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Popular Specialties',
                overflow: TextOverflow.ellipsis,
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _selectedSpecialty = 'All';
                _currentStep = 2;
              }),
              child: Text('See all', style: TextStyle(color: primaryColor)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: visibleSpecialties.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final spec = visibleSpecialties[idx];
              final isPicked = _selectedSpecialty == spec;
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() {
                  _selectedSpecialty = spec;
                  _currentStep = 2;
                }),
                child: Container(
                  width: 108,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isPicked
                        ? (isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer)
                        : surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isPicked ? primaryColor : borderColor,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.stethoscope,
                        size: 20,
                        color: primaryColor,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        spec,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Preferred Facility',
                overflow: TextOverflow.ellipsis,
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              'Optional',
              style: textTheme.labelSmall?.copyWith(color: subtleText),
            ),
          ],
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickFacilitySheet(facilities),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.mapPin, size: 18, color: primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _preferredFacility?.name ?? 'All available clinics',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _preferredFacility != null
                            ? '${_preferredFacility!.city} • ${_preferredFacility!.distanceKm} km'
                            : 'Tap to filter by clinic or hospital',
                        style: textTheme.labelSmall?.copyWith(color: subtleText),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, color: subtleText),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Recommended Doctors',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (final doc in recommended)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                _selectDoctor(doc);
                setState(() => _currentStep = 2);
              },
              child: DoctorMiniSummaryCard(
                doctor: doc,
                caption: '',
                trailing: Icon(Icons.chevron_right_rounded, color: subtleText),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStep2SelectDoctor(
    BuildContext context, {
    required AsyncValue<List<Doctor>> doctorsAsync,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        TextField(
          key: const Key('bookingStep2SearchField'),
          controller: _step2SearchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search doctor by name or specialty',
            prefixIcon: Icon(LucideIcons.search, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: Text(
                  _selectedSpecialty == 'All'
                      ? 'All Specialties'
                      : _selectedSpecialty,
                ),
                selected: _selectedSpecialty == 'All',
                selectedColor: primaryColor,
                labelStyle: TextStyle(
                  color: _selectedSpecialty == 'All'
                      ? (isDark ? AppColors.darkBackground : Colors.white)
                      : null,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _selectedSpecialty = 'All'),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Fee: Under ₹70'),
                selected: _under70Only,
                onSelected: (v) => setState(() => _under70Only = v),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('Video Available'),
                selected: _videoOnlyFilter,
                onSelected: (v) => setState(() => _videoOnlyFilter = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        doctorsAsync.when(
          loading: () => const BookingDoctorsLoadingSkeleton(),
          error: (_, _) => BookingDoctorsEmptyState(
            onReset: () => ref.invalidate(doctorsProvider),
          ),
          data: (allDoctors) {
            final q = _step2SearchController.text.trim().toLowerCase();
            final filtered = allDoctors.where((doc) {
              if (_selectedSpecialty != 'All' &&
                  doc.specialty.toLowerCase() !=
                      _selectedSpecialty.toLowerCase()) {
                return false;
              }
              if (_under70Only && doc.consultationFee >= 70) return false;
              if (_videoOnlyFilter && !doc.supportsTelehealth) return false;
              if (_preferredFacility != null &&
                  !doc.clinicName
                      .toLowerCase()
                      .contains(_preferredFacility!.name.toLowerCase())) {
                return false;
              }
              if (q.isNotEmpty) {
                final matches = doc.fullName.toLowerCase().contains(q) ||
                    doc.specialty.toLowerCase().contains(q) ||
                    doc.clinicName.toLowerCase().contains(q);
                if (!matches) return false;
              }
              return true;
            }).toList();

            if (filtered.isEmpty) {
              return BookingDoctorsEmptyState(
                onReset: () {
                  _step2SearchController.clear();
                  setState(() {
                    _selectedSpecialty = 'All';
                    _under70Only = false;
                    _videoOnlyFilter = false;
                    _preferredFacility = null;
                  });
                },
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Showing ${filtered.length} matching doctor${filtered.length == 1 ? '' : 's'}',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 12),
                for (final doc in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SelectableDoctorBookingCard(
                      doctor: doc,
                      isSelected: _selectedDoctor?.id == doc.id,
                      onViewProfile: () => context.push('/doctors/${doc.id}'),
                      onSelect: () => _selectDoctor(doc),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildStep3ConsultationType(
    BuildContext context, {
    required Doctor? doctor,
  }) {
    if (doctor == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        DoctorMiniSummaryCard(doctor: doctor),
        const SizedBox(height: 20),
        Text(
          'Choose how you want to meet',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _ConsultationModeOptionCard(
          key: const Key('bookingVisitInPersonOption'),
          icon: LucideIcons.building2,
          title: 'In-Person Consultation',
          subtitle: '30 mins • In-clinic assessment',
          priceText: DateFormatters.currency(doctor.consultationFee),
          selected: _visitType == VisitType.inPerson,
          extraWidget: Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceAlt
                  : AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.mapPin, size: 16, color: primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.clinicName,
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        doctor.clinicAddress,
                        style: textTheme.labelSmall?.copyWith(color: subtleText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          onTap: () => setState(() => _visitType = VisitType.inPerson),
        ),
        const SizedBox(height: 12),
        _ConsultationModeOptionCard(
          key: const Key('bookingVisitVideoOption'),
          icon: LucideIcons.video,
          title: 'Video Consultation',
          subtitle: doctor.supportsTelehealth
              ? '30 mins • Remote telehealth call'
              : 'Not available for this specialist',
          priceText: DateFormatters.currency(doctor.consultationFee),
          selected: _visitType == VisitType.video && doctor.supportsTelehealth,
          enabled: doctor.supportsTelehealth,
          extraWidget: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              doctor.supportsTelehealth
                  ? "Consult from home using Healora's simulated consultation room."
                  : 'This specialist requires an in-person clinical exam.',
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          ),
          surfaceOverride: surfaceColor,
          onTap: doctor.supportsTelehealth
              ? () => setState(() => _visitType = VisitType.video)
              : null,
        ),
      ],
    );
  }

  Widget _buildStep4DateAndTime(
    BuildContext context, {
    required Doctor? doctor,
  }) {
    if (doctor == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final slotDates = <DateTime>[];
    for (final slot in doctor.availableSlots) {
      final day = DateTime(slot.year, slot.month, slot.day);
      if (!slotDates.any((d) => d.isAtSameMomentAs(day))) {
        slotDates.add(day);
      }
    }
    final baseDay = slotDates.isNotEmpty
        ? slotDates.first
        : DateTime.now().add(const Duration(days: 1));
    final calendarDays = <DateTime>[
      for (final d in slotDates) d,
    ];
    for (var i = 1; calendarDays.length < 5; i++) {
      final candidate = baseDay.add(Duration(days: i));
      final normalized =
          DateTime(candidate.year, candidate.month, candidate.day);
      if (!calendarDays.any((d) => d.isAtSameMomentAs(normalized))) {
        calendarDays.add(normalized);
      }
    }
    calendarDays.sort();

    final effectiveDate = _selectedDate ?? calendarDays.first;
    final daySlots = doctor.availableSlots.where((s) {
      return s.year == effectiveDate.year &&
          s.month == effectiveDate.month &&
          s.day == effectiveDate.day;
    }).toList();

    final morningSlots = daySlots.where((s) => s.hour < 12).toList();
    final afternoonSlots =
        daySlots.where((s) => s.hour >= 12 && s.hour < 17).toList();
    final eveningSlots = daySlots.where((s) => s.hour >= 17).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        DoctorMiniSummaryCard(
          doctor: doctor,
          caption: '${_visitType.label} (30 mins)',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Fee: ${DateFormatters.currency(doctor.consultationFee)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Select Date',
                overflow: TextOverflow.ellipsis,
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: effectiveDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 60)),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _selectedDate =
                        DateTime(picked.year, picked.month, picked.day);
                    final match = doctor.availableSlots.where((s) {
                      return s.year == picked.year &&
                          s.month == picked.month &&
                          s.day == picked.day;
                    }).firstOrNull;
                    _selectedSlot = match;
                  });
                }
              },
              icon: Icon(LucideIcons.calendar, size: 15, color: primaryColor),
              label: Text(
                'Full Calendar',
                style: TextStyle(color: primaryColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: calendarDays.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final day = calendarDays[idx];
              final isSelected = day.year == effectiveDate.year &&
                  day.month == effectiveDate.month &&
                  day.day == effectiveDate.day;
              final weekday = DateFormatters.weekdayDate(day).split(',')[0];
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final firstSlot = doctor.availableSlots.where((s) {
                    return s.year == day.year &&
                        s.month == day.month &&
                        s.day == day.day;
                  }).firstOrNull;
                  setState(() {
                    _selectedDate = day;
                    _selectedSlot = firstSlot;
                  });
                },
                child: Container(
                  width: 64,
                  decoration: BoxDecoration(
                    color: isSelected ? primaryColor : surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? primaryColor : borderColor,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        weekday,
                        style: textTheme.labelSmall?.copyWith(
                          color: isSelected
                              ? (isDark ? AppColors.darkBackground : Colors.white)
                              : subtleText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        day.day.toString().padLeft(2, '0'),
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? (isDark ? AppColors.darkBackground : Colors.white)
                              : null,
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
          BookingInfoBanner.amber(
            icon: Icons.event_busy_rounded,
            title: 'No slots on ${DateFormatters.shortDate(effectiveDate)}',
            text:
                'All morning and afternoon consultation slots on this day are taken. Choose another highlighted date.',
          )
        else ...[
          if (morningSlots.isNotEmpty)
            _SlotPeriodGrid(
              label: 'Morning',
              slots: morningSlots,
              selectedSlot: _selectedSlot,
              onSelect: (s) => setState(() => _selectedSlot = s),
            ),
          if (afternoonSlots.isNotEmpty)
            _SlotPeriodGrid(
              label: 'Afternoon',
              slots: afternoonSlots,
              selectedSlot: _selectedSlot,
              onSelect: (s) => setState(() => _selectedSlot = s),
            ),
          if (eveningSlots.isNotEmpty)
            _SlotPeriodGrid(
              label: 'Evening',
              slots: eveningSlots,
              selectedSlot: _selectedSlot,
              onSelect: (s) => setState(() => _selectedSlot = s),
            ),
        ],
      ],
    );
  }

  Widget _buildStep5PatientInfo(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Form(
      key: _patientFormKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          const BookingInfoBanner.mint(
            icon: LucideIcons.userCheck,
            text:
                'Pre-filled from your Healora demo profile. Edit any details before reviewing.',
          ),
          if (_showStep5ValidationBanner) ...[
            const SizedBox(height: 12),
            const BookingInfoBanner.error(
              icon: Icons.error_outline_rounded,
              text:
                  'Please complete the highlighted required fields before continuing.',
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('bookingPatientNameField'),
            controller: _patientNameController,
            decoration: const InputDecoration(
              labelText: 'Patient Full Name',
              prefixIcon: Icon(LucideIcons.user, size: 18),
            ),
            validator: (v) =>
                (v?.trim().length ?? 0) < 2 ? 'Enter patient full name' : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const Key('bookingDobField'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _patientDob ?? DateTime(1995, 1, 1),
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null && mounted) {
                      setState(() => _patientDob = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Date of Birth',
                    ),
                    child: Text(
                      _patientDob == null
                          ? 'Select date'
                          : DateFormatters.shortDate(_patientDob!),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  key: const Key('bookingPhoneField'),
                  controller: _patientPhoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact Phone',
                    hintText: '+91 98765 43210',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('bookingReasonField'),
            controller: _reasonController,
            decoration: const InputDecoration(
              labelText: 'Reason for Visit',
              hintText: 'Routine heart & blood pressure check',
            ),
            validator: (v) => (v?.trim().length ?? 0) < 5
                ? 'Please enter at least 5 characters'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('bookingNotesField'),
            controller: _notesController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Appointment Notes (Optional)',
              hintText: 'Share symptoms, medications, or questions...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          const BookingInfoBanner.neutral(
            icon: LucideIcons.shieldCheck,
            text:
                'Patient intake data is stored for your simulated portfolio demonstration only.',
          ),
        ],
      ),
    );
  }

  Widget _buildStep6Review(
    BuildContext context, {
    required Doctor? doctor,
  }) {
    if (doctor == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final effectiveSlot = _selectedSlot ??
        (doctor.availableSlots.isNotEmpty
            ? doctor.availableSlots.first
            : DateTime.now().add(const Duration(days: 1)));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        _ReviewEditableCard(
          label: 'Doctor & Visit Type',
          onEdit: () => setState(() => _currentStep = 3),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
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
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${doctor.specialty} • ${_visitType.label}',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ReviewEditableCard(
          label: 'Date & Time',
          onEdit: () => setState(() => _currentStep = 4),
          child: Row(
            children: [
              Icon(LucideIcons.calendarClock, size: 18, color: primaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${DateFormatters.dateTime(effectiveSlot)} (30 mins)',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ReviewEditableCard(
          label: 'Patient',
          onEdit: () => setState(() => _currentStep = 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _patientNameController.text.trim().isEmpty
                    ? 'Alex Morgan'
                    : _patientNameController.text.trim(),
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Reason: ${_reasonController.text.trim()}',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment Summary (Simulated)',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              _PriceLine(
                label: 'Consultation Fee',
                value: DateFormatters.currency(doctor.consultationFee),
              ),
              const SizedBox(height: 6),
              const _PriceLine(label: 'Platform Fee', value: '₹0'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1),
              ),
              _PriceLine(
                label: 'Total (Demo)',
                value: DateFormatters.currency(doctor.consultationFee),
                bold: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const BookingInfoBanner.mint(
          icon: LucideIcons.info,
          text:
              'Free cancellation or rescheduling up to 4 hours before your appointment time.',
        ),
      ],
    );
  }

  Widget _buildStep7Payment(
    BuildContext context, {
    required Doctor? doctor,
  }) {
    if (doctor == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    if (_paymentFailureMessage != null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
        children: [
          Center(
            child: CircleAvatar(
              radius: 34,
              backgroundColor:
                  isDark ? const Color(0xFF3E181B) : AppColors.errorBg,
              child: const Icon(
                Icons.close_rounded,
                size: 32,
                color: AppColors.error,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Simulated Error State',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Simulated payment failed',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            _paymentFailureMessage!,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _isSubmitting ? null : () => _submitBooking(doctor),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            ),
            child: const Text('Retry Simulated Payment'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _paymentFailureMessage = null),
            child: const Text('Choose Another Demo Method'),
          ),
        ],
      );
    }

    final methods = [
      (
        PaymentMethod.card,
        'Demo Card •••• 4242',
        'Simulated instant approval',
        LucideIcons.creditCard,
      ),
      (
        PaymentMethod.upi,
        'Demo Digital Wallet',
        'Simulated one-tap payment',
        LucideIcons.wallet,
      ),
      (
        PaymentMethod.insurance,
        'Pay at Clinic (Simulated)',
        'Confirmed check-in pass',
        LucideIcons.building2,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const BookingInfoBanner.mint(
          icon: LucideIcons.shieldCheck,
          title: 'Portfolio Simulation Only',
          text: 'No actual payment card is charged or processed.',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fee Breakdown',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              _PriceLine(
                label: '${doctor.fullName} • ${_visitType.label}',
                value: DateFormatters.currency(doctor.consultationFee),
              ),
              const SizedBox(height: 6),
              const _PriceLine(label: 'Online Booking Fee', value: '₹0'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Total Due (Demo)',
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    DateFormatters.currency(doctor.consultationFee),
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Select Demo Method',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (final item in methods)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _paymentMethod = item.$1),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _paymentMethod == item.$1
                      ? (isDark
                          ? const Color(0xFF0E3E3A)
                          : AppColors.primaryContainer)
                      : surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _paymentMethod == item.$1 ? primaryColor : borderColor,
                    width: _paymentMethod == item.$1 ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(item.$4, size: 20, color: primaryColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.$2,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            item.$3,
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _paymentMethod == item.$1
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: _paymentMethod == item.$1 ? primaryColor : subtleText,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStep8Confirmed(
    BuildContext context, {
    required Doctor? doctor,
  }) {
    final appt = _bookedAppointment;
    if (appt == null || doctor == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final refCode = _bookingReferenceFor(appt);

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 32),
      children: [
        Center(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? const Color(0xFF143524) : AppColors.successBg,
            ),
            child: Icon(
              Icons.check_circle_rounded,
              size: 38,
              color: isDark ? AppColors.success : AppColors.successText,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Portfolio Demonstration • Simulated Booking',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Appointment confirmed!',
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Reference $refCode has been added to your upcoming appointments.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DoctorMiniSummaryCard(
                doctor: doctor,
                caption: '',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _DetailCell(
                      label: 'Date & Time',
                      value: DateFormatters.dateTime(appt.scheduledAt),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DetailCell(
                      label: 'Consultation Type',
                      value: '${appt.visitType.label} (30 mins)',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _DetailCell(
                label: 'Facility',
                value: doctor.clinicName,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (appt.visitType == VisitType.video) ...[
          FilledButton(
            key: const Key('bookingPrepareConsultationButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: () => context.go(
              '/video-consultation?view=setup&appointmentId=${appt.id}',
            ),
            child: const Text('Prepare for Consultation →'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            key: const Key('bookingViewAppointmentButton'),
            onPressed: () => setState(() => _currentStep = 9),
            child: const Text('View Appointment'),
          ),
        ] else
          FilledButton(
            key: const Key('bookingViewAppointmentButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            ),
            onPressed: () => setState(() => _currentStep = 9),
            child: const Text('View Appointment'),
          ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('bookingBackToHomeButton'),
          onPressed: () => context.go('/home'),
          child: const Text('Back to Home'),
        ),
      ],
    );
  }

  Widget _buildStep9Details(
    BuildContext context, {
    required Doctor? doctor,
  }) {
    final appt = _bookedAppointment;
    if (appt == null || doctor == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isCancelled = appt.status == AppointmentStatus.cancelled;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Booking Reference',
                      style: textTheme.labelSmall?.copyWith(color: subtleText),
                    ),
                    Text(
                      _bookingReferenceFor(appt),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isCancelled
                      ? (isDark ? const Color(0xFF3E181B) : AppColors.errorBg)
                      : (isDark
                          ? const Color(0xFF143524)
                          : AppColors.successBg),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isCancelled ? 'Cancelled' : 'Confirmed (Demo)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isCancelled
                        ? AppColors.error
                        : (isDark ? AppColors.success : AppColors.successText),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DoctorMiniSummaryCard(doctor: doctor, caption: ''),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              _PriceLine(
                label: 'Date & Time',
                value: DateFormatters.dateTime(appt.scheduledAt),
                bold: true,
              ),
              const SizedBox(height: 10),
              _PriceLine(
                label: 'Patient',
                value: _patientNameController.text.trim().isEmpty
                    ? 'Alex Morgan'
                    : _patientNameController.text.trim(),
                bold: true,
              ),
              const SizedBox(height: 10),
              _PriceLine(
                label: 'Simulated Fee',
                value: '${DateFormatters.currency(appt.feeAmount)} (Demo)',
                bold: true,
                valueColor: primaryColor,
              ),
            ],
          ),
        ),
        if (!isCancelled) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final chosenSlot = await showModalBottomSheet<DateTime>(
                      context: context,
                      showDragHandle: true,
                      builder: (sheetCtx) => Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reschedule with ${doctor.fullName}',
                              style: Theme.of(sheetCtx)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final slot in doctor.availableSlots)
                                  ActionChip(
                                    label: Text(DateFormatters.dateTime(slot)),
                                    onPressed: () =>
                                        Navigator.of(sheetCtx).pop(slot),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                    if (chosenSlot == null || !mounted) return;
                    final updated = await ref
                        .read(appointmentsControllerProvider.notifier)
                        .rescheduleAppointment(
                          appointmentId: appt.id,
                          doctorId: doctor.id,
                          newScheduledAt: chosenSlot,
                        );
                    if (mounted) {
                      setState(() => _bookedAppointment = updated);
                    }
                  },
                  icon: const Icon(LucideIcons.calendar, size: 16),
                  label: const Text('Reschedule'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('bookingDetailsCancelButton'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                  ),
                  onPressed: () async {
                    final confirm =
                        await showCancelAppointmentSheet(context, appt);
                    if (!confirm || !mounted) return;
                    final cancelled = await ref
                        .read(appointmentsControllerProvider.notifier)
                        .cancelAppointment(
                          appointmentId: appt.id,
                          doctorId: doctor.id,
                        );
                    if (mounted) {
                      setState(() => _bookedAppointment = cancelled);
                    }
                  },
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBottomBar(
    BuildContext context, {
    required Doctor? activeDoctor,
    required List<Doctor> doctors,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final fg = isDark ? AppColors.darkBackground : Colors.white;

    switch (_currentStep) {
      case 1:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('bookingStep1ContinueButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () => setState(() => _currentStep = 2),
            child: const Text('Continue →'),
          ),
        );
      case 2:
        final doc = activeDoctor ?? (doctors.isNotEmpty ? doctors.first : null);
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('bookingStep2ContinueButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: doc == null ? null : () => setState(() => _currentStep = 3),
            child: Text(
              doc == null
                  ? 'Select a Doctor'
                  : 'Continue with ${doc.fullName} →',
            ),
          ),
        );
      case 3:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('bookingStep3ContinueButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed:
                activeDoctor == null ? null : () => setState(() => _currentStep = 4),
            child: const Text('Continue →'),
          ),
        );
      case 4:
        final slotReady = _selectedSlot != null;
        return BookingPinnedBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (slotReady) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Selected Slot',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      DateFormatters.dateTime(_selectedSlot!),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              FilledButton(
                key: const Key('bookingStep4ContinueButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: fg,
                ),
                onPressed: slotReady
                    ? () => setState(() => _currentStep = 5)
                    : null,
                child: Text(
                  slotReady ? 'Continue →' : 'Select an Available Slot',
                ),
              ),
            ],
          ),
        );
      case 5:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('bookingStep5ContinueButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () {
              final ok = _patientFormKey.currentState?.validate() ?? false;
              if (!ok) {
                setState(() => _showStep5ValidationBanner = true);
                return;
              }
              setState(() {
                _showStep5ValidationBanner = false;
                _currentStep = 6;
              });
            },
            child: const Text('Continue to Review →'),
          ),
        );
      case 6:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('bookingStep6ContinueButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () => setState(() => _currentStep = 7),
            child: const Text('Confirm & Continue →'),
          ),
        );
      case 7:
        if (_paymentFailureMessage != null) {
          return const SizedBox.shrink();
        }
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('confirmBookingButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: _isSubmitting || activeDoctor == null
                ? null
                : () => _submitBooking(activeDoctor),
            child: _isSubmitting
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                : const Text('Complete Simulated Booking'),
          ),
        );
      case 9:
        final appt = _bookedAppointment;
        if (appt == null || appt.status == AppointmentStatus.cancelled) {
          return const SizedBox.shrink();
        }
        return BookingPinnedBottomBar(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () {
              if (appt.canJoinConsultation) {
                context.push(
                  '/video-consultation?view=setup&appointmentId=${appt.id}',
                );
              } else {
                showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Clinic Check-In Pass',
                            style: Theme.of(ctx)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: QrImageView(
                              data: 'mediconnect://checkin/${appt.id}',
                              size: 160,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
            },
            icon: Icon(
              appt.canJoinConsultation
                  ? LucideIcons.video
                  : Icons.qr_code_2_rounded,
              size: 18,
            ),
            label: Text(
              appt.canJoinConsultation
                  ? 'Join Simulated Consultation'
                  : 'Show Check-In QR',
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _Step1VisitCard extends StatelessWidget {
  const _Step1VisitCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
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
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer)
              : surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? primaryColor : borderColor,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: selected ? primaryColor : subtleText),
            const SizedBox(height: 10),
            Text(
              title,
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              subtitle,
              style: textTheme.labelSmall?.copyWith(color: subtleText),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsultationModeOptionCard extends StatelessWidget {
  const _ConsultationModeOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.priceText,
    required this.selected,
    this.enabled = true,
    this.extraWidget,
    this.surfaceOverride,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String priceText;
  final bool selected;
  final bool enabled;
  final Widget? extraWidget;
  final Color? surfaceOverride;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor =
        surfaceOverride ?? (isDark ? AppColors.darkSurface : AppColors.surface);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? (isDark
                    ? const Color(0xFF0E3E3A)
                    : AppColors.primaryContainer)
                : surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? primaryColor : borderColor,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDark ? AppColors.darkBackground : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    priceText,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              ?extraWidget,
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotPeriodGrid extends StatelessWidget {
  const _SlotPeriodGrid({
    required this.label,
    required this.slots,
    required this.selectedSlot,
    required this.onSelect,
  });

  final String label;
  final List<DateTime> slots;
  final DateTime? selectedSlot;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final slot in slots)
                InkWell(
                  onTap: () => onSelect(slot),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: selectedSlot != null &&
                              selectedSlot!.isAtSameMomentAs(slot)
                          ? (isDark
                              ? const Color(0xFF0E3E3A)
                              : AppColors.primaryContainer)
                          : surfaceColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selectedSlot != null &&
                                selectedSlot!.isAtSameMomentAs(slot)
                            ? primaryColor
                            : borderColor,
                        width: selectedSlot != null &&
                                selectedSlot!.isAtSameMomentAs(slot)
                            ? 1.6
                            : 1,
                      ),
                    ),
                    child: Text(
                      DateFormatters.time(slot),
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selectedSlot != null &&
                                selectedSlot!.isAtSameMomentAs(slot)
                            ? primaryColor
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

class _ReviewEditableCard extends StatelessWidget {
  const _ReviewEditableCard({
    required this.label,
    required this.onEdit,
    required this.child,
  });

  final String label;
  final VoidCallback onEdit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: textTheme.labelSmall?.copyWith(
                  color: subtleText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              InkWell(
                onTap: onEdit,
                child: Text(
                  'Edit',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _DetailCell extends StatelessWidget {
  const _DetailCell({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
